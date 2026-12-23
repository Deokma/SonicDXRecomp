#include "gcrt/input.hpp"
#include <cassert>
#include <string>

int main() {
    using namespace gcrt;
    InputScript run;
    std::string err;
    // Confirm timed neutral, Start, A, and stick events independently of a controller.
    assert(run.parse("5:start,5.25:-,12:a+sup,12.25:-", err));
    assert(run.buttons(4.99) == 0);
    assert(run.buttons(5.1) == PAD_START);
    assert(run.buttons(5.25) == 0);
    PadState pad;
    pad.connected = true;
    run.apply(12.1, pad);
    assert(pad.buttons == PAD_A);
    assert(pad.stick_y > 128);
    assert(run.buttons(12.25) == 0);
}
