#include "LeashConstants.h"

#include <Windows.h>
#include <winver.h>

#include <atomic>
#include <cstddef>
#include <vector>

#pragma comment(lib, "version.lib")

namespace SkyrimNetLeashed {
    namespace {
        // LookupForm walks the whole plugin list by name, and these run per actor pair on
        // every cache refresh. A miss is not stored, so a call before kDataLoaded cannot
        // pin null for the session. ESM forms stay valid across save loads.
        RE::TESFaction* CachedFaction(std::atomic<RE::TESFaction*>& a_slot, RE::FormID a_localFormID) {
            if (auto* cached = a_slot.load(std::memory_order_acquire)) {
                return cached;
            }
            auto* data = RE::TESDataHandler::GetSingleton();
            auto* faction = data ? data->LookupForm<RE::TESFaction>(a_localFormID, kLeashPluginName) : nullptr;
            if (faction) {
                a_slot.store(faction, std::memory_order_release);
            }
            return faction;
        }
    }

    RE::TESFaction* GetLeashedFaction() {
        static std::atomic<RE::TESFaction*> slot{nullptr};
        return CachedFaction(slot, kLeashedFactionFormID);
    }

    RE::TESFaction* GetLeasherFaction() {
        static std::atomic<RE::TESFaction*> slot{nullptr};
        return CachedFaction(slot, kLeasherFactionFormID);
    }

    bool IsLeashPluginLoaded() {
        auto* data = RE::TESDataHandler::GetSingleton();
        if (!data) {
            return false;
        }
        return data->LookupLoadedModByName(kLeashPluginName) ||
               data->LookupLoadedLightModByName(kLeashPluginName);
    }

    bool IsLeashFrameworkDllLoaded() { return GetModuleHandleA(kLeashFrameworkDll.data()) != nullptr; }

    namespace {
        // Packed major.minor.patch.build of the loaded LeashFramework.dll, 0 when unknown.
        std::uint64_t LeashFrameworkVersion() {
            static const std::uint64_t version = [] {
                HMODULE module = GetModuleHandleA(kLeashFrameworkDll.data());
                if (!module) {
                    return std::uint64_t{0};
                }
                char path[MAX_PATH]{};
                if (GetModuleFileNameA(module, path, MAX_PATH) == 0) {
                    return std::uint64_t{0};
                }
                DWORD handle = 0;
                const DWORD size = GetFileVersionInfoSizeA(path, &handle);
                if (size == 0) {
                    return std::uint64_t{0};
                }
                std::vector<std::byte> data(size);
                if (!GetFileVersionInfoA(path, 0, size, data.data())) {
                    return std::uint64_t{0};
                }
                VS_FIXEDFILEINFO* info = nullptr;
                UINT len = 0;
                if (!VerQueryValueA(data.data(), "\\", reinterpret_cast<void**>(&info), &len) || !info) {
                    return std::uint64_t{0};
                }
                const std::uint64_t v = (static_cast<std::uint64_t>(info->dwFileVersionMS) << 32) | info->dwFileVersionLS;
                SKSE::log::info("LeashFramework.dll version {}.{}.{}.{}", HIWORD(info->dwFileVersionMS), LOWORD(info->dwFileVersionMS),
                    HIWORD(info->dwFileVersionLS), LOWORD(info->dwFileVersionLS));
                return v;
            }();
            return version;
        }
    }

    bool LeashFrameworkAtLeast(std::uint16_t a_major, std::uint16_t a_minor, std::uint16_t a_patch) {
        const std::uint64_t want = (static_cast<std::uint64_t>(a_major) << 48) | (static_cast<std::uint64_t>(a_minor) << 32) |
                                   (static_cast<std::uint64_t>(a_patch) << 16);
        return LeashFrameworkVersion() >= want;
    }
}
