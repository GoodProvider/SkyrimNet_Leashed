#pragma once

#include "PCH.h"

#include <string>

// Every armor, from any plugin, whose ArmorAddon model is a LeashFramework mesh (`Leash\*.nif`).
// Leash.esm's own seven plus copies such as DOM's DOMLeashNeckChain. Built once at kDataLoaded,
// read-only afterwards.
namespace SkyrimNetLeashed::LeashMeshes {
    void Scan();

    // First worn registered armor; a_foreignOnly skips Leash.esm's own forms.
    [[nodiscard]] RE::TESObjectARMO* WornLeashMesh(RE::Actor* a_actor, bool a_foreignOnly);
    [[nodiscard]] bool WearsLeashMesh(RE::Actor* a_actor);

    // From the nif name: "chain" / "magic" / "rope", and "neck" / "waist" / "wrists". "" if not registered.
    [[nodiscard]] std::string KindOf(RE::TESObjectARMO* a_armor);
    [[nodiscard]] std::string BodyOf(RE::TESObjectARMO* a_armor);
}
