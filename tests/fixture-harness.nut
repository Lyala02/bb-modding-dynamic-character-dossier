local root=vargv[0];
::DynamicCharacterDossier <- {};
dofile(root+"/mod/dynamic_character_dossier/core/store.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/fixture_memories.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/fixture_preview.nut");
local D=::DynamicCharacterDossier, S=D.Store, F=D.FixturePreview, checks=0;
function check(value,message) { if (!value) throw "FAIL "+message; checks++; }
function equal(a,b) {
    if (typeof a != typeof b) return false;
    if (typeof a == "table") {
        if (a.len() != b.len()) return false;
        foreach (key,value in a) if (!(key in b) || !equal(value,b[key])) return false;
        return true;
    }
    if (typeof a == "array") {
        if (a.len() != b.len()) return false;
        foreach (index,value in a) if (!equal(value,b[index])) return false;
        return true;
    }
    return a == b;
}
function withoutHistory(d) { local copy=D.Store.copy(d); delete copy.History; return copy; }
local d=S.newData(1,4,1,100,100,false), kept=[];
local actual=[
    {Type="first_battle",Data={}},
    {Type="narrative_event",Data={event="real_oath",choice="kept",text=D.FixtureMemories[0].text,title="The Red Oath"}},
    {Type="narrative_event",Data={event="other_event",choice="prepared",text="Prepared a dossier validation chronicle."}},
    {Type="narrative_event",Data={event="dcd_mvp_fixture",choice="different",text="Prepared a dossier validation chronicle."}},
    {Type="narrative_event",Data={event="dcd_mvp_fixture",choice="prepared",text="An authored event with different prose."}},
    {Type="test_note",Data={text="Chronicle scroll check 41 of 40."}},
    {Type="test_note",Data={text="Chronicle scroll check 1 of 40. "}},
    {Type="note",Data={text="Chronicle scroll check 1 of 40."}}
];
foreach (entry in actual) { S.record(d,entry.Type,entry.Data,1); kept.push(d.History.top()); }
for (local i=1;i<=40;i++) S.record(d,"test_note",{text="Chronicle scroll check "+i+" of 40."},2);
S.record(d,"narrative_event",{event="dcd_mvp_fixture",choice="prepared",text="Prepared a dossier validation chronicle."},2);
for (local i=0;i<40;i++) S.record(d,"fixture_memory",{category="events",title="The Red Oath",text="Repeated synthetic sample."},2);
d.Counters.victories=92;d.Counters.retreats=8;d.Milestones.veteran <- 3;
d.MilestoneDetails.veteran <- {day=3,source="observed",Data={}};
d.FirstKill={enemy="Brigand",day=2,first_lifetime=true};d.PermanentInjuryIDs["injury.missing_eye"] <- true;
local facts=withoutHistory(d);
check(F.replace(d,4)==81,"exact reserved fixture rows removed");
check(d.History.len()==48,"eight real rows and forty examples retained");
local originalOrder=true;
foreach (index,entry in kept) if (d.History[index] != entry) originalOrder=false;
check(originalOrder,"unrelated real entries and references retain original order");
check(equal(facts,withoutHistory(d)),"counters narrative milestones lifetime counts identity unchanged");
local distinct={}, samples={}, redOaths=0, previewDays=true, categories={};
foreach (entry in d.History) if (entry.Type == "fixture_memory") {
    distinct[entry.Data.text] <- true;samples[entry.Data.sample] <- true;
    categories[entry.Data.category] <- (entry.Data.category in categories ? categories[entry.Data.category] : 0)+1;
    if ("title" in entry.Data && entry.Data.title == "The Red Oath") redOaths++;
    if (entry.Day<1 || entry.Day>4 || typeof entry.Day != "integer") previewDays=false;
}
check(distinct.len()==40 && samples.len()==40,"forty distinct texts and stable sample IDs");
check(redOaths==1,"one synthetic Red Oath without deduplicating the real authored oath");
check(categories.events==10 && categories.battles==10 && categories.injuries==10 && categories.milestones==10,"all four filters represented");
check(previewDays,"sample dates use positive integer days and never exceed current day");
local once=S.copy(d);
check(F.replace(d,4)==40 && equal(once,d),"same-day refresh is deterministic and idempotent");
d.History[8].Data.text="changed preview";
check(D.FixtureMemories[0].text!="changed preview","inserted records are defensive copies of catalogue");
F.replace(d,4);
check(equal(once,d),"refresh reconstructs only synthetic presentation records");
local early=S.newData(2,1,1,0,0,false);
check(F.replace(early,1)==0 && early.History.len()==40,"fresh fixture receives forty rows without lifetime counts");
local allOne=true;foreach (entry in early.History) if (entry.Day != 1) allOne=false;
check(allOne && early.Counts.len()==0,"day-one examples are bounded and not recorded as observed facts");
local boundary=S.newData(3,4,1,0,0,false);
for(local i=0;i<S.HistoryLimit-40;i++) S.record(boundary,"real_memory",{sequence=i},1);
local boundaryCounts=S.copy(boundary.Counts);
check(F.replace(boundary,4)==0 && boundary.History.len()==S.HistoryLimit,"exactly enough room respects the 128-entry cap");
check(boundary.History[0].Data.sequence==0 && boundary.History[87].Data.sequence==87 && equal(boundary.Counts,boundaryCounts),"full result preserves all real rows and lifetime counts");
local busy=S.newData(4,4,1,0,0,false);
for(local i=0;i<S.HistoryLimit-39;i++) S.record(busy,"real_memory",{sequence=i},1);
S.record(busy,"fixture_memory",{text="Old preview"},1);
local beforeSkip=S.copy(busy), originalHistory=busy.History;
check(F.replace(busy,4)==-1 && equal(beforeSkip,busy) && busy.History==originalHistory,"no-room repair leaves even old synthetic rows untouched");
local full=S.newData(5,4,1,0,0,false);
for(local i=0;i<S.HistoryLimit;i++) S.record(full,"real_memory",{sequence=i},1);
local fullSnapshot=S.copy(full);
check(F.replace(full,4)==-1 && equal(fullSnapshot,full),"full 128 real histories are never trimmed for examples");
local badDay=0;try { F.replace(full,0); } catch(e) { badDay++; }
check(badDay==1 && equal(fullSnapshot,full),"invalid day cannot mutate dossier");
local malformed={Type="test_note",Data={text=17}};
check(!F.synthetic(malformed) && !F.synthetic({Type="test_note"}) && F.synthetic({Type="fixture_memory"}),"only reserved records match even with absent or non-string fields");
local rollback=S.restore(S.copy(once),1);
check(F.replace(rollback,4)==40 && equal(once,rollback),"restored presentation refresh remains idempotent");
check(S.has(rollback,"real_oath","kept") && S.has(rollback,"dcd_mvp_fixture","prepared") && S.count(rollback,"fixture_memory")==40,"durable facts and lifetime counts survive presentation-only repair");
print("PASS "+checks+" fixture preview checks\n");
