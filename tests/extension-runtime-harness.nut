// The actual current core/runtime, disposable actor/flag/roster facades and the
// real authored archive summary implementation. No game process is launched.
local root=vargv[0],checks=0,hooks={},day=7,tactical=false,ready=true,warnings=[],getHook=null,dayHook=null;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
    if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
    return a==b;
}
::logWarning <- function(message){warnings.push(message);};
::DynamicCharacterDossier <- {Loading=false,CampaignEpoch=1,MH={hook=function(path,callback){local q={onUpdate=null,onCombatFinished=null};hooks[path] <- q;callback(q);}}};
local D=::DynamicCharacterDossier;
foreach(file in ["store","milestones","distinctions","camp_mentor"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
dofile(root+"/mod/dynamic_character_dossier/core/extensions.nut");
local S=D.Store,E=D.Extensions,M=D.Milestones;
function flags(uid){return {UID=uid};}
function actor(uid){return {m={DCDData=::DynamicCharacterDossier.Store.newData(uid,1,1,0,0,false)},Flags=flags(uid),Alive=true,getFlags=function(){return this.Flags;}};}
local a=actor(1),b=actor(2),roster=[a,b];
::World <- {Flags={},State={getCombatStartTime=function(){return 0;}},getPlayerRoster=function(){return {getAll=function(){return roster;}};},getTime=function(){if(dayHook!=null)dayHook();return {Days=day};}};
::Tactical <- {isActive=function(){return tactical;}};
D.Personalization <- {ready=function(){return ready && ::World.Flags!=null && ::World.State!=null;},advanceEpoch=function(){::DynamicCharacterDossier.CampaignEpoch++;return "native epoch return";}};
D.Characters <- {unwrap=function(value){return value;},alive=function(actor){return actor!=null && actor.Alive;},active=function(actor){return roster.find(actor)!=null;},
    callable=function(owner,key){return owner!=null && key in owner && typeof owner[key]=="function";},
    savedUID=function(flags){return flags.UID;},get=function(actor){if(getHook!=null)getHook(actor);return actor.m.DCDData;},day=function(){return ::World.getTime().Days;}};
D.DistinctionRuntime <- {Pending=false,locked=function(){return tactical;}};
dofile(root+"/mod/dynamic_character_dossier/core/archive_pages.nut");
local P=D.ArchivePages,fallen=P.newData("memorial"),former=P.newData("former"),archiveReads=0;
for(local i=1;i<=60;i++){fallen.PageState.Order.push(i);fallen.PageState.Index[i.tostring()] <- {Page=0,Summary={UID=i,Name="Brother "+i,Day=i}};}
D.Memorials <- {current=function(){archiveReads++;return fallen;}};D.FormerBrothers <- {current=function(){archiveReads++;return former;}};
P.get=function(a,id){throw "archive detail must not be decoded by thin page reads";};
dofile(root+"/mod/dynamic_character_dossier/integration/extensions.nut");
local R=D.ExtensionRuntime,ne=R.facade("ne",1),other=R.facade("other",1);
check(ne.ExtensionVersion==1 && ne.Owner=="ne" && ne.hasCapability("safe_actor_handles_v1") && !ne.hasCapability("grant_native_perks"),"versioned facade exposes only the bounded extension capabilities");
check(rejects(function(){R.facade("ne",2);}) && rejects(function(){R.facade("ne",1.0);}),"future or noninteger facade versions reject explicitly");
ne.registerMetric("ne:lessons",{Name="Lessons",Description="Completed learning facts",Maximum=10});
ne.registerFamily("ne:school",{Name="Learning"});
ne.registerMilestone("ne:scholar",{Name="Road Scholar",Description="Completed two learning facts",Flavor="The road teaches.",Icon="ui/milestones/ne/road_scholar.png",Metric="ne:lessons",Threshold=2,Family="ne:school",Rank=1});
check(ne.hasCapability("milestone_bonuses_v1") && ne.hasCapability("record_metric_stats_v1") && ne.hasCapability("milestone_symbol_icons_v1"),"owner facade advertises its optional bonus, record and artwork methods");
check(ne.registerMilestoneBonus("ne:scholar",{Passive={Bravery=1},Active={MeleeSkill=2}})=="ne:scholar"
    && ne.registerRecordStat("ne:lessons")=="ne:lessons", "an owner registers its own bonus and visible metric through the facade");
ne.registerPresentation("ne:training","training");
other.registerMetric("other:work",{Name="Work",Description="Completed work",Maximum=10});
local saturationMetrics=[];
foreach(owner in ["ne","other","bulk_a","bulk_b","bulk_c","bulk_d","bulk_e","bulk_f"])for(local i=0;i<16;i++) {
    local existing=i==0 && (owner=="ne" || owner=="other"),metric=existing ? owner=="ne" ? "ne:lessons" : "other:work" : owner+":bulk_metric"+i;
    if(!existing)R.facade(owner,1).registerMetric(metric,{Name="Bounded metric",Description="Allowed saturation",Maximum=2});
    if(!(existing && owner=="ne"))R.facade(owner,1).registerMilestone(owner+":bulk_trophy"+i,{Name="Bounded trophy",Description="Allowed saturation",Flavor="",Icon="",Metric=metric,Threshold=1,Family=null,Rank=0});
    saturationMetrics.push({Owner=owner,ID=metric});
}
local receipts=[],facts=[],isolated=[],readyFactCounts=[],nestedAttempts=0,throwCount=0;
foreach(event in ["campaignReady","campaignReset","battleSettled","departure","milestoneEarned"])
    ne.subscribe(event,function(packet){receipts.push(S.copy(packet));});
ne.subscribe("factAccepted",function(packet){facts.push(S.copy(packet));packet.Kind="caller mutated";});
ne.subscribe("factAccepted",function(packet){throwCount++;throw "expected isolated notification failure";});
ne.subscribe("factAccepted",function(packet){isolated.push(S.copy(packet));});
other.subscribe("factAccepted",function(packet){nestedAttempts++;check(!R.tick(),"callback cannot recursively collect and dispatch another settled tick");});
other.subscribe("campaignReady",function(packet){readyFactCounts.push(facts.len());});
function countEvent(event){local n=0;foreach(packet in receipts)if(packet.Event==event)n++;return n;}
check(rejects(function(){ne.subscribe("factAccepted",function(packet){});}),"all event subscriptions share one eight-callback owner budget");
check(rejects(function(){other.subscribe("unknown",function(packet){});}) && rejects(function(){other.subscribe("factAccepted",{});}),"unknown events and noncallable listeners reject");
local initial=ne.capture(a),otherHandle=other.capture(a),before=S.copy(a.m.DCDData);
check(initial!=null && initial.UID==1 && initial.Epoch==1 && ne.resolve(initial)==a,"capture pins a current exact actor data/flag/world owner");
check(ne.hasCapability("ready_campaign_v1") && !ne.isReady(),"exact public readiness is false before the current observer baseline");
check(ne.capture(a).Token==initial.Token && other.capture(a).Token==otherHandle.Token,"normal repeated scoring reads deduplicate each owner's exact current actor token");
check(other.resolve(initial)==null && ne.resolve(otherHandle)==null,"another provider cannot use a captured actor token");
check(!ne.increment(initial,"ne:lessons",1) && same(a.m.DCDData,before),"pre-readiness public metric mutation is denied without saved side effects");
check(R.tick() && E.Frozen && countEvent("campaignReady")==1 && facts.len()==0,"first settled world tick freezes startup definitions and publishes one readiness event without historical replay");
check(ne.isReady(),"public readiness becomes true for the established exact current world owner");
local oldCount=receipts.len();R.tick();
check(receipts.len()==oldCount && countEvent("campaignReady")==1,"unchanged settled ticks stay quiet");
check(rejects(function(){ne.registerMetric("ne:late",{Name="Late",Description="",Maximum=5});}),"the public owner facade cannot register after campaign settlement");
check(rejects(function(){other.subscribe("campaignReady",function(packet){});}),"runtime callback registration is startup-only after the same settlement fence");
ne.Owner="other";
check(rejects(function(){ne.registerMetric("other:forged",{Name="Forged",Description="",Maximum=5});}),"changing public Owner does not change the captured private namespace");
local result=ne.increment(initial,"ne:lessons",1);check(result.Changed && result.Value==1 && facts.len()==0,"a committed facade metric write waits for settled notification dispatch");
R.tick();check(facts.len()==1 && facts[0].Version==1 && facts[0].Kind=="metric" && facts[0].Source=="ne" && facts[0].Value==1 && throwCount==1 && warnings.len()==1,"versioned metric notifications observe committed state; callback exceptions are isolated");
check(isolated[0].Kind=="metric" && nestedAttempts==1,"every callback gets a detached packet and dispatch is nonrecursive");
result=ne.increment(initial,"ne:lessons",1);result.Awards.clear();R.tick();
check("ne:scholar" in a.m.DCDData.Milestones && a.m.DCDData.Milestones["ne:scholar"]==7 && countEvent("milestoneEarned")==1,"threshold write earns a canonical provider milestone and one settled award notification");
check(D.Distinctions.totals(D.Distinctions.snapshot(a.m.DCDData),"general",{}).Bravery==1
    && E.recordStats(a.m.DCDData)[0].Value==2,"settled awards expose live passives and the exact registered Record counter");
local fixedFacts=facts.len(),fixedAwards=countEvent("milestoneEarned");R.tick();
check(facts.len()==fixedFacts && countEvent("milestoneEarned")==fixedAwards,"neither direct writes nor baseline scans duplicate their accepted notifications");
local priorNative=a.m.DCDData,committedNative=S.copy(priorNative),nativeHandle=ne.capture(a);S.record(committedNative,"vanilla_event",{event="verified_lesson",outcome="A"},7);a.m.DCDData=committedNative;
check(R.adoptCommitted(a,priorNative,committedNative) && ne.resolve(nativeHandle)==null,"an internally verified native commit adopts only observer identity and keeps old handles invalid");
fixedFacts=facts.len();R.tick();
check(facts.len()==fixedFacts+1 && facts.top().Kind=="memory" && facts.top().Type=="vanilla_event","a genuine staged native commit emits one accepted fact from its preserved baseline");
R.tick();check(facts.len()==fixedFacts+1,"accepted native commit notification is not replayed on another world update");
local unannounced=S.copy(a.m.DCDData);S.record(unannounced,"unannounced_copy",{},7);a.m.DCDData=unannounced;fixedFacts=facts.len();R.tick();
check(facts.len()==fixedFacts && !R.adoptCommitted(b,priorNative,unannounced),"unannounced replacement or another actor's replacement is never adopted as an accepted native event");
initial=ne.capture(a);
local factsProjection=ne.getFacts(initial);factsProjection.Metrics["ne:lessons"]=0;
check(ne.getCounter(initial,"ne:lessons")==2 && ne.getProgress(initial,"ne:scholar").Earned,"thin facade projections cannot mutate saved ownership");
local savedHandle=S.copy(initial);initial.UID=2;
check(ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1),"editing the visible UID cannot redirect a token to another actor");initial=savedHandle;
foreach(handle in [null,1,{UID=1,Epoch=1,Token=initial.Token,Actor=b},{UID=1,Epoch=1,Token=initial.Token.tofloat()},{UID=1,Epoch=1,Token=2147483647}])
    check(ne.resolve(handle)==null,"malformed, augmented or fabricated handles reject without UID-only fallback");
local row={Title="Shield Drill",Text="Knock Back costs 3 less Fatigue.",Icon="ui/skills/active_04.png",Day=7,Enabled=true};
check(ne.setPresentation(initial,"ne:training",row),"current observed training row may be recorded through a guarded handle");
before=S.copy(a.m.DCDData);day=8;row.Enabled=false;
check(ne.setPresentation(initial,"ne:training",row) && a.m.DCDData.Extensions.Providers.ne.Presentations["ne:training"].Day==7,"a pack status change preserves the actual historical training date");
before=S.copy(a.m.DCDData);row.Text="Changed benefit";
check(rejects(function(){ne.setPresentation(initial,"ne:training",row);}) && same(a.m.DCDData,before),"changed content cannot smuggle an older training date");
row.Text="Knock Back costs 3 less Fatigue.";row.Enabled=true;ne.setPresentation(initial,"ne:training",row);
check(a.m.DCDData.Extensions.Providers.ne.Presentations["ne:training"].Enabled && a.m.DCDData.Extensions.Providers.ne.Presentations["ne:training"].Day==7,"reenabling the same earned row changes status without inventing a new date");
row.Day=8;row.Text="Changed benefit";check(ne.setPresentation(initial,"ne:training",row),"new row content may use the present observed campaign date");
before=S.copy(a.m.DCDData);row.Day=9;
check(rejects(function(){ne.setPresentation(initial,"ne:training",row);}) && same(a.m.DCDData,before),"future presentation dates reject before mutation");
row.Day=8;
before=S.copy(a.m.DCDData);local unknownDate=S.copy(row);unknownDate.Day=null;
check(rejects(function(){ne.setPresentation(initial,"ne:training",unknownDate);}) && same(a.m.DCDData,before),"new or changed content cannot erase a known current campaign day into an unknown date");
tactical=true;
check(ne.resolve(initial)==a && !ne.isReady() && !ne.increment(initial,"ne:lessons",1) && !ne.setPresentation(initial,"ne:training",row) && !R.tick(),"combat keeps thin references readable but blocks readiness, writes and dispatch");
tactical=false;D.Loading=true;
check(ne.capture(a)==null && ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1) && ne.getArchive("memorial")==null,"loading blocks live capture, resolution, mutation and archive reads");D.Loading=false;
ready=false;check(ne.capture(a)==null && !R.tick(),"an unsettled personalisation owner is never admitted");ready=true;
local originalFlags=a.Flags;a.Flags=flags(1);before=S.copy(a.m.DCDData);
check(ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1) && same(a.m.DCDData,before),"actor flag replacement invalidates the exact token despite a reused UID");a.Flags=originalFlags;
local originalData=a.m.DCDData;a.m.DCDData=S.copy(originalData);
check(ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1),"actor data replacement invalidates an otherwise same-epoch same-UID token");a.m.DCDData=originalData;
local oldWorldFlags=::World.Flags;::World.Flags={};
check(ne.resolve(initial)==null && !ne.isReady() && !ne.increment(initial,"ne:lessons",1),"world flag ownership is part of exact public readiness and the token guard");::World.Flags=oldWorldFlags;
a.Alive=false;check(ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1),"dead actors cannot keep editable current handles");a.Alive=true;
roster=[b];check(ne.resolve(initial)==null && !ne.increment(initial,"ne:lessons",1),"removed exact actor cannot keep a UID-only write path");
R.tick();check(countEvent("departure")==1 && receipts.top().UID==1 && receipts.top().Reason=="left_roster","missing previous roster identity emits a truthful bounded departure packet");
roster=[a,b];R.tick();initial=ne.capture(a);
local worldHook=hooks["scripts/states/world_state"],nativeCalls=0;
local update=worldHook.onUpdate(function(){nativeCalls++;return "native update return";});
check(update()=="native update return" && nativeCalls==1,"settled wrapper preserves the native update result and invokes it once");
local nativeErrorUpdate=worldHook.onUpdate(function(){throw "expected native update failure";});oldCount=receipts.len();
check(rejects(nativeErrorUpdate) && receipts.len()==oldCount,"native update error is preserved rather than producing a false settled receipt");
local battle=worldHook.onCombatFinished(function(){nativeCalls++;return "native battle return";});
tactical=true;check(battle()=="native battle return" && !R.tick() && countEvent("battleSettled")==0,"battle notification waits until the real settled boundary");
tactical=false;R.tick();check(countEvent("battleSettled")==1,"completed native battle publishes exactly one settled notification");R.tick();check(countEvent("battleSettled")==1,"unchanged world updates cannot repeat battle settlement");
local archive=ne.getArchive("memorial");
check(archive.Count==60 && archive.Rows.len()==25 && archive.Rows[0].UID==60 && archive.Rows.top().UID==36,"thin archive access uses the actual bounded reverse summary page");
archive.Rows[0].Name="Changed";check(ne.getArchive("memorial").Rows[0].Name=="Brother 60","archive summaries are detached from the stored directory");
check(ne.getArchive("memorial",1,25).Rows[0].UID==35 && ne.getArchive("memorial",2,25).Rows.len()==10 && ne.getArchive("memorial",3,25).Rows.len()==0,"archive paging remains bounded at the final and empty pages");
check(ne.getArchive("former").Count==0 && ne.getArchive("former").Rows.len()==0,"empty Former summaries need no detail decode");
foreach(args in [["unknown",0,25],["memorial",-1,25],["memorial",0,0],["memorial",0,51],["memorial",1.0,25],["memorial",2147483647,50]])
    check(rejects(function(){ne.getArchive(args[0],args[1],args[2]);}),"invalid kind, float/negative/overflowing page or oversize page rejects");
