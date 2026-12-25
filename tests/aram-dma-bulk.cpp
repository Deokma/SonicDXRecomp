// Synthetic regression: byte-for-byte ARAM transfers for the bulk DMA helper.
// Build against a patched upstream checkout:
// c++ -std=c++20 -O2 -Iupstream/gekko-recomp/runtime/src tests/aram-dma-bulk.cpp -o /tmp/aram-dma-bulk
#include "aram_dma_bulk.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>

using gcrt::detail::aram_dma_bulk;

constexpr std::uint32_t kAramSize = 0x1000000;

// Exact data-transfer loop from the upstream unrecorded path. Keep this
// independently expressed so the boundary mapping cannot share a bug.
static void reference(std::uint8_t* main, std::uint8_t* aram, std::uint32_t ar,
                      std::uint32_t length, std::uint32_t mode, bool to_main) {
    std::uint32_t decoded = 0x200000u << std::min<std::uint32_t>(mode, 4);
    for (std::uint32_t done = 0; done < length; ++done) {
        std::uint32_t at = ar + done;
        bool present = at < std::max(decoded, 0x200000u);
        if (mode >= 4) at = (at & 0x3FFFFFu) | ((at >> 1) & 0xC00000u);
        else present = present && at < kAramSize;
        at &= kAramSize - 1;
        if (to_main) main[done] = present ? aram[at] : 0;
        else if (present) aram[at] = main[done];
    }
}

static std::uint32_t rng = 0xD5A22943u;
static std::uint32_t next() {
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return rng;
}

static void fill(std::vector<std::uint8_t>& v) {
    for (auto& byte : v) byte = static_cast<std::uint8_t>(next());
}

int main() {
    std::vector<std::uint8_t> expected_aram(kAramSize), got_aram;
    std::vector<std::uint8_t> expected_main(0x820000), got_main;
    fill(expected_aram);
    got_aram = expected_aram;
    fill(expected_main);
    got_main = expected_main;
    std::size_t cases = 0;
    auto compare = [&](std::uint32_t address, std::uint32_t size,
                       std::uint32_t mode, bool to_main) {
        // Leave leading/trailing sentinels around the transfer; compare entire
        // main/ARAM buffers. This catches writes beyond the requested length.
        const auto offset = 32u;
        // Alternate data each case; the alias tests must not be uniform.
        for (std::uint32_t i = 0; i < size; ++i)
            got_main[offset + i] = expected_main[offset + i] = static_cast<std::uint8_t>(next());
        reference(expected_main.data() + offset, expected_aram.data(), address, size, mode, to_main);
        aram_dma_bulk(got_main.data() + offset, got_aram.data(), address, size, mode, to_main);
        if (got_main != expected_main || got_aram != expected_aram) {
            std::fprintf(stderr, "mismatch mode=%u address=%08x length=%08x direction=%d\n",
                         mode, address, size, to_main);
            std::exit(1);
        }
        ++cases;
    };

    // 2, 4, 8, 16, 32 MiB decoded limits and every 4 MiB alias edge.
    constexpr std::array<std::uint32_t, 16> addresses{
        0, 0x100, 0x1FFFE0, 0x200000, 0x3FFFE0, 0x400000,
        0x7FFFE0, 0x800000, 0xBFFFE0, 0xC00000,
        0xFFFFE0, 0x1000000, 0x1BFFFE0, 0x1C00000, 0x1FFFFE0, 0x3FFFFE0
    };
    for (std::uint32_t mode = 0; mode < 8; ++mode) {
        for (const bool to_main : {false, true}) {
            compare(0, 0, mode, to_main);
            for (const auto address : addresses) compare(address, 128, mode, to_main);
            // More than two alias blocks, including overlapping 4 MiB regions.
            compare(0x3FFF80, 0x800100, mode, to_main);
            // Cross from valid space into absent expansion bus.
            compare(0x1FFFF80, 0x1000, mode, to_main);
            for (unsigned i = 0; i < 10; ++i)
                compare(next() & 0x03FFFFE0u, (next() & 0x0000FFE0u), mode, to_main);
        }
    }

    // Isolated CPU-copy timing, no game, no audio output; values are host-only.
    constexpr unsigned repetitions = 32;
    constexpr std::uint32_t length = 0x400000;
    auto bench = [&](auto fn) {
        auto begin = std::chrono::steady_clock::now();
        for (unsigned i = 0; i < repetitions; ++i) {
            fn(got_main.data(), got_aram.data(), 0x3FFF80, length, 4, i % 2);
            // Prevent the compiler from collapsing repeated identical transfers.
            got_main[(i * 13) & (length - 1)] ^= static_cast<std::uint8_t>(i);
        }
        return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - begin).count();
    };
    auto scalar_ms = bench(reference);
    auto bulk_ms = bench(aram_dma_bulk);
    std::printf("ARAM DMA: %zu cases passed; %u x 4 MiB scalar %.2f ms bulk %.2f ms (host only)\n",
                cases, repetitions, scalar_ms, bulk_ms);
}

