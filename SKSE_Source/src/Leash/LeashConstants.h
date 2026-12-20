#pragma once

#include "PCH.h"

namespace SkyrimNetLeashed {
    constexpr std::string_view kLeashPluginName = "Leash.esm";
    constexpr RE::FormID kLeashedFactionFormID = 0xD6A;
    constexpr RE::FormID kLeasherFactionFormID = 0xD6B;
    constexpr std::string_view kLeashFrameworkDll = "LeashFramework.dll";
    // How far NearestHolder will look when guessing the holder of a leash we never
    // saw applied. Four times the default "long" leash length.
    constexpr float kHolderSearchRadius = 1200.0F;

    [[nodiscard]] RE::TESFaction* GetLeashedFaction();
    [[nodiscard]] RE::TESFaction* GetLeasherFaction();
    [[nodiscard]] bool IsLeashPluginLoaded();
    [[nodiscard]] bool IsLeashFrameworkDllLoaded();
    // True when the loaded LeashFramework.dll is at least this file version. Read once.
    // Standalone (no-armor) ropes arrived in 1.1.7; 1.1.8 fixed their world bounds.
    [[nodiscard]] bool LeashFrameworkAtLeast(std::uint16_t a_major, std::uint16_t a_minor, std::uint16_t a_patch);
}
