#include "gcrt/sacomp.hpp"
#include <cassert>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <string>

static std::vector<std::uint8_t> read_file(const std::filesystem::path& path) {
    std::ifstream stream(path, std::ios::binary);
    if (!stream) std::abort();
    return std::vector<std::uint8_t>(std::istreambuf_iterator<char>(stream), {});
}

static std::uint32_t read_be32(const std::uint8_t* p) {
    return std::uint32_t(p[0]) << 24 | std::uint32_t(p[1]) << 16 |
           std::uint32_t(p[2]) << 8 | p[3];
}

// Optional fixture from an extracted GXSE8P disc. The scene wrapper carries
// the REL id and allocation size independently of the compression header.
static void check_modules(const std::filesystem::path& files) {
    unsigned count = 0;
    for (const auto& entry : std::filesystem::directory_iterator(files)) {
        const auto& path = entry.path();
        if (path.extension() != ".rel" || path.filename().string().front() != '_') continue;
        const bool main = path.filename() == "_Main.rel";
        const auto input = read_file(path);
        const std::size_t offset = main ? 0 : 32;
        assert(input.size() >= offset + 16);
        const auto* payload = input.data() + offset;
        const auto packed = input.size() - offset;
        const auto size = read_be32(payload + 8) & 0x0fffffffu;
        const auto id = main ? 1u : read_be32(input.data());
        assert(size >= 4 && size <= 24 * 1024 * 1024);
        if (!main) assert(size <= read_be32(input.data() + 4));
        std::vector<std::uint8_t> out;
        assert(gcrt::sacomp_decode(payload, packed, size, out));
        assert(out.size() == size && read_be32(out.data()) == id);
        assert(!gcrt::sacomp_decode(payload, packed, size - 1, out) && out.empty());
        ++count;
    }
    assert(count == 21);
    std::printf("GXSE8P: %u modules passed\n", count);
}

int main(int argc, char** argv) {
    // Words are transferred big endian, but read from low bits.
    const std::uint8_t one[] = {'S','a','C','o','m','p','G','C',0,0,0,5,3,3,0,0,
                                0x00,0x00,0x40,0x83};
    std::vector<std::uint8_t> out;
    assert(gcrt::sacomp_decode(one, sizeof(one), 5, out));
    assert(std::string(out.begin(), out.end()) == "AAAAA");
    assert(!gcrt::sacomp_decode(one, sizeof(one)-1, 5, out) && out.empty());
    assert(!gcrt::sacomp_decode(one, sizeof(one), 4, out) && out.empty());
    std::vector<std::uint8_t> malformed(std::begin(one), std::end(one));
    malformed.back() = 0;
    assert(!gcrt::sacomp_decode(malformed.data(), malformed.size(), 5, out) && out.empty());
    if (argc == 2) {
        check_modules(argv[1]);
    } else if (argc == 3) {
        auto compressed = read_file(argv[1]);
        auto expected = read_file(argv[2]);
        assert(gcrt::sacomp_decode(compressed.data(), compressed.size(), expected.size(), out));
        assert(out == expected);
        std::printf("Real image fixture: %zu packed -> %zu bytes, exact match.\n", compressed.size(), out.size());
    }
    std::puts("SaCompGC cases passed.");
}
