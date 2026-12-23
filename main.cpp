#include "gcrt/frontend.hpp"

int main(int argc, char** argv)
{
    // Discover functions from the player's supported disc on first launch.
    const gcrt::GameInfo game{
        .title = "Sonic Adventure DX",
        .efb_height = 480,
        .program = {},
        .expected_disc_id = "GXSE8P",
        .expected_disc_revision = 0,
        .port_author = "Deokma",
    };
    return gcrt::run_frontend(game, argc, argv);
}
