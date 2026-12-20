#include "Config.h"

#include "SkyrimNet/Api.h"

#include <Windows.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <limits>
#include <ranges>
#include <string>
#include <string_view>
#include <vector>

namespace SkyrimNetLeashed::WebUI::Config {
    namespace {
        constexpr const char* kPlugin = "SkyrimNet_Leashed";

        std::string GetValue(const char* a_path, const char* a_default) {
            return SkyrimNetLeashed::SkyrimNet::Api::GetPluginConfigValue(kPlugin, a_path, a_default);
        }

        std::string Lower(std::string a_value) {
            std::transform(a_value.begin(), a_value.end(), a_value.begin(), [](unsigned char ch) {
                return static_cast<char>(std::tolower(ch));
            });
            return a_value;
        }

        bool IsOneOf(std::string_view a_value, const std::vector<std::string_view>& a_allowed) {
            return std::ranges::any_of(a_allowed, [&](std::string_view allowed) { return allowed == a_value; });
        }

        bool ReadBool(const char* a_path, bool a_default) {
            const auto raw = Lower(GetValue(a_path, a_default ? "true" : "false"));
            if (raw == "true" || raw == "1" || raw == "yes") {
                return true;
            }
            if (raw == "false" || raw == "0" || raw == "no") {
                return false;
            }
            return a_default;
        }

        std::uint32_t ReadHotkey(const char* a_path, std::uint32_t a_default) {
            try {
                const auto value = std::stoul(GetValue(a_path, std::to_string(a_default).c_str()));
                if (value >= 1 && value <= 255) {
                    return static_cast<std::uint32_t>(value);
                }
            } catch (...) {
            }
            return a_default;
        }

        constexpr float kLengthFloor = 50.0F;
        constexpr float kLengthCeil = 2000.0F;

        // Keep in sync with the leash.settle.* / leash.distance.* defaultValue entries in the manifest.
        constexpr float kTightSettle = 50.0F;
        constexpr float kShortSettle = 90.0F;
        constexpr float kMiddleSettle = 150.0F;
        constexpr float kLongSettle = 240.0F;
        constexpr float kTightLength = 120.0F;
        constexpr float kShortLength = 220.0F;
        constexpr float kMiddleLength = 380.0F;
        constexpr float kLongLength = 580.0F;

        float ReadLength(const char* a_path, float a_default) {
            const auto fallback = std::to_string(static_cast<int>(a_default));
            try {
                const auto value = std::stof(GetValue(a_path, fallback.c_str()));
                if (value >= kLengthFloor && value <= kLengthCeil) {
                    return value;
                }
            } catch (...) {
            }
            return a_default;
        }
    }

    bool HotkeyEnabled() {
        return ReadBool("leash.controls.hotkeyEnabled", false);
    }

    std::uint32_t HotkeyVk() {
        return ReadHotkey("leash.controls.hotkey", 220);
    }

    std::uint32_t HotkeyDx() {
        const auto vk = HotkeyVk();
        const auto dx = MapVirtualKeyA(vk, MAPVK_VK_TO_VSC);
        return dx != 0 ? dx : 0x2B;
    }

    std::string VrButton() {
        auto value = Lower(GetValue("leash.controls.vrButton", "stick"));
        if (!IsOneOf(value, {"none", "a", "stick", "trigger", "touchpad", "grip"})) {
            return "stick";
        }
        return value;
    }

    std::string VrModifier() {
        auto value = Lower(GetValue("leash.controls.vrModifier", "grip"));
        if (!IsOneOf(value, {"none", "grip", "a", "stick", "trigger", "touchpad"})) {
            return "grip";
        }
        return value;
    }

    std::string VrHand() {
        auto value = Lower(GetValue("leash.controls.vrHand", "either"));
        if (!IsOneOf(value, {"either", "left", "right"})) {
            return "either";
        }
        return value;
    }

    std::string Distance() {
        auto value = Lower(GetValue("leash.ui.distance", "middle"));
        if (!IsOneOf(value, {"tight", "short", "middle", "long"})) {
            return "middle";
        }
        return value;
    }

