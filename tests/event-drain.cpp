// Link with gekko-recomp/runtime/src/events.cpp. No game files or GPU required.
#include "gcrt/runtime.hpp"
#include <cassert>
#include <vector>

namespace gcrt {
bool virtual_time = false;
std::atomic<bool> interrupt_check{false};
static std::uint64_t clock_ns = 100;
std::uint64_t now_ns() { return clock_ns; }
void advance_virtual_time(std::uint64_t t) { clock_ns = t; }
void set_virtual_deadline(std::uint64_t) {}
void raise_attention() {}
}

int main() {
    using namespace gcrt;
    std::vector<int> order;
    schedule_at(100, [&] {
        order.push_back(1);
        advance_virtual_time(120);  // Simulate an expensive callback.
    });
    schedule_at(100, [&] { order.push_back(2); });
    schedule_at(110, [&] { order.push_back(3); });
    assert(run_due_events());
    assert((order == std::vector<int>{1, 2}));
    assert(run_due_events());
    assert((order == std::vector<int>{1, 2, 3}));
    assert(!run_due_events());

    virtual_time = true;
    schedule_at(120, [&] {
        order.push_back(4);
        advance_virtual_time(140);
    });
    schedule_at(130, [&] { order.push_back(5); });
    assert(run_due_events());
    assert((order == std::vector<int>{1, 2, 3, 4, 5}));
    assert(!run_due_events());
}
