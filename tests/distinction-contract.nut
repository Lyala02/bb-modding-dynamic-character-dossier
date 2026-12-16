// Stable characterization of all shipped distinction definitions.
::DynamicCharacterDossier <- {};
foreach(file in ["store","milestones","distinctions","camp_mentor"])
    dofile(vargv[0]+"/mod/dynamic_character_dossier/core/"+file+".nut");
foreach(def in ::DynamicCharacterDossier.Distinctions.Catalogue) {
    print(def.ID+"|"+def.Name+"|"+def.Group+"|"+def.Rank+"\n");
    print(def.PassiveText+"\n"+def.ActiveText+"\n");
    foreach(kind in ["Passive","Active"]) foreach(effect in def[kind])
        print(kind+"|"+effect.Stat+"|"+effect.Value+"|"+effect.Condition+"|"+effect.Phase+"\n");
}
