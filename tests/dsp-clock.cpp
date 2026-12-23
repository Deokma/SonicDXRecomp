#include "gcrt/dsp_clock.hpp"
#include <cstdint>
#include <limits>
#include <initializer_list>
using gcrt::dsp_cycles_from_ns;
static_assert(dsp_cycles_from_ns(0) == 0);
static_assert(dsp_cycles_from_ns(1000000000) == 81000000);
static_assert(dsp_cycles_from_ns(227000000000ull) == 18387000000ull);
static_assert(dsp_cycles_from_ns(228000000000ull) == 18468000000ull);
static_assert(dsp_cycles_from_ns(229000000000ull) == 18549000000ull);
int main() {
    for (auto ns : {std::uint64_t(227737581440), std::uint64_t(227737581441),
                    std::uint64_t(228000000000), std::numeric_limits<std::uint64_t>::max()}) {
        if (dsp_cycles_from_ns(ns) != static_cast<std::uint64_t>((__uint128_t(ns) * 81000000) / 1000000000)) return 1;
    }
}