local teacherHandle=ne.capture(a),studentHandle=ne.capture(b);
before=S.copy(a.m.DCDData);local studentBefore=S.copy(b.m.DCDData);
local unregistered=R.facade("unregistered",1),unknownTeacher=unregistered.capture(a),unknownStudent=unregistered.capture(b);
check(rejects(function(){unregistered.recordTeaching(unknownTeacher,unknownStudent,{source="unregistered:lesson"});}) && same(a.m.DCDData,before) && same(b.m.DCDData,studentBefore),"an unregistered late provider cannot attest the primary teaching family through a readable handle");
check(rejects(function(){ne.recordTeaching(teacherHandle,studentHandle,{source="other:lesson"});}) && same(a.m.DCDData,before) && same(b.m.DCDData,studentBefore),"completed lesson source belongs to the owner namespace");
check(ne.recordTeaching(teacherHandle,studentHandle,{source="ne:lesson"}) && !ne.recordTeaching(teacherHandle,studentHandle,{source="ne:lesson"}),"completed lesson changes both accepted participants once and reports replay as unchanged");
local c=actor(3),d=actor(4);roster=[a,b,c,d];
ne.recordTeaching(teacherHandle,ne.capture(c),{source="ne:lesson"});ne.recordTeaching(teacherHandle,ne.capture(d),{source="ne:lesson"});
check("camp_mentor" in a.m.DCDData.Milestones && a.m.DCDData.Extensions.Students.len()==3 && D.DistinctionRuntime.Pending,"third completed distinct student triggers the canonical teaching upgrade and ordinary reconciliation");
before=S.copy(a.m.DCDData);studentBefore=S.copy(b.m.DCDData);dayHook=function(){dayHook=null;D.Personalization.advanceEpoch();};
check(!ne.recordTeaching(teacherHandle,studentHandle,{source="ne:lesson"}) && same(a.m.DCDData,before) && same(b.m.DCDData,studentBefore),"owner change during native day lookup cannot commit a stale two-participant lesson");
check(E.Frozen && ne.resolve(teacherHandle)==null,"epoch reset invalidates tokens without reopening definitions");
::World.Flags={};teacherHandle=ne.capture(a);R.tick();
check(ne.resolve(teacherHandle)==a,"a capture into newly ready world ownership remains current across its first settled baseline");
studentHandle=ne.capture(b);
before=S.copy(a.m.DCDData);dayHook=function(){dayHook=null;::World.Flags={};};
check(!ne.increment(teacherHandle,"ne:lessons",1) && same(a.m.DCDData,before),"native day callback replacing world ownership cannot increment a stale data object");
R.tick();teacherHandle=ne.capture(a);before=S.copy(a.m.DCDData);getHook=function(actor){getHook=null;D.Personalization.advanceEpoch();};
check(ne.capture(a)==null && same(a.m.DCDData,before),"actor capture refuses context changed by the native dossier getter");
R.tick();teacherHandle=ne.capture(a);
local originalActive=D.Characters.active,mutateActive=true;
D.Characters.active=function(actor){if(mutateActive){mutateActive=false;D.Personalization.advanceEpoch();};return originalActive.call(this,actor);};
check(ne.resolve(teacherHandle)==null,"native membership callback changing epoch is checked again before returning actor authority");D.Characters.active=originalActive;
R.tick();local oldest=ne.capture(a),lastToken=oldest.Token,crowded=[a,b],captured=[];
for(local i=0;i<256;i++)crowded.push(actor(1000+i));roster=crowded;
for(local i=0;i<256;i++) {local handle=ne.capture(crowded[i+2]);captured.push(handle);teacherHandle=handle;}
check(ne.resolve(oldest)==null && ne.resolve(teacherHandle)==crowded.top() && teacherHandle.Token>lastToken,"the private actor cache evicts old tokens at a hard256 distinct-owner entry bound");
check(ne.capture(crowded.top()).Token==teacherHandle.Token && ne.resolve(captured[100])==crowded[102],"repeated normal captures preserve pending handles for other still-current actors");
local retained=captured[100],newActor=actor(2000),remaining=[];
for(local i=100;i<256;i++)remaining.push(crowded[i+2]);remaining.push(newActor);roster=remaining;
local newlyCaptured=ne.capture(newActor);
check(newlyCaptured!=null && ne.resolve(retained)==crowded[102] && ne.resolve(captured[0])==null,"invalid removed-actor tokens are purged before evicting still-current pending actors");
lastToken=teacherHandle.Token;check(D.Personalization.advanceEpoch()=="native epoch return","epoch wrapper preserves native return value");
local replacement=actor(1);roster=[replacement,b];::World.Flags={};R.tick();local reused=ne.capture(replacement);
check(ne.resolve(teacherHandle)==null && reused.UID==1 && reused.Token>lastToken && ne.resolve(reused)==replacement,"a new campaign may reuse UID while monotonic token and exact owners reject the old actor");
check(E.Frozen && rejects(function(){ne.registerFamily("ne:late_family",{Name="Late"});}),"new campaigns and restored saves never reopen startup registration");
local beforePackets=facts.len(),admitted=0,deferred=0;for(local i=0;i<300;i++)if(R.enqueue("factAccepted",{UID=1,Kind="bounded",Value=i}))admitted++;else deferred++;R.dispatch();
check(admitted==256 && deferred==44 && facts.len()==beforePackets+256 && facts[beforePackets].Value==0 && facts.top().Value==255,"notification backlog preserves its first256 admitted observations and reports backpressure for44 pending attempts");
for(local i=256;i<300;i++)check(R.enqueue("factAccepted",{UID=1,Kind="bounded",Value=i}),"a refused internal observation may be retried after the bounded batch drains");R.dispatch();
check(facts.len()==beforePackets+300 && facts.top().Value==299,"backpressure retry delivers each internal observation without oldest-packet loss");
check(warnings.len()>throwCount && countEvent("campaignReset")>=1 && countEvent("campaignReady")>=2,"overflow and isolated callbacks are diagnostic, while real owner transitions publish lifecycle events");
// Independent admission audit found a flag replacement in the last roster
// getter of the final write guard. Keep that exact trigger as a regression.
local auditHandle=ne.capture(replacement),auditFlags=replacement.Flags,auditCalls=0,auditActive=D.Characters.active;
before=S.copy(replacement.m.DCDData);
D.Characters.active=function(actor){auditCalls++;if(auditCalls==4)replacement.Flags=flags(1);return auditActive.call(this,actor);};
check(!ne.increment(auditHandle,"ne:lessons",1) && same(before,replacement.m.DCDData) && auditCalls==4,"the final native membership read cannot replace actor flags and admit a stale metric write");
D.Characters.active=auditActive;replacement.Flags=auditFlags;
auditHandle=ne.capture(replacement);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==4)replacement.Flags=flags(1);return auditActive.call(this,actor);};
check(!ne.setPresentation(auditHandle,"ne:training",{Title="Shield Drill",Text="A completed lesson.",Icon="",Day=day,Enabled=true}) && same(before,replacement.m.DCDData),"the same final admission guard rejects a stale typed-row write without mutation");
D.Characters.active=auditActive;replacement.Flags=auditFlags;
auditHandle=ne.capture(replacement);local auditStudent=ne.capture(b),auditStudentBefore=S.copy(b.m.DCDData);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==8)replacement.Flags=flags(1);return auditActive.call(this,actor);};
check(!ne.recordTeaching(auditHandle,auditStudent,{source="ne:lesson"}) && same(before,replacement.m.DCDData) && same(auditStudentBefore,b.m.DCDData),"final learner membership cannot invalidate the previously checked teacher before an atomic lesson commit");
D.Characters.active=auditActive;replacement.Flags=auditFlags;auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==2)replacement.Flags=flags(1);return auditActive.call(this,actor);};
check(ne.capture(replacement)==null,"capture also rejects flags replaced by its final native roster read");
D.Characters.active=auditActive;replacement.Flags=auditFlags;
auditHandle=ne.capture(replacement);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==4)replacement.Alive=false;return auditActive.call(this,actor);};
check(!ne.increment(auditHandle,"ne:lessons",1) && same(before,replacement.m.DCDData) && auditCalls==4,"the final native roster read cannot make an actor dead and admit a stale metric write");
D.Characters.active=auditActive;replacement.Alive=true;auditHandle=ne.capture(replacement);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==4)replacement.Alive=false;return auditActive.call(this,actor);};
check(!ne.setPresentation(auditHandle,"ne:training",{Title="Shield Drill",Text="A completed lesson.",Icon="",Day=day,Enabled=true}) && same(before,replacement.m.DCDData),"row publication also rechecks liveness after its final native admission");
D.Characters.active=auditActive;replacement.Alive=true;auditHandle=ne.capture(replacement);auditStudent=ne.capture(b);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==8)replacement.Alive=false;return auditActive.call(this,actor);};
check(!ne.recordTeaching(auditHandle,auditStudent,{source="ne:lesson"}) && same(before,replacement.m.DCDData) && same(auditStudentBefore,b.m.DCDData),"the final learner roster read cannot kill the earlier teacher and commit an atomic lesson");
D.Characters.active=auditActive;replacement.Alive=true;auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==2)replacement.Alive=false;return auditActive.call(this,actor);};
check(ne.capture(replacement)==null,"capture rechecks liveness after its final native roster read");
D.Characters.active=auditActive;replacement.Alive=true;
// A current native transaction can finish after reset before campaignReady.
// Retain thin accepted deltas, while public writers wait for that baseline.
D.Personalization.advanceEpoch();roster=[replacement,b];
local witnessBefore=replacement.m.DCDData,witnessAfter=S.copy(witnessBefore),witnessStudentBefore=b.m.DCDData,witnessStudentAfter=S.copy(witnessStudentBefore);
local earlyHandle=ne.capture(replacement),earlyStudent=ne.capture(b),earlyBefore=S.copy(witnessBefore);
check(earlyHandle!=null && ne.resolve(earlyHandle)==replacement && !ne.increment(earlyHandle,"ne:lessons",1)
    && !ne.setPresentation(earlyHandle,"ne:training",{Title="Pending",Text="",Icon="",Day=day,Enabled=true})
    && !ne.recordTeaching(earlyHandle,earlyStudent,{source="ne:lesson"}) && same(witnessBefore,earlyBefore),
    "current handles can be read before campaignReady but every public write waits without mutation");
