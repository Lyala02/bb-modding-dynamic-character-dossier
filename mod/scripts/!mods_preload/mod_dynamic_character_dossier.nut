::DynamicCharacterDossier <- {
    ID = "mod_dynamic_character_dossier",
    Version = "0.16.1",
    MH = null,
    Mod = null,
    TestMode = false,
    Loading = false
};
::DynamicCharacterDossier.MH = ::Hooks.register(
    ::DynamicCharacterDossier.ID, ::DynamicCharacterDossier.Version, "Dynamic Character Dossier"
);
::DynamicCharacterDossier.MH.require("mod_modern_hooks >= 0.6.0");
::DynamicCharacterDossier.MH.require("mod_msu >= 1.9.0");
::DynamicCharacterDossier.MH.queue(">mod_msu", function() {
    local D = ::DynamicCharacterDossier;
    D.Mod = ::MSU.Class.Mod(D.ID, D.Version, "Dynamic Character Dossier");
    ::include("dynamic_character_dossier/test_config");
    ::include("dynamic_character_dossier/native_batch_config");
    ::include("dynamic_character_dossier/core/store");
    ::include("dynamic_character_dossier/core/recruitment");
    ::include("dynamic_character_dossier/core/vanilla_memories");
    ::include("dynamic_character_dossier/core/milestones");
    ::include("dynamic_character_dossier/core/extensions");
    ::include("dynamic_character_dossier/core/narrative");
    ::include("dynamic_character_dossier/core/story_rewards");
    ::include("dynamic_character_dossier/core/distinctions");
    ::include("dynamic_character_dossier/core/apocryphal");
    ::include("dynamic_character_dossier/core/camp_mentor");
    ::include("dynamic_character_dossier/milestone_config");
    ::include("dynamic_character_dossier/core/personal_records");
    ::include("dynamic_character_dossier/core/epithets");
    ::include("dynamic_character_dossier/core/honours");
    ::include("dynamic_character_dossier/core/presentation");
    ::include("dynamic_character_dossier/core/retirement");
    ::include("dynamic_character_dossier/core/observations");
    ::include("dynamic_character_dossier/core/memorial_archive");
    ::include("dynamic_character_dossier/integration/characters");
    ::include("dynamic_character_dossier/core/builtin_queries");
    ::include("dynamic_character_dossier/integration/archive_codec");
    ::include("dynamic_character_dossier/integration/compact_codec");
    ::include("dynamic_character_dossier/core/archive_pages");
    ::include("dynamic_character_dossier/core/archive_search");
    ::include("dynamic_character_dossier/core/former_archive");
    ::include("dynamic_character_dossier/integration/archive_storage");
    ::include("dynamic_character_dossier/integration/memorials");
    ::include("dynamic_character_dossier/integration/memorial_events");
    ::include("dynamic_character_dossier/integration/former_brothers");
    ::include("dynamic_character_dossier/api");
    ::include("dynamic_character_dossier/integration/persistence");
    ::include("dynamic_character_dossier/integration/combat_context");
    ::include("dynamic_character_dossier/integration/observers");
    ::include("dynamic_character_dossier/integration/recovery");
    ::include("dynamic_character_dossier/integration/personalization");
    ::include("dynamic_character_dossier/integration/extensions");
    ::include("dynamic_character_dossier/integration/narrative");
    ::include("dynamic_character_dossier/integration/company_history");
    ::include("dynamic_character_dossier/integration/retirement");
    ::include("dynamic_character_dossier/integration/vanilla_memories_catalogue");
    ::include("dynamic_character_dossier/integration/vanilla_memories");
    ::include("dynamic_character_dossier/integration/ui");
    ::include("dynamic_character_dossier/integration/memorial_ui");
    ::include("dynamic_character_dossier/integration/distinctions");
    ::include("dynamic_character_dossier/integration/story_rewards");
    ::include("dynamic_character_dossier/integration/unwritten_blow");
    ::include("dynamic_character_dossier/integration/epithets");
    ::include("dynamic_character_dossier/integration/honours");
    if (D.TestMode) {
        ::include("dynamic_character_dossier/integration/self_test");
    }
    if (D.TestMode) ::include("dynamic_character_dossier/integration/test_controls");
    if(D.TestMode && D.NativeBatchConfig.Enabled) {
        ::include("dynamic_character_dossier/integration/native_batch");
        ::include("dynamic_character_dossier/integration/native_story_test");
    }
    ::logInfo("[DCD] MOD_LOADED version=" + D.Version + " api=" + ::Dossier.APIVersion + " test=" + D.TestMode
        + " feature=vanilla_memories actor_schema=" + D.Store.Schema + " archive_schema=1 codec=2 fresh_saves_only=true");
});
// Explicit dependency in MSU's VeryLate bucket ensures its save/load marker
// wrappers are inside our exception guard. Do not use the reserved Last bucket.
::DynamicCharacterDossier.MH.queue(">mod_msu",function() {
    ::include("dynamic_character_dossier/integration/save_recovery");
},::Hooks.QueueBucket.VeryLate);
