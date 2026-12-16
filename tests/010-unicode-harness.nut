// Actual Squirrel VM byte semantics: accept valid Unicode within existing byte
// caps, reject broken UTF-8/control paragraphs before any proof is committed.
local root=vargv[0],passed=0,owner="mod_unicode010";
function check(value,message){if(!value)throw message;passed++;}
function rejects(fn){try{fn();return false;}catch(error){return true;}}
function bytes(values){local out="";foreach(value in values)out+=format("%c",value);return out;}
::DynamicCharacterDossier <- {};
foreach(file in ["store","recruitment"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local R=::DynamicCharacterDossier.Recruitment;
check(!("Extensions" in ::DynamicCharacterDossier) && R.validate(R.unknown()).Kind=="unknown" && R.validate(null)==null,
    "isolated Store/Recruitment load preserves optional empty fields and null context without Extensions");
foreach(file in ["milestones","extensions","narrative","story_rewards"])
    dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
local D=::DynamicCharacterDossier,E=D.Extensions,N=D.Narrative,S=D.Store;
foreach(sample in ["Alrik","René","Україна","中","🛡","René Україна 中 🛡"])
    check(E.text(sample,80,"participant name")==sample,"well-formed one/two/three/four-byte prose roundtrips: "+sample);
local invalid=[
    [0x80],[0xbf],[0xc0,0xaf],[0xc1,0xbf],[0xc2],[0xc2,0x20],
    [0xe0,0x80,0xaf],[0xe1,0x80],[0xe1,0x20,0x80],[0xed,0xa0,0x80],[0xed,0xbf,0xbf],
    [0xf0,0x80,0x80,0xaf],[0xf0,0x90,0x80],[0xf0,0x90,0x20,0x80],[0xf4,0x90,0x80,0x80],
    [0xf5,0x80,0x80,0x80],[0xfe],[0xff],[0],[9],[10],[13],[31],[127],[0xc2,0x80],[0xc2,0x9f],
    [0xe2,0x80,0xa8],[0xe2,0x80,0xa9]
];
foreach(sequence in invalid) {
    local value=bytes(sequence);
    check(rejects(function(){E.text(value,80,"participant name");}),"malformed, non-scalar or control text is rejected");
    local context=R.unknown();context.Title=value;
    check(rejects(function(){R.validate(context);}),"recruitment independently rejects the same malformed/control paragraph");
}
local name="",text="";
for(local i=0;i<20;i++)name+="🛡";
for(local i=0;i<64;i++)text+="🛡";
check(name.len()==80 && text.len()==256 && E.text(name,80,"name")==name && E.text(text,256,"outcome")==text,"exact UTF-8 byte caps admit complete four-byte code points");
check(rejects(function(){E.text(name+"x",80,"name");}) && rejects(function(){E.text(text+"x",256,"outcome");}),"Unicode does not widen name/outcome byte caps");
check(rejects(function(){E.owner("mod_rené");}) && rejects(function(){E.id(owner,owner+":中");}),"provider and semantic ID namespaces retain their ASCII contract");
local settlement=R.unknown();settlement.Kind="settlement";settlement.SettlementID=1;
settlement.Settlement="Évreux Україна 中 🛡";settlement.Region="Північ";settlement.Terrain="Forêt";
check(R.validate(settlement)==settlement && R.location(settlement)==settlement.Settlement
    && R.describe(settlement).find(settlement.Settlement)!=null,"localized settlement, region and terrain survive recruitment validation and prose");
local event=R.unknown();event.Kind="event";event.Event=owner+":hire";event.Owner=owner;event.Title=name;event.Text=text;
check(R.validate(event)==event && R.describe(event).find(name)!=null && R.describe(event).find(text)!=null,"localized event title/text preserve exact 80/256-byte boundaries");
local invalidEvent=D.Store.copy(event);invalidEvent.Title+="x";
check(rejects(function(){R.validate(invalidEvent);}),"recruitment title stays capped at 80 UTF-8 bytes");
invalidEvent=D.Store.copy(event);invalidEvent.Text+="x";
check(rejects(function(){R.validate(invalidEvent);}),"recruitment prose stays capped at 256 UTF-8 bytes");
local source="";for(local i=0;i<64;i++)source+="x";
event.Event=source;event.Owner=source;check(R.validate(event)==event,"recruitment event/owner retain the 64-byte limit");
invalidEvent=D.Store.copy(event);invalidEvent.Owner+="x";
check(rejects(function(){R.validate(invalidEvent);}),"recruitment source cannot exceed its existing byte limit");
E.provider(owner,true);E.Frozen=true;
local data=S.newData(1,1,1,0,0,false),row={Event=owner+":choice",Choice=owner+":kept",Instance=owner+":one",
    Title="Une vie racontée 中",Text=text,Participants=[{UID=1,Role="recipient",Name=name}],Item=""};
check(N.record(owner,data,row,1) && data.StoryData.Outcomes[0].Outcome.Text==text
    && data.StoryData.Outcomes[0].Outcome.Participants[0].Name==name,"public narrative admission keeps exact Unicode outcome and participant bytes");
local originalCount=data.History.len();
local bad=S.copy(row);bad.Instance=owner+":broken";bad.Text=bytes([0xed,0xa0,0x80]);
check(rejects(function(){N.record(owner,data,bad,2);}) && data.History.len()==originalCount && data.StoryData.Outcomes.len()==1,"invalid Unicode refuses atomically before history or proof changes");
bad=S.copy(row);bad.Instance=owner+":bad_name";bad.Participants[0].Name=bytes([0xf4,0x90,0x80,0x80]);
check(rejects(function(){N.record(owner,data,bad,2);}) && data.StoryData.Outcomes.len()==1,"invalid participant name cannot smuggle a broken Unicode proof");
check(S.restore(S.copy(data),1).StoryData.Outcomes[0].Outcome.Text==text,"saved narrative validation accepts the same Unicode bytes on reload");
data.Recruitment=settlement;check(S.restore(S.copy(data),1).Recruitment.Settlement==settlement.Settlement,"localized native recruitment survives independent saved dossier validation");
print("PASS "+passed+" unicode010 byte-contract checks\n");