E.recordTeaching(witnessAfter,witnessStudentAfter,day,"native:verified_lesson");
replacement.m.DCDData=witnessAfter;b.m.DCDData=witnessStudentAfter;
check(R.adoptCommitted(replacement,witnessBefore,witnessAfter) && R.adoptCommitted(b,witnessStudentBefore,witnessStudentAfter),
    "current native teaching before the first settled baseline records two bounded commit witnesses");
local witnessSecond=S.copy(witnessAfter);S.record(witnessSecond,"current_native_followup",{},day);replacement.m.DCDData=witnessSecond;
check(R.adoptCommitted(replacement,witnessAfter,witnessSecond) && ne.resolve(earlyHandle)==null,
    "multiple current native commits preserve the first thin before snapshot and invalidate old handles");
local acceptedBefore=facts.len(),awardBefore=countEvent("milestoneEarned"),readyBefore=countEvent("campaignReady");
local receiptsBefore=receipts.len();R.tick();
check(countEvent("campaignReady")==readyBefore+1 && facts.len()>acceptedBefore && countEvent("milestoneEarned")>awardBefore
    && readyFactCounts.top()==acceptedBefore && receipts[receiptsBefore].Event=="campaignReset" && receipts[receiptsBefore+1].Event=="campaignReady",
    "first settlement publishes readiness before accepted pre-baseline native lesson facts and awards");
