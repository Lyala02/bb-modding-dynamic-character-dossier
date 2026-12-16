// Emit the real primary catalogue for the browser preview. No copied art metadata.
::DynamicCharacterDossier <- {};
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/store.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/milestones.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/distinctions.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/camp_mentor.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/extensions.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/narrative.nut");
dofile(vargv[0]+"/mod/dynamic_character_dossier/core/apocryphal.nut");
function quoted(value) {
    local result="\"";
    for(local i=0;i<value.len();i++) {
        local c=value.slice(i,i+1);
        result+=c=="\\" ? "\\\\" : c=="\"" ? "\\\"" : c=="\n" ? "\\n" : c=="\r" ? "\\r" : c=="\t" ? "\\t" : c;
    }
    return result+"\"";
}
local M=::DynamicCharacterDossier.Milestones,d=::DynamicCharacterDossier.Store.newData(1,1,1,0,0,false),items=[];
foreach(def in M.Catalogue) M.award(d,def.id,null,"fixture",null,false);
local all=M.list(d);
foreach(def in M.Catalogue) foreach(item in all) if(item.ID==def.id)items.push(item);
if(vargv.len()>1 && vargv[1]=="display")items=M.displayList(all);
local fields=["ID","Name","Description","FlavorText","Family","Category","Rarity","Icon","Class","Tier","ProgressionFamily","Rank","DisplayHighestOnly","PassiveText","ActiveText","FamilyPassiveID","FamilyPassiveName","FamilyPassiveText"];
local rewards=::DynamicCharacterDossier.Distinctions.projection(d).Medals;
print("[");
foreach(index,definition in items) {
    local reward=::DynamicCharacterDossier.Distinctions.definition(definition.ID);
    definition.PassiveText <- reward==null ? "" : reward.PassiveText;
    definition.ActiveText <- reward==null ? "" : reward.ActiveText;
    local family=null;foreach(row in rewards)if(row.ID==definition.ID){family=row;break;}
    foreach(key in ["FamilyPassiveID","FamilyPassiveName","FamilyPassiveText"])definition[key] <- family==null ? "":family[key];
    if(index>0) print(",");
    print("{");local first=true;
    foreach(key in fields) {
        if(!first) print(",");first=false;
        local value=definition[key];
        print(quoted(key)+":"+(typeof value=="string" ? quoted(value) : value==null ? "null" : value.tostring()));
    }
    print("}");
}
print("]\n");
