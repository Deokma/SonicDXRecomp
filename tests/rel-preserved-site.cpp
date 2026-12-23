#include "a64_translate.hpp"
#include "gcbe/loader.h"
#include "gcrt/runtime.hpp"
#include <cstdint>
#include <cstdio>
#include <string>
#include <vector>

constexpr std::uint32_t pc = 0x80100000u;
static void be32(std::uint8_t* p, std::uint32_t v) {
    for (int i = 0; i != 4; ++i) p[i] = static_cast<std::uint8_t>(v >> (24 - 8*i));
}
int main(int argc, char** argv) {
    if (argc != 2 || !gcrt::memory_init()) return 2;
    const std::uint32_t ops[]{
        0x9381fffcu, // stw r28,-4(r1)
        0x3f800000u, // lis r28,addr@ha (site)
        0x3b9c0000u, // addi r28,r28,addr@l (site)
        0x807c0000u, // lwz r3,0(r28)
        0x8381fffcu, // lwz r28,-4(r1)
        0x7f84e378u, // mr r4,r28: check local restoration before ABI return
        0x4e800020u, // blr
    };
    gcbe::Request req;
    req.dol_bytes.resize(0x100 + sizeof ops, 0);
    auto* out = req.dol_bytes.data();
    be32(out, 0x100); be32(out + 0x48, pc); be32(out + 0x90, sizeof ops); be32(out + 0xe0, pc);
    for (unsigned i=0; i<sizeof ops/4; ++i) be32(out+0x100+4*i,ops[i]);
    req.options.sites = {pc+4,pc+8};
    req.out = argv[1];
    gcbe::Stats stats;
    std::string err;
    if (!gcbe::translate_files(req,stats,[](auto,auto){},err)) { std::fprintf(stderr,"%s\n",err.c_str()); return 2; }
    char msg[256];
    auto* p = gcbe_load(req.out.c_str(),msg,sizeof msg);
    if (!p || gcbe_function_count(p)!=1) { std::fprintf(stderr,"bad function: %s\n",p ? "count" : msg); return 2; }
    for (unsigned i=0; i<sizeof ops/4; ++i) be32(gcrt::host(pc+4*i),ops[i]);
    constexpr std::uint32_t old=0x80120008u;
    be32(gcrt::host(old),0x11111111u);
    for (auto addr : {0x80138008u,0x80170100u}) {
        be32(gcrt::host(pc+4),ops[1]|((addr+0x8000)>>16));
        be32(gcrt::host(pc+8),ops[2]|(addr&0xffff));
        be32(gcrt::host(addr),addr^0xdeadbeefu);
        gc_ctx cx{};
        cx.mem=gc_mem; cx.r[1]=0x801f0000u; cx.r[28]=old;
        gcbe_functions(p)[0].func(&cx);
        if (cx.r[3]!=(addr^0xdeadbeefu) || cx.r[4]!=old) {
            std::fprintf(stderr,"register not synchronized: r3=%08x r4=%08x\n",cx.r[3],cx.r[4]); return 1;
        }
    }
    std::puts("REL relocation through r28 passed for both addresses; preserved r28 unchanged");
}
