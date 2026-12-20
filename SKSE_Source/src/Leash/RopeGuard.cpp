#include "RopeGuard.h"

#include <algorithm>
#include <mutex>
#include <string_view>
#include <vector>

namespace SkyrimNetLeashed::RopeGuard {
    namespace {
        using Clock = std::chrono::steady_clock;

        constexpr auto kAfterDetach = 2s;
        // Still in the scene: the disconnect never came, so Leash Framework owns it as before.
        constexpr auto kStillAttached = 30s;

        struct HeldRope {
            RE::NiPointer<RE::NiAVObject> root;
            Clock::time_point heldAt;
            Clock::time_point detachedAt{};
        };

        std::mutex g_mutex;
        std::vector<HeldRope> g_ropes;

        // Where Leash Framework parents its ropes (GetDynamicNode in its StandaloneRope.cpp).
        RE::NiNode* DynamicNode(RE::TESObjectCELL* a_cell) {
            auto* loaded = a_cell && a_cell->IsAttached() ? a_cell->GetRuntimeData().loadedData : nullptr;
            if (!loaded || !loaded->cell3D) {
                return nullptr;
            }
            using Func = RE::NiAVObject* (*)(RE::TESObjectCELL*);
            static REL::Relocation<Func> func{REL::VariantID(18916, 19339, 0x28BF00)};
            auto* node = func(a_cell);
            return node ? node->AsNode() : nullptr;
        }

        bool HasRopeBone(RE::NiAVObject* a_object) {
            if (!a_object) {
                return false;
            }
            const std::string_view name{a_object->name.c_str() ? a_object->name.c_str() : ""};
            if (name.contains("Leash1")) {
                return true;
            }
            auto* node = a_object->AsNode();
            return node && std::ranges::any_of(node->GetChildren(), [](const auto& a_child) { return HasRopeBone(a_child.get()); });
        }
    }

    void Hold(RE::Actor* a_leashed) {
        Purge();
        auto* dynamicNode = a_leashed ? DynamicNode(a_leashed->GetParentCell()) : nullptr;
        if (!dynamicNode) {
            return;
        }
        std::size_t added = 0;
        {
            std::lock_guard lock{g_mutex};
            for (const auto& child : dynamicNode->GetChildren()) {
                // Our own reference first: the scene may change while the bones are searched.
                RE::NiPointer<RE::NiAVObject> root{child};
                if (!root || !HasRopeBone(root.get())) {
                    continue;
                }
                const auto held = std::ranges::find(g_ropes, root, &HeldRope::root);
                if (held != g_ropes.end()) {
                    held->heldAt = Clock::now();
                } else {
                    g_ropes.push_back({root, Clock::now()});
                    ++added;
                }
            }
        }
        if (added > 0) {
            SKSE::log::info("RopeGuard: holding {} standalone rope(s) near {:08X}", added, a_leashed->GetFormID());
        }
    }

    void Purge() {
        // Released after the lock: the last reference frees the whole rope.
        std::vector<HeldRope> expired;
        {
            std::lock_guard lock{g_mutex};
            const auto now = Clock::now();
            std::erase_if(g_ropes, [&](HeldRope& a_rope) {
                bool done = false;
                if (a_rope.root->parent) {
                    a_rope.detachedAt = {};
                    done = now - a_rope.heldAt > kStillAttached;
                } else if (a_rope.detachedAt == Clock::time_point{}) {
                    a_rope.detachedAt = now;
                } else {
                    done = now - a_rope.detachedAt > kAfterDetach;
                }
                if (done) {
                    expired.push_back(a_rope);
                }
                return done;
            });
        }
    }
}
