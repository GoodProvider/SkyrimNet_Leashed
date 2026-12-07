#include "LeashMeshes.h"

#include <cctype>
#include <string_view>
#include <unordered_map>

namespace SkyrimNetLeashed::LeashMeshes {
    namespace {
        struct MeshInfo {
            std::string kind;
            std::string body;
            bool fromLeashEsm{false};
        };

        std::unordered_map<RE::FormID, MeshInfo> g_meshes;
        std::uint32_t g_slotMask{0};

        std::string Lower(std::string_view a_text) {
            std::string out;
            out.reserve(a_text.size());
            for (const unsigned char ch : a_text) {
                out.push_back(static_cast<char>(std::tolower(ch)));
            }
            return out;
        }

        // `Leash\neckchain.nif`, `leash/neck_chain.nif`, optionally under `meshes\`.
        bool IsLeashModel(const std::string& a_lowerPath) {
            std::string_view path{a_lowerPath};
            if (path.starts_with("meshes\\") || path.starts_with("meshes/")) {
                path.remove_prefix(7);
            }
            return path.starts_with("leash\\") || path.starts_with("leash/");
        }

        MeshInfo InfoFromModel(const std::string& a_lowerPath) {
            const auto slash = a_lowerPath.find_last_of("\\/");
            const std::string file = slash == std::string::npos ? a_lowerPath : a_lowerPath.substr(slash + 1);
            MeshInfo info;
            if (file.find("chain") != std::string::npos) {
                info.kind = "chain";
            } else if (file.find("magic") != std::string::npos || file.find("runic") != std::string::npos) {
                info.kind = "magic";
            } else {
                info.kind = "rope";
            }
            if (file.find("body") != std::string::npos) {
                info.body = "waist";
            } else if (file.find("hand") != std::string::npos) {
                info.body = "wrists";
            } else {
                info.body = "neck";
            }
            return info;
        }

        const MeshInfo* Find(RE::TESObjectARMO* a_armor) {
            if (!a_armor) {
                return nullptr;
            }
            const auto it = g_meshes.find(a_armor->GetFormID());
            return it != g_meshes.end() ? &it->second : nullptr;
        }
    }

    void Scan() {
        g_meshes.clear();
        g_slotMask = 0;
        auto* dataHandler = RE::TESDataHandler::GetSingleton();
        if (!dataHandler) {
            return;
        }
        std::size_t foreign = 0;
        for (auto* armor : dataHandler->GetFormArray<RE::TESObjectARMO>()) {
            if (!armor) {
                continue;
            }
            for (auto* addon : armor->armorAddons) {
                if (!addon) {
                    continue;
                }
                bool matched = false;
                for (auto& model : addon->bipedModels) {
                    const char* raw = model.GetModel();
                    if (!raw || raw[0] == '\0') {
                        continue;
                    }
                    const std::string path = Lower(raw);
                    if (!IsLeashModel(path)) {
                        continue;
                    }
                    MeshInfo info = InfoFromModel(path);
                    const auto* file = armor->GetFile(0);
                    info.fromLeashEsm = file && Lower(file->GetFilename()) == "leash.esm";
                    if (!info.fromLeashEsm) {
                        ++foreign;
                        SKSE::log::info("LeashMeshes: {:08X} '{}' ({}) model '{}' kind={} body={}", armor->GetFormID(),
                            armor->GetName(), file ? file->GetFilename() : "?", raw, info.kind, info.body);
                    }
                    g_meshes.emplace(armor->GetFormID(), std::move(info));
                    g_slotMask |= armor->bipedModelData.bipedObjectSlots.underlying();
                    matched = true;
                    break;
                }
                if (matched) {
                    break;
                }
            }
        }
        SKSE::log::info("LeashMeshes: {} leash-mesh armors ({} outside Leash.esm), slot mask {:08X}", g_meshes.size(), foreign, g_slotMask);
    }

    RE::TESObjectARMO* WornLeashMesh(RE::Actor* a_actor, bool a_foreignOnly) {
        if (!a_actor || g_meshes.empty()) {
            return nullptr;
        }
        for (std::uint32_t bit = 0; bit < 32; ++bit) {
            const std::uint32_t slot = 1u << bit;
            if ((g_slotMask & slot) == 0) {
                continue;
            }
            auto* worn = a_actor->GetWornArmor(static_cast<RE::BGSBipedObjectForm::BipedObjectSlot>(slot));
            const auto* info = Find(worn);
            if (info && (!a_foreignOnly || !info->fromLeashEsm)) {
                return worn;
            }
        }
        return nullptr;
    }

    bool WearsLeashMesh(RE::Actor* a_actor) {
        return WornLeashMesh(a_actor, false) != nullptr;
    }

    std::string KindOf(RE::TESObjectARMO* a_armor) {
        const auto* info = Find(a_armor);
        return info ? info->kind : std::string{};
    }

    std::string BodyOf(RE::TESObjectARMO* a_armor) {
        const auto* info = Find(a_armor);
        return info ? info->body : std::string{};
    }
}
