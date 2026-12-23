#include "a64_translate.hpp"
#include "gcbe/loader.h"
#include "gcrt/runtime.hpp"

#include <cstdint>
#include <cstdio>
#include <string>

constexpr std::uint32_t pc = 0x80100000u;
constexpr std::uint32_t external = pc + 0x10000u;
constexpr std::uint32_t good = 0x80148020u, stale = 0x80168020u;

static void put(std::uint8_t* p, std::uint32_t v) {
    for (unsigned i = 0; i != 4; ++i) p[i] = static_cast<std::uint8_t>(v >> (24 - 8 * i));
}

// Models the context copy left by a non-exact nested guest call. The native
// ABI preserves the caller's register homes; it need not restore this copy.
static void guest_callee(gc_ctx* ctx) { ctx->r[30] = stale; }

int main(int argc, char** argv) {
    if (argc != 2 || !gcrt::memory_init()) return 2;
    constexpr std::uint32_t code[]{
        0x93c1fffcu, // stw r30,-4(r1)
        0x7c0802a6u, // mflr r0
        0x9001fff8u, // stw r0,-8(r1)
        0x3fc00000u, // lis r30,good@ha (site)
        0x3bde0000u, // addi r30,r30,good@l (site)
        0x4800ffedu, // bl external
        0x3ca00000u, // lis r5,0x1234 (unrelated site)
        0x887e0000u, // lbz r3,0(r30): must read good, not stale
        0x60a40000u, // ori r4,r5,0: unrelated site's real result
        0xc021ffe0u, // lfs f1,-32(r1): write both lanes
        0xc8210000u, // lfd f1,-24(r1) (site): preserve the second lane
        0xf0210fd0u, // psq_st f1,-48(r1),0,0
        0x8001fff8u, // lwz r0,-8(r1)
        0x7c0803a6u, // mtlr r0
        0x83c1fffcu, // lwz r30,-4(r1)
        0x4e800020u, // blr
    };
    gcbe::Request req;
    req.dol_bytes.resize(0x100 + sizeof code);
    auto* out = req.dol_bytes.data();
    put(out, 0x100); put(out + 0x48, pc); put(out + 0x90, sizeof code); put(out + 0xe0, pc);
    for (unsigned i = 0; i < sizeof code / 4; ++i) {
        put(out + 0x100 + 4 * i, code[i]);
        put(gcrt::host(pc + 4 * i), code[i]);
    }
    req.options.sites = {pc + 12, pc + 16, pc + 24, pc + 40};
    req.out = argv[1];
    gcbe::Stats stats;
    std::string err;
    if (!gcbe::translate_files(req, stats, [](auto, auto) {}, err)) {
        std::fprintf(stderr, "%s\n", err.c_str()); return 2;
    }
    char msg[256];
    auto* image = gcbe_load(req.out.c_str(), msg, sizeof msg);
    if (!image || gcbe_function_count(image) != 1) {
        std::fprintf(stderr, "bad fixture: %s\n", image ? "function count" : msg); return 2;
    }
    const gc_func_entry callee{external, external + 4, guest_callee};
    gcrt::cpu_init({});
    gcrt::register_functions(&callee, 1);
    put(gcrt::host(pc + 12), code[3] | ((good + 0x8000) >> 16));
    put(gcrt::host(pc + 16), code[4] | (good & 0xffff));
    put(gcrt::host(pc + 24), code[6] | 0x1234u);
    put(gcrt::host(pc + 40), code[10] | 0xffe8u);
    *gcrt::host(good) = 0x51;
    *gcrt::host(stale) = 0x92;
    gc_ctx ctx{};
    ctx.mem = gc_mem;
    ctx.r[1] = 0x801f0000u;
    put(gcrt::host(ctx.r[1] - 32), 0x40500000u); // 3.25f
    put(gcrt::host(ctx.r[1] - 24), 0xc0040000u); // -2.5, double precision
    put(gcrt::host(ctx.r[1] - 20), 0);
    gcbe_functions(image)[0].func(&ctx);
    if (ctx.r[3] != 0x51u || ctx.r[4] != 0x12340000u) {
        std::fprintf(stderr, "caller home lost or site result stale: r3=%08x r4=%08x\n", ctx.r[3], ctx.r[4]);
        return 1;
    }
    const auto first = gc_ld32(gc_mem, ctx.r[1] - 48);
    const auto second = gc_ld32(gc_mem, ctx.r[1] - 44);
    if (first != 0xc0200000u || second != 0x40500000u) {
        std::fprintf(stderr, "lfd site lost paired value: %08x %08x\n", first, second);
        return 1;
    }
    return 0;
}