acceptedBefore=facts.len();awardBefore=countEvent("milestoneEarned");R.tick();
check(facts.len()==acceptedBefore && countEvent("milestoneEarned")==awardBefore,
    "pre-baseline native accepted deltas publish once without historical replay on the next update");
// A load/reset discards witnesses even if the process later restores the same data identity.
D.Personalization.advanceEpoch();witnessBefore=replacement.m.DCDData;witnessAfter=S.copy(witnessBefore);S.record(witnessAfter,"lost_before_load",{},day);replacement.m.DCDData=witnessAfter;
check(R.adoptCommitted(replacement,witnessBefore,witnessAfter),"a new epoch can stage a current internal witness before readiness");
D.Personalization.advanceEpoch();acceptedBefore=facts.len();R.tick();
check(facts.len()==acceptedBefore,"reset/load clears internal witnesses and baselines existing loaded history quietly");
// The exact world owner, actor flags, liveness and accepted data must still match at publication.
foreach(change in ["world","flags","data","removed"]) {
    D.Personalization.advanceEpoch();roster=[replacement,b];replacement.Alive=true;
    witnessBefore=replacement.m.DCDData;witnessAfter=S.copy(witnessBefore);S.record(witnessAfter,"discarded_"+change,{},day);replacement.m.DCDData=witnessAfter;
    check(R.adoptCommitted(replacement,witnessBefore,witnessAfter),"current native witness admitted before "+change+" replacement");
    local savedActorFlags=replacement.Flags;
    if(change=="world")::World.Flags={};
    else if(change=="flags")replacement.Flags=flags(replacement.m.DCDData.UID);
    else if(change=="data")replacement.m.DCDData=S.copy(witnessAfter);
    else if(change=="removed")roster=[b];
    acceptedBefore=facts.len();R.tick();
    check(facts.len()==acceptedBefore,"pre-baseline witness cannot replay after changed "+change+" ownership");
    replacement.Flags=savedActorFlags;replacement.Alive=true;roster=[replacement,b];
}
D.Personalization.advanceEpoch();witnessBefore=replacement.m.DCDData;witnessAfter=S.copy(witnessBefore);S.record(witnessAfter,"current_chain",{},day);replacement.m.DCDData=witnessAfter;
check(R.adoptCommitted(replacement,witnessBefore,witnessAfter),"current first commit creates a witness for chain validation");
local unknownReplacement=S.copy(witnessAfter);S.record(unknownReplacement,"unannounced_chain",{},day);replacement.m.DCDData=unknownReplacement;
check(!R.adoptCommitted(replacement,witnessBefore,unknownReplacement) && !R.adoptCommitted(b,witnessAfter,unknownReplacement),
    "stale before identity and foreign actor cannot turn an unannounced replacement into an accepted commit chain");