    float DistanceMax(std::string_view a_token) {
        const auto token = Lower(std::string{a_token});
        if (token == "tight") {
            return ReadLength("leash.distance.tight", kTightLength);
        }
        // Papyrus NormalizeDistance accepts "close" as an LLM synonym for "short".
        if (token == "short" || token == "close") {
            return ReadLength("leash.distance.short", kShortLength);
        }
        if (token == "long") {
            return ReadLength("leash.distance.long", kLongLength);
        }
        return ReadLength("leash.distance.middle", kMiddleLength);
    }

    float DistanceMin(std::string_view a_token) {
        const auto token = Lower(std::string{a_token});
        float settle = kMiddleSettle;
        if (token == "tight") {
            settle = ReadLength("leash.settle.tight", kTightSettle);
        } else if (token == "short" || token == "close") {
            settle = ReadLength("leash.settle.short", kShortSettle);
        } else if (token == "long") {
            settle = ReadLength("leash.settle.long", kLongSettle);
        } else {
            settle = ReadLength("leash.settle.middle", kMiddleSettle);
        }
        const float catchUp = DistanceMax(token);
        if (settle > catchUp) {
            return catchUp;
        }
        return settle;
    }

    std::string DistanceFromLength(float a_maxLength) {
        if (a_maxLength <= 0.0F) {
            return "middle";
        }
        struct Candidate {
            const char* token;
            float length;
        };
        const Candidate candidates[] = {
            {"tight", DistanceMax("tight")},
            {"short", DistanceMax("short")},
            {"middle", DistanceMax("middle")},
            {"long", DistanceMax("long")},
        };
        const char* best = "middle";
        float bestDiff = std::numeric_limits<float>::max();
        for (const auto& candidate : candidates) {
            const float diff = std::abs(a_maxLength - candidate.length);
            if (diff < bestDiff) {
                bestDiff = diff;
                best = candidate.token;
            }
        }
        return best;
    }

    std::string LeashType() {
        auto value = Lower(GetValue("leash.ui.leashType", "rope"));
        if (!IsOneOf(value, {"chain", "rope", "magic"})) {
            return "rope";
        }
        return value;
    }

    std::string BodyPart() {
        auto value = Lower(GetValue("leash.ui.bodyPart", "neck"));
        if (!IsOneOf(value, {"neck", "wrists", "waist"})) {
            return "neck";
        }
        return value;
    }

    std::string TiePoint() {
        auto value = Lower(GetValue("leash.ui.tiePoint", "floor"));
        if (!IsOneOf(value, {"floor", "left", "back", "front", "right", "wall"})) {
            return "floor";
        }
        return value;
    }

    bool StruggleEnabled() {
        return ReadBool("leash.escape.enabled", true);
    }

    bool StandaloneLeash() {
        return ReadBool("leash.standalone", true);
    }

    float StruggleNarrationInterval() {
        constexpr float kDefault = 5.0F;
        constexpr float kMin = 1.0F;
        constexpr float kMax = 60.0F;
        try {
            const auto value = std::stof(GetValue("leash.escape.narrationInterval", "5"));
            if (value >= kMin && value <= kMax) {
                return value;
            }
        } catch (...) {
        }
        return kDefault;
    }

    float StruggleCooldown() {
        constexpr float kDefault = 20.0F;
        constexpr float kMin = 1.0F;
        constexpr float kMax = 120.0F;
        try {
            const auto value = std::stof(GetValue("leash.escape.cooldown", "20"));
            if (value >= kMin && value <= kMax) {
                return value;
            }
        } catch (...) {
        }
        return kDefault;
    }

    float StruggleMaxDuration() {
        constexpr float kDefault = 7.0F;
        constexpr float kMin = 1.0F;
        constexpr float kMax = 120.0F;
        try {
            const auto value = std::stof(GetValue("leash.escape.maxDuration", "7"));
            if (value >= kMin && value <= kMax) {
                return value;
            }
        } catch (...) {
        }
        return kDefault;
    }

    float DragEventInterval() {
        constexpr float kDefault = 5.0F;
        constexpr float kMin = 0.0F;
        constexpr float kMax = 60.0F;
        try {
            const auto value = std::stof(GetValue("leash.dragEventInterval", "5"));
            if (value >= kMin && value <= kMax) {
                return value;
            }
        } catch (...) {
        }
        return kDefault;
    }

    bool FallDamageEnabled() {
        return ReadBool("leash.injuryengine.fallDamage", true);
    }
}
