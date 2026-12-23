#include "gcrt/runtime.hpp"

#include <cassert>
#include <cstdio>

extern "C" void hle_SonicYield(gc_ctx*);
extern "C" void hle_SonicStart(gc_ctx*);

namespace {
using namespace gcrt;
constexpr unsigned selector = 0x8010f000;
constexpr unsigned parent = 0x80120000;
constexpr unsigned child = 0x80120100;
constexpr unsigned enter_pc = 0x80130000;
constexpr unsigned exit_pc = 0x80130004;
constexpr unsigned child_sp = 0x80170000;
unsigned phase;
bool stay_on_task;

void select_task(gc_ctx*) {
    if (stay_on_task) return;
    write32(selector, read32(selector) == parent ? child : parent);
}

void run_child(gc_ctx* c) {
    assert(c->r[1] == child_sp && c->r[3] == 17 && c->lr == exit_pc);
    assert(phase == 0);
    phase = 1;
    volatile unsigned local = 42;
    c->r[30] = 123;
    c->f[14] = -2.5;
    c->lr = enter_pc + 0x20;
    hle_SonicYield(c);
    assert(phase == 2 && local == 42);
    assert(c->r[1] == child_sp && c->r[30] == 123 && c->f[14] == -2.5);
    assert(c->lr == enter_pc + 0x20);
    phase = 3;
}

void exit_child(gc_ctx* c) {
    assert(phase == 3 && read32(selector) == child);
    write32(selector, parent);
    phase = 4;
    hle_SonicStart(c);
}
} // namespace

int main() {
    using namespace gcrt;
    if (!memory_init()) return 2;
    cpu_init({});
    const gc_func_entry routines[] = {
        {enter_pc, enter_pc + 4, run_child},
        {exit_pc, exit_pc + 4, exit_child},
        {0x802ce7a4u, 0x802ce7f4u, select_task}
    };
    register_functions(routines, 3);
    // Signed low half of the scheduler's relocated global address.
    write32(0x802cdc38, 0x3dc08011);
    write32(0x802cdc3c, 0x39cef000);
    gc_ctx* c = current_context();
    c->mem = gc_mem;
    c->r[1] = 0x80180000;
    c->r[30] = 987;
    c->f[14] = 3.25;
    c->lr = 0x80131004;
    write32(selector, parent);
    stay_on_task = true;
    hle_SonicYield(c);
    assert(c->r[1] == 0x80180000 && c->r[30] == 987 && c->f[14] == 3.25);
    assert(c->lr == 0x80131004 && fiber_count() == 1);
    stay_on_task = false;
    for (unsigned round = 0; round < 3; ++round) {
        phase = 0;
        write32(selector, parent);
        constexpr auto frame = child_sp - 0x190;
        write32(child + 0x10, frame);
        write32(frame + 12, 17);
        write32(frame + 0x188, enter_pc);
        write32(frame + 0x194, exit_pc);
        hle_SonicYield(c);
        assert(phase == 1 && read32(selector) == parent);
        assert(c->r[1] == 0x80180000 && c->r[30] == 987 && c->f[14] == 3.25);
        assert(c->lr == 0x80131004 && fiber_count() == 2);
        if (round == 1) {
            // Cancel a suspended child and reinitialize its frame in place.
            // An old native call chain must never resume on the new stack.
            phase = 0;
            write32(frame + 12, 17);
            write32(frame + 0x188, enter_pc);
            write32(frame + 0x194, exit_pc);
            hle_SonicYield(c);
            assert(phase == 1 && read32(selector) == parent && fiber_count() == 2);
        }
        phase = 2;
        hle_SonicYield(c);
        assert(phase == 4 && fiber_count() == 1);
    }
    std::puts("Sonic task yield, switch, return, cancellation and reuse passed");
}