acceptedBefore=facts.len();R.tick();check(facts.len()==acceptedBefore,"unknown replacement discards the pending chain without replay");
// Witness construction copies bounded facts, never the before life/history.
D.Personalization.advanceEpoch();witnessBefore=replacement.m.DCDData;witnessAfter=S.copy(witnessBefore);S.record(witnessAfter,"thin_native_witness",{},day);replacement.m.DCDData=witnessAfter;
local originalCopy=S.copy;
S.copy=function(value){if(value==witnessBefore || value==witnessBefore.History)throw "native witness must not copy a complete life";return originalCopy.call(this,value);};
check(R.adoptCommitted(replacement,witnessBefore,witnessAfter),"native witnesses copy only bounded Counts/Milestones/Metrics without whole history work");
S.copy=originalCopy;R.tick();
// Enforce the real private witness bound even before roster admission runs.
D.Personalization.advanceEpoch();roster=[];local boundedActors=[];
for(local i=0;i<257;i++) {local member=actor(3000+i);boundedActors.push(member);roster.push(member);}
for(local i=0;i<256;i++) {local member=boundedActors[i],beforeData=member.m.DCDData,afterData=S.copy(beforeData);S.record(afterData,"bounded_native",{},day);member.m.DCDData=afterData;
    check(R.adoptCommitted(member,beforeData,afterData),"current native witness stays within the actual256 actor bound");}
