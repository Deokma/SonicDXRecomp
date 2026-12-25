// Synthetic host-time regression; link with runtime/src/events.cpp, no game or GPU.
#include "gcrt/runtime.hpp"
#include <cassert>
#include <chrono>
#include <thread>
#include <vector>

namespace gcrt {
bool virtual_time = false;
std::atomic<bool> interrupt_check{false};
std::atomic<unsigned> attention_count{0};
std::uint64_t now_ns() {
    return std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count();
}
void advance_virtual_time(std::uint64_t) {}
void set_virtual_deadline(std::uint64_t) {}
void raise_attention() { attention_count.fetch_add(1, std::memory_order_relaxed); }
}

namespace {
using namespace std::chrono_literals;
void expect_attention(unsigned count) {
    auto until = std::chrono::steady_clock::now() + 2s;
    while (gcrt::attention_count.load(std::memory_order_relaxed) < count &&
           std::chrono::steady_clock::now() < until)
        std::this_thread::sleep_for(1ms);
    assert(gcrt::attention_count.load(std::memory_order_relaxed) >= count);
}
constexpr std::uint64_t ms = 1000000;
}

int main() {
    using namespace gcrt;
    std::vector<int> order;
    events_start();

    // A due event can remain pending while the guest/GX is busy. The timer must
    // not repeatedly wake and reassert attention for an unchanged queue head.
    schedule_at(now_ns() + 100 * ms, [&] { order.push_back(1); });
    expect_attention(1);
    std::this_thread::sleep_for(25ms);
    std::fprintf(stderr, "Pending deadline: %u attention signals after 25 ms\n", attention_count.load());
    assert(attention_count.load() == 1);
    assert(run_due_events());
    assert((order == std::vector<int>{1}));

    // Ack wakes the timer and rearms the next deadline, preserving FIFO order
    // of two equal timestamps and not raising attention twice for them.
    const std::uint64_t equal = now_ns() + 100 * ms;
    schedule_at(equal, [&] { order.push_back(2); });
    schedule_at(equal, [&] { order.push_back(3); });
    expect_attention(2);
    assert(attention_count.load() == 2);
    assert(run_due_events());
    assert((order == std::vector<int>{1, 2, 3}));

    // Cancel a signalled head while the timer awaits guest acknowledgement.
    const EventId cancelled = schedule_at(now_ns() + 100 * ms, [&] { order.push_back(4); });
    expect_attention(3);
    cancel(cancelled);
    // An earlier new event must interrupt waiting for a later deadline.
    const EventId late = schedule_at(now_ns() + 2000 * ms, [&] { order.push_back(5); });
    schedule_at(now_ns() + 100 * ms, [&] { order.push_back(6); });
    expect_attention(4);
    assert(run_due_events());
    assert((order == std::vector<int>{1, 2, 3, 6}));
    cancel(late);
    assert(!run_due_events());

    // Stop while acknowledgement is still pending. Join must not deadlock.
    const EventId stop = schedule_at(now_ns() + 100 * ms, [&] { order.push_back(7); });
    expect_attention(5);
    events_stop();
    cancel(stop);
}
