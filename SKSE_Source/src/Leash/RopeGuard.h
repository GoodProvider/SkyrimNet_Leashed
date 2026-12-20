#pragma once

#include "PCH.h"

// Leash Framework (1.1.8) frees a standalone rope on the Papyrus thread that disconnects it. If the
// main thread is drawing that rope at the time, the game crashes in the renderer. Holding our own
// reference across the disconnect keeps the geometry alive until no frame can still be using it.
namespace SkyrimNetLeashed::RopeGuard {
    // Any thread. Call right before a LeashFramework call that ends or replaces a_leashed's leash.
    void Hold(RE::Actor* a_leashed);
    // Any thread. Drops ropes that left the scene a while ago.
    void Purge();
}