local overActor=boundedActors.top(),overBefore=overActor.m.DCDData,overAfter=S.copy(overBefore);S.record(overAfter,"bounded_native",{},day);overActor.m.DCDData=overAfter;
check(!R.adoptCommitted(overActor,overBefore,overAfter),"the257th unbaselined native actor cannot exceed bounded witness storage");
D.Personalization.advanceEpoch();roster=[replacement,b];acceptedBefore=facts.len();R.tick();
check(facts.len()==acceptedBefore,"clearing a saturated witness set on load cannot replay its abandoned actors");
// One allowed saved extension can produce257 accepted observations, exceeding
// one queue. First readiness must survive and current facts resume next tick.
D.Personalization.advanceEpoch();local bulkActor=actor(5000);roster=[bulkActor];witnessBefore=bulkActor.m.DCDData;witnessAfter=S.copy(witnessBefore);
foreach(metric in saturationMetrics)E.increment(metric.Owner,witnessAfter,metric.ID,2,day);bulkActor.m.DCDData=witnessAfter;
check(witnessAfter.Extensions.Providers.len()==8 && witnessAfter.Milestones.len()==128 && witnessAfter.Counts.len()==1
    && R.adoptCommitted(bulkActor,witnessBefore,witnessAfter),"the actual allowed8x16 metrics/trophies create a valid257-observation current commit");
