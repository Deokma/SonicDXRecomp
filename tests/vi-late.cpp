// Link with vi.cpp and events.cpp; uses a fake host clock, no disc or graphics.
#include "gcrt/devices.hpp"
#include "gcrt/runtime.hpp"
#include <cassert>
#include <cstdio>

std::uint8_t* gc_mem = nullptr;  // Slip mode is disabled; no guest RAM accessed.
namespace gcrt {
bool virtual_time = false;
std::atomic<bool> interrupt_check{false};
static std::uint64_t clock_ns = 1000000000;
static Device* vi_dev;
std::uint64_t now_ns() { return clock_ns; }
void advance_virtual_time(std::uint64_t t) { clock_ns = t; }
void set_virtual_deadline(std::uint64_t) {}
void raise_attention() {}
void interrupts_changed() {}
void log(const char*, ...) {}
void register_device(std::uint32_t addr, std::uint32_t, Device* dev) {
    assert(addr == 0x2000);
    vi_dev = dev;
}
}

int main() {
    using namespace gcrt;
    constexpr std::uint64_t frame = 33366700, line = frame / 525;
    const auto start = now_ns();
    unsigned hooks = 0;
    vi_init([&](std::uint32_t, std::uint64_t field) { assert(field == ++hooks); });
    vi_dev->write16(0x30, 0x1000 | 100);
    vi_dev->write16(0x34, 0x1000 | 300);
    vi_dev->write16(0x38, 0x1000 | 600); // Invalid for NTSC.
    advance_virtual_time(start + 99 * line);
    assert(run_due_events() && hooks == 1);
    assert(vi_dev->read16(0x30) & 0x8000);
    assert(!(vi_dev->read16(0x34) & 0x8000));
    vi_dev->write16(0x30, 0x1000 | 100);
    // Pause until line 103 of the next frame, beyond both compare points
    // but with a beam position that numerically looks like only 3 lines later.
    advance_virtual_time(start + frame + 102 * line);
    assert(run_due_events() && hooks == 2);
    assert(vi_dev->read16(0x30) & 0x8000);
    assert(vi_dev->read16(0x34) & 0x8000);
    assert(!(vi_dev->read16(0x38) & 0x8000));
    assert(!run_due_events() && hooks == 2);
    std::puts("VI compare latches survive a full-frame host delay");
}
