#include "gcbe/modules.hpp"
#include <cassert>
#include <cstdlib>
#include <cstdio>
#include <new>
#include <algorithm>
#include <chrono>
#include <vector>

namespace {
bool track;
std::size_t count, bytes;
}
void* operator new(std::size_t n) {
    if (track) { ++count; bytes += n; }
    if (void* p=std::malloc(n ? n : 1)) return p;
    throw std::bad_alloc();
}
void operator delete(void* p) noexcept { std::free(p); }
void operator delete(void* p,std::size_t) noexcept { std::free(p); }
void* operator new[](std::size_t n) { return ::operator new(n); }
void operator delete[](void* p) noexcept { ::operator delete(p); }
void operator delete[](void* p,std::size_t) noexcept { ::operator delete(p); }

static std::uint32_t rng=0x5d4c3b2a;
static unsigned random(unsigned n) { rng=rng*1664525u+1013904223u; return (rng>>8)%n; }
static constexpr std::uint32_t base=0x80000000u;
static std::vector<std::uint8_t> memory(16*1024*1024);
static const gcbe::GuestBytes guest=[](std::uint32_t a,std::uint32_t n)->const std::uint8_t* {
    if (a<base || std::size_t(a-base)>memory.size() || n>memory.size()-(a-base)) return nullptr;
    return memory.data()+(a-base);
};
static void record(const gcbe::Module& m) {
    const auto key=gcbe::module_code_key(guest,m);
    std::vector<std::uint8_t> out; std::string err;
    assert(gcbe::module_dol(guest,m,out,err));
    const std::uint64_t size=out.size();
    assert(std::fwrite(&key,sizeof key,1,stdout)==1);
    assert(std::fwrite(&size,sizeof size,1,stdout)==1);
    assert(std::fwrite(out.data(),1,out.size(),stdout)==out.size());
}
int main() {
    for (auto& b : memory) b=static_cast<std::uint8_t>(random(256));
    std::size_t complete=0;
    for (unsigned ix=0; ix<1500; ++ix) {
        gcbe::Module m; m.id=ix; m.prolog=base+16; m.epilog=base+28; m.unresolved=base+32;
        unsigned offset=0;
        for (unsigned i=0, sections=2+random(5); i<sections; ++i) {
            offset=(offset+3)&~3u;
            const unsigned size=1+random(4096);
            bool exec=(i==0)||(i!=1 && random(2));
            m.sections.push_back({base+offset,size,exec,false});
            if (exec) {
                for (unsigned at=0;at+4<=size;at+=4) if (random(19)<3 || at==0 || at+7>=size)
                    m.sites.push_back({base+offset+at, bool(random(2))});
            }
            offset+=size;
        }
        m.sections.push_back({base+(offset+3u&~3u),256,false,true});
        std::reverse(m.sites.begin(),m.sites.end());
        gcbe::merge_sites(m,{});
        const auto key=gcbe::module_code_key(guest,m);
        // A data write and a change to a relocated branch/low-half field must
        // not change cache identity. An ordinary code-word write must.
        const auto& d=m.sections[1]; const auto original=memory[d.address-base];
        memory[d.address-base]^=0xff; assert(gcbe::module_code_key(guest,m)==key); memory[d.address-base]=original;
        for (const auto& site:m.sites) {
            auto& byte=memory[site.address-base+2];const auto b=byte; byte^=0x72;
            assert(gcbe::module_code_key(guest,m)==key);byte=b;
        }
        record(m);++complete;
    }
    gcbe::Module big; big.id=1600;
    big.sections={{base,5*1024*1024,true,false},{base+5*1024*1024,2*1024*1024,false,false}};
    for (std::uint32_t at=0;at<5*1024*1024;at+=4096) big.sites.push_back({base+at,bool(at&8192)});
    track=true;count=bytes=0;
    auto t0=std::chrono::steady_clock::now();
    volatile std::uint64_t bigkey=gcbe::module_code_key(guest,big);
    auto t1=std::chrono::steady_clock::now();
    track=false;
    std::fprintf(stderr,"5 MiB key: %zu allocs %zu bytes, %lld us\n",count,bytes,(long long)std::chrono::duration_cast<std::chrono::microseconds>(t1-t0).count());
    std::vector<std::uint8_t> out; std::string err;
    track=true;count=bytes=0;t0=std::chrono::steady_clock::now();assert(gcbe::module_dol(guest,big,out,err));t1=std::chrono::steady_clock::now();track=false;
    std::fprintf(stderr,"7 MiB DOL: %zu allocs %zu bytes, %lld us\n",count,bytes,(long long)std::chrono::duration_cast<std::chrono::microseconds>(t1-t0).count());
    record(big);
    std::fprintf(stderr,"%zu random modules and 1 multi-MiB module tested\n",complete);
}
