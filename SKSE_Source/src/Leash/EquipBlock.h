#pragma once

#include "PCH.h"

// Stops a wrist-leashed actor from equipping weapons, torches and shields.
namespace SkyrimNetLeashed::EquipBlock {
    // Call once, at kDataLoaded. Logs and carries on if the hook cannot be installed.
    void Install();
}