acceptedBefore=facts.len();awardBefore=countEvent("milestoneEarned");readyBefore=countEvent("campaignReady");receiptsBefore=receipts.len();R.tick();
check(ne.isReady() && countEvent("campaignReady")==readyBefore+1 && readyFactCounts.top()==acceptedBefore
    && facts.len()-acceptedBefore+countEvent("milestoneEarned")-awardBefore<=254,
    "first saturated publication preserves readiness and bounds fact/award callback work to the available batch");
R.tick();check(facts.len()==acceptedBefore+129 && countEvent("milestoneEarned")==awardBefore+128,
    "a later settled tick resumes all257 accepted current observations without omissions or deadlock");
R.tick();check(facts.len()==acceptedBefore+129 && countEvent("milestoneEarned")==awardBefore+128,"completed saturated publication remains quiet without duplicate deltas");
// An exact owner reset/load discards only deferred process observations.
D.Personalization.advanceEpoch();bulkActor=actor(5001);roster=[bulkActor];witnessBefore=bulkActor.m.DCDData;witnessAfter=S.copy(witnessBefore);
foreach(metric in saturationMetrics)E.increment(metric.Owner,witnessAfter,metric.ID,2,day);bulkActor.m.DCDData=witnessAfter;R.adoptCommitted(bulkActor,witnessBefore,witnessAfter);R.tick();
acceptedBefore=facts.len();awardBefore=countEvent("milestoneEarned");D.Personalization.advanceEpoch();R.tick();
check(facts.len()==acceptedBefore && countEvent("milestoneEarned")==awardBefore,"load/reset establishes the saved saturated state without replaying deferred prior-owner observations");
D.Personalization.advanceEpoch();bulkActor=actor(5002);roster=[bulkActor];witnessBefore=bulkActor.m.DCDData;witnessAfter=S.copy(witnessBefore);
foreach(metric in saturationMetrics)E.increment(metric.Owner,witnessAfter,metric.ID,2,day);bulkActor.m.DCDData=witnessAfter;R.adoptCommitted(bulkActor,witnessBefore,witnessAfter);R.tick();
acceptedBefore=facts.len();awardBefore=countEvent("milestoneEarned");bulkActor.m.DCDData=S.copy(witnessAfter);R.tick();
check(facts.len()==acceptedBefore && countEvent("milestoneEarned")==awardBefore,"unannounced data replacement quietly discards deferred stale observations without replay");
local gateActor=actor(6000),gateStudent=actor(6001);roster=[gateActor,gateStudent];R.tick();
foreach(change in ["combat","loading","personalization","deployment"]) {
    local gateHandle=ne.capture(gateActor),gateBefore=S.copy(gateActor.m.DCDData),nativeCombatStart=::World.State.getCombatStartTime,deployment=0;
    ::World.State.getCombatStartTime=function(){return deployment;};auditCalls=0;
    D.Characters.active=function(actor){auditCalls++;if(auditCalls==4){if(change=="combat")tactical=true;else if(change=="loading")D.Loading=true;else if(change=="personalization")ready=false;else deployment=1;};return auditActive.call(this,actor);};
    check(!ne.increment(gateHandle,"ne:lessons",1) && same(gateBefore,gateActor.m.DCDData),
        "the final native membership read cannot change "+change+" state and bypass the last settled admission");
    D.Characters.active=auditActive;tactical=false;D.Loading=false;ready=true;::World.State.getCombatStartTime=nativeCombatStart;
}
local gateHandle=ne.capture(gateActor),gateLearner=ne.capture(gateStudent),gateBefore=S.copy(gateActor.m.DCDData),gateStudentBefore=S.copy(gateStudent.m.DCDData);auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==8)tactical=true;return auditActive.call(this,actor);};
check(!ne.recordTeaching(gateHandle,gateLearner,{source="ne:lesson"}) && same(gateBefore,gateActor.m.DCDData) && same(gateStudentBefore,gateStudent.m.DCDData),
    "the final learner native getter cannot start combat and bypass the atomic teaching settled guard");
