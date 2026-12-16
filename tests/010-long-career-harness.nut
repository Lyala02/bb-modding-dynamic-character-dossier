// Focused capacity/lifecycle regression: production facts, proofs, codec2 and
// paged living/Fallen/Former projections. No raised bounds or legacy migration.
local root=vargv[0],passed=0,owner="mod_career010";
function check(value,message){if(!value)throw message;passed++;}
function rejects(fn){try{fn();return false;}catch(error){return true;}}
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/extensions","core/narrative","core/distinctions","core/presentation",
    "core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,N=D.Narrative,C=D.CompactCodec,P=D.ArchivePages;
local definition={Name="An earned turning point",Description="A witnessed choice with a durable result.",Flavor="A life has more than one chapter.",
    Icon="ui/icons/special.png",Tier="Legendary",Hidden=false,Title="",Benefit=""};
for(local i=0;i<N.MaxAwards;i++)N.register(owner,owner+":award_"+i,definition);
D.Extensions.Frozen=true;
local career=S.newData(1,1,1,0,0,false);
career.Name <- "Alrik Україна 中";career.NameOnly <- career.Name;career.Title <- "the Remembered";
career.DaysWithCompany <- 1800;career.Level <- 33;career.Background <- "Farmhand";career.CurrentPermanentInjuries <- [];
S.record(career,"recruited",{},1);
local participants=[];
for(local i=0;i<8;i++)participants.push({UID=i+1,Role=i==0?"recipient":"witness",Name=i==0?career.Name:"Brother "+(i+1)});
local text="He returned the entrusted blade to its owner; the witnesses remembered the choice. Україна 中. ";
while(text.len()<256)text+="x";
text=text.slice(0,256);
function outcome(index){return {Event=owner+":turn_"+index,Choice=owner+":accepted",Instance=owner+":chain_"+(index/2),
    Title="A consequential choice "+index,Text=text,Participants=participants,Item="entrusted_blade"};}
// Forty-eight lasting outcomes represent 24 two-stage consequential stories.
// Routine battle/camp observations remain visible-history rows, not extra proofs.
for(local day=1;day<=1800;day++) {
    S.record(career,"battle_episode",{result="victory",personalKills=2,location="A long road"},day);
    if(day%3==0)S.record(career,"narrative_event",{event="camp_memory",choice="shared_watch",text="Shared an uneventful watch with the company."},day);
    if(day%37==0 && career.StoryData.Outcomes.len()<48) {
        local index=career.StoryData.Outcomes.len(),row=outcome(index);
        check(N.record(owner,career,row,day),"consequential long-career outcome accepted");
        if(index<N.MaxAwards)check(N.award(owner,career,owner+":award_"+index,N.key(row),day),"earned award keeps the corresponding accepted proof");
    }
}
career.Counters.battles=1800;career.Counters.kills=3600;
D.Milestones.evaluate(career,1800,1800,"observed");
check(S.HistoryLimit==256 && N.MaxOutcomes==64 && N.MaxAwards==16,"reviewed bounds remain unchanged");
check(career.History.len()==256 && career.StoryData.Outcomes.len()==48 && career.StoryData.Awards.len()==16,"long career fits 48 meaningful outcomes with 16 outcome slots reserved");
check(S.count(career,"battle_episode")==1800 && S.count(career,"narrative_event")==600,"trimmed routine history preserves lifetime observed counts");
local visible=0;foreach(entry in career.History)if(entry.Type=="narrative_outcome")visible++;
check(visible==48,"ordinary-history pressure retains every consequential Chronicle row");
local rollback=S.copy(career),packet=C.pack(career),reloaded=S.restore(C.unpack(packet),1);
check(P.same(career,reloaded),"same-build codec reload preserves exact typed living career and proof dates");
local projected=D.Presentation.prepare(S.copy(reloaded));
check(projected.History.len()==256 && projected.Summary.find("1800 battles")!=null,"long living career projects bounded readable history and native totals");
local participantRows=0;foreach(entry in projected.History)if(entry.Type=="narrative_outcome") {
    check(entry.Text==text && entry.RelatedParticipants.len()==8 && entry.RelatedParticipants[0].Name==career.Name,"Unicode and participant provenance survive crowded living presentation");participantRows++;
}
check(participantRows==48 && P.same(reloaded,career),"presentation leaves saved facts and all accepted outcomes unchanged");
// Admit the reserved sixteen, then refuse the 65th atomically. A duplicate is
// still idempotent at full capacity and cannot rewrite the original known date.
for(local i=48;i<64;i++)check(N.record(owner,career,outcome(i),1801+i),"reserved narrative capacity remains usable");
local full=S.copy(career);
check(!N.canRecordOutcomes(owner,career,[outcome(64)],1900) && rejects(function(){N.record(owner,career,outcome(64),1900);})
    && P.same(full,career),"65th outcome refuses without losing proofs, counts, visible history or awards");
