#include "EquipBlock.h"

#include "LeashMeshes.h"
#include "LeashState.h"

#include <Windows.h>
#include <detours/detours.h>

#include <atomic>
#include <chrono>

namespace SkyrimNetLeashed::EquipBlock {
    namespace {
        // The engine's inner equip call, which NPC AI also uses directly. Same target and approach as
        // Devious Devices NG's InventoryFilter (EquipObject2 in its Hooks.h); Detours chains the two hooks.
        using EquipFunc = std::uintptr_t (*)(RE::ActorEquipManager*, RE::Actor*, RE::TESBoundObject*, std::uintptr_t, std::uintptr_t);
        EquipFunc g_original{nullptr};

        constexpr RE::FormID kUnarmed = 0x1F4;

        [[nodiscard]] bool NeedsHands(RE::TESBoundObject* a_item) {
            switch (a_item->GetFormType()) {
                case RE::FormType::Weapon:
                    return a_item->GetFormID() != kUnarmed;
                case RE::FormType::Light:
                    return true;
                case RE::FormType::Armor: {
                    auto* armor = a_item->As<RE::TESObjectARMO>();
                    // The hand chain of a wrist leash sits in the shield slot.
                    return armor && armor->IsShield() && LeashMeshes::KindOf(armor).empty();
                }
                default:
                    return false;
            }
        }

        // True at most once per interval; NPC AI can retry the same weapon many times a second.
        [[nodiscard]] bool Due(std::atomic<std::int64_t>& a_last, std::chrono::milliseconds a_interval) {
            const auto now = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
            auto last = a_last.load();
            return (last == 0 || now - last >= a_interval.count()) && a_last.compare_exchange_strong(last, now);
        }

        void Report(RE::Actor* a_actor, RE::TESBoundObject* a_item) {
            static std::atomic<std::int64_t> lastMessage{0};
            static std::atomic<std::int64_t> lastLog{0};
            if (a_actor->IsPlayerRef() && Due(lastMessage, 1s)) {
                RE::SendHUDMessage::ShowHUDMessage("You can't equip this with your hands leashed.");
            }
            if (Due(lastLog, 5s)) {
                SKSE::log::info("EquipBlock: {:08X} is wrist-leashed, refused {:08X} '{}'", a_actor->GetFormID(), a_item->GetFormID(), a_item->GetName());
            }
        }

        std::uintptr_t EquipHook(RE::ActorEquipManager* a_manager, RE::Actor* a_actor, RE::TESBoundObject* a_item, std::uintptr_t a_params, std::uintptr_t a_unk) {
            if (a_actor && a_item && NeedsHands(a_item) && LeashState::IsWristLeashed(a_actor)) {
                Report(a_actor, a_item);
                return 0;
            }
            return g_original(a_manager, a_actor, a_item, a_params, a_unk);
        }
    }

    void Install() {
        if (g_original) {
            return;
        }
        g_original = reinterpret_cast<EquipFunc>(REL::VariantID(37974, 38929, 0x642E30).address());
        LONG error = DetourTransactionBegin();
        if (error == NO_ERROR) {
            DetourUpdateThread(GetCurrentThread());
            error = DetourAttach(reinterpret_cast<PVOID*>(&g_original), reinterpret_cast<PVOID>(&EquipHook));
            if (error == NO_ERROR) {
                error = DetourTransactionCommit();
            } else {
                DetourTransactionAbort();
            }
        }
        if (error == NO_ERROR) {
            SKSE::log::info("EquipBlock: equip hook installed");
        } else {
            SKSE::log::error("EquipBlock: equip hook failed ({}); wrist-leashed actors can equip weapons", error);
        }
    }
}