D.Characters.active=auditActive;tactical=false;auditCalls=0;
D.Characters.active=function(actor){auditCalls++;if(auditCalls==4)tactical=true;return auditActive.call(this,actor);};
check(!ne.setPresentation(gateHandle,"ne:training",{Title="Current",Text="Current",Icon="",Day=day,Enabled=true}) && same(gateBefore,gateActor.m.DCDData),
    "typed row publication also rechecks settlement after the final native getter");
D.Characters.active=auditActive;tactical=false;
local studentFlagReads=0,studentFlagsGetter=gateStudent.getFlags;
gateStudent.getFlags=function(){studentFlagReads++;if(studentFlagReads==5)tactical=true;return this.Flags;};
gateBefore=S.copy(gateActor.m.DCDData);gateStudentBefore=S.copy(gateStudent.m.DCDData);
check(!ne.recordTeaching(gateHandle,gateLearner,{source="ne:lesson"}) && same(gateBefore,gateActor.m.DCDData) && same(gateStudentBefore,gateStudent.m.DCDData),
    "the final learner flags getter cannot start combat after handle admission and commit teaching outside readiness");
gateStudent.getFlags=studentFlagsGetter;tactical=false;
dofile(root+"/mod/dynamic_character_dossier/api.nut");
gateBefore=S.copy(gateActor.m.DCDData);
check(rejects(function(){::Dossier.addMilestone(gateActor,"ne:scholar",{metric="ne:lessons",value=2});}) && same(gateBefore,gateActor.m.DCDData),
    "the actual outer API cannot invent an unqualified foreign award or touch its saved owner");
D.DistinctionRuntime.Pending=false;
check(ne.increment(gateHandle,"ne:lessons",2).Awards.len()==1 && E.getProgress("ne",gateActor.m.DCDData,"ne:scholar").Earned,
    "the same foreign award is admitted through its registered owner's real qualified counter transaction");
gateBefore=S.copy(gateActor.m.DCDData);
check(rejects(function(){::Dossier.addMilestone(gateActor,"ne:scholar",{metric="ne:lessons",value=2});}) && same(gateBefore,gateActor.m.DCDData),
    "the actual outer API also denies reattesting an already qualified foreign award without changing bytes");
check(::Dossier.addMilestone(gateActor,"orcslayer",{event="explicit native attestation"}) && gateActor.m.DCDData.MilestoneDetails.orcslayer.source=="explicit",
    "native explicit attestation remains available through the same real public boundary");
// Native statistics construction runs before World.Flags is installed. The
// epoch wrapper must not interrupt the original native create body.
local constructionFlags=::World.Flags,nativeCreateCalls=0;
delete ::World.Flags;
check(!rejects(function(){D.Personalization.advanceEpoch();nativeCreateCalls++;}) && nativeCreateCalls==1,
    "missing World.Flags during native statistics creation does not abort initialization");
check(!R.deliveryCurrent({Epoch=D.CampaignEpoch,Flags=null,Authority=null}),
    "a reset without a world owner cannot publish an admitted notification");
::World.Flags <- constructionFlags;
tactical=false;
check(R.tick() && ne.isReady(),"the first settled owner establishes readiness after native construction");
print("PASS extension runtime "+checks+" checks\n");