check(N.canRecordOutcomes(owner,career,[outcome(0)],1900) && !N.record(owner,career,outcome(0),1900)
    && career.StoryData.Outcomes[0].Day==37,"repeated accepted outcome needs no slot and keeps its first date at capacity");
check(rollback.StoryData.Outcomes.len()==48 && S.restore(C.unpack(C.pack(rollback)),1).StoryData.Outcomes.len()==48,"rollback restores the earlier 48-outcome branch rather than merging later proofs");
// More anchors than visible rows can eventually evict old Chronicle rows. Their
// durable proof envelopes must still validate and qualify already-earned awards.
for(local i=0;i<300;i++)S.record(career,"legendary_deed",{text="A separately witnessed later deed "+i},1900+i);
check(career.History.len()==256 && career.StoryData.Outcomes.len()==64 && N.validateSaved(career).Awards.len()==16,"anchor saturation trims visible history without erasing accepted outcome proofs");
local retained=0;foreach(entry in career.History)if(entry.Type=="narrative_outcome")retained++;
check(retained==0,"regression exercises actual oldest-anchor trimming rather than assuming infinite visible history");
local former=S.copy(career);former.FormerUID <- 1;former.OriginalDossierUID <- 1;
former.Departure <- {Day=2201,Kind="dismissed",CompensationSelected=false};S.record(former,"dismissed",{},2201,{importance="anchor"});
local formerArchive=D.FormerArchive.newData();check(D.FormerArchive.add(formerArchive,former),"long Former career freezes through production archive owner");
local restoredFormer=D.FormerArchive.restore(P.pack(formerArchive)),formerView=D.Presentation.prepare(D.FormerArchive.get(restoredFormer,1));
check(formerView.History.len()==256 && formerView.StoryData.Outcomes.len()==64 && formerView.StoryData.Awards.len()==16
    && formerView.Summary.find("was dismissed on Day 2201")!=null,"long Former same-build reload preserves proofs and explicit departure summary");
local fallen=S.copy(career);fallen.MemorialUID <- 1;fallen.OriginalDossierUID <- 1;
fallen.Death <- {Day=2201,Kind="battle",Cause="A final battle"};S.record(fallen,"death",{cause="A final battle"},2201);
local memorial=D.MemorialArchive.newData();check(D.MemorialArchive.add(memorial,fallen),"long Fallen career freezes through production archive owner");
local restoredDead=P.restore(P.pack(memorial),"memorial",function(snapshot){return D.MemorialArchive.validateView(snapshot);});
local dead=D.MemorialArchive.get(restoredDead,1),deadView=D.Presentation.prepare(dead),deathRows=0;
foreach(entry in deadView.History)if(entry.Type=="death")deathRows++;
check(deathRows==1 && deadView.History.len()==256 && deadView.StoryData.Outcomes.len()==64 && deadView.StoryData.Awards.len()==16
    && deadView.Summary.find("fell on Day 2201")!=null,"long Fallen reload retains ending and durable narrative proof after visible-history saturation");
local bytes=0;foreach(chunk in packet.Chunks)bytes+=chunk.len();
print("PASS "+passed+" long career010 checks history=256 outcomes=48 reserve=16 awards=16 battles=1800 routine_memories=600 living_bytes="+bytes+" living_tokens="+packet.Tokens+"\n");
