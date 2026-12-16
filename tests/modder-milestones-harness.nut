local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/extensions","core/distinctions","core/apocryphal","core/camp_mentor",
    "core/builtin_queries","core/narrative","core/honours","core/personal_records","integration/archive_codec","integration/compact_codec","milestone_config"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones,E=D.Extensions,R=D.Distinctions,C=D.CompactCodec;
local b=S.newData(1,1,1,25,0,false);
check(M.Catalogue.len()==37 && M.definition("veteran").threshold==25,"shipping config keeps all 37 built-in medals and default threshold");
local baseName=M.definition("old_guard").name;
check(rejects(function(){M.configureBuiltins({old_guard={Name="New name"},veteran={Threshold=400}});})
    && M.definition("old_guard").name==baseName && M.definition("veteran").threshold==25,"invalid progression is rejected before any override commits");
check(rejects(function(){M.configureBuiltins({blooded={Rank=2}});})
    && rejects(function(){M.configureBuiltins({seasoned={Rank=1}});})
    && rejects(function(){M.configureBuiltins({orcslayer={Metric="kills"}});}),"collision and explicit native-eligibility edit are refused");
check(rejects(function(){M.configureBuiltins({veteran={Passive=[{Stat="Bravery",Value=3,Condition="always",Phase="general"}]}});}),"changed effect requires matching tooltip text");
M.configureBuiltins({veteran={Threshold=30,Description="Survived 30 battles",PassiveText="+3 Resolve.",
    Passive=[{Stat="Bravery",Value=3,Condition="always",Phase="general"}]}});
M.evaluate(b,0,2);check(!M.has(b,"veteran") && D.BuiltinQueries.eligibility(b,"veteran").Required==30,"override uses the existing counter and updates public eligibility");
b.Counters.battles=30;M.evaluate(b,0,2);
check(M.has(b,"veteran") && R.totals(R.snapshot(b),"general",{}).Bravery>=3 && M.definition("veteran").description=="Survived 30 battles","updated wording and effect use the native credit and snapshot paths");

local simple={Name="Steady Hand",Description="Served in two battles",Flavor="He held his ground.",
    Icon="ui/icons/special.png",Metric="battles",Threshold=2,Bonus={Passive={Bravery=1},Active={MeleeSkill=2}}};
local invalid=S.copy(simple);invalid.Metric="word_count";
check(rejects(function(){M.addBuiltins({steady_hand=simple,broken_row=invalid});}) && M.definition("steady_hand")==null,"a malformed built-in row does not partially publish the batch");
M.addBuiltins({steady_hand=simple});simple.Name="Changed by caller";
local authored=S.newData(4,1,1,0,0,false);
authored.Counters.battles=1;M.evaluate(authored,0,2);
check(!M.has(authored,"steady_hand") && D.BuiltinQueries.progress(authored,0,"steady_hand").Remaining==1,"one declarative built-in row uses the real tracked counter and thin progress query");
authored.Counters.battles=2;M.evaluate(authored,0,3);M.evaluate(authored,0,4);
local shown=null;foreach(row in M.list(authored))if(row.ID=="steady_hand")shown=row;
check(shown!=null && shown.Name=="Steady Hand" && shown.Icon=="ui/icons/special.png" && shown.Day==3 && S.count(authored,"milestone")==1,"configured wording, icon, exact date and one award come from the single row");
R.ensure(authored).ActiveID="steady_hand";
local configured=R.totals(R.snapshot(S.restore(C.unpack(C.pack(authored)),authored.UID)),"general",{});
check(configured.Bravery==2 && configured.MeleeSkill==2 && R.firstMythic(authored)==null,"declarative built-in effect persists in the native slot without perk authority");
local extraRank={Name="Long Service",Description="Served in 150 battles",Flavor="",Icon="",Metric="battles",Threshold=150,Family="battle_service",Rank=3};
check(rejects(function(){M.addBuiltins({long_service=extraRank});}) && M.definition("long_service")==null,"new family rank cannot collide with a shipped rank");
extraRank.Rank=4;M.addBuiltins({long_service=extraRank});
check(M.progression(M.definition("long_service")).rank==4 && !R.selectable(R.definition("long_service")),"higher descriptive rank joins the existing family without an active bonus");
M.configureBuiltins({steady_hand={Flavor="He stood in the line."}});
check("battle_service" in M.ConfiguredRanks && M.definition("steady_hand").flavor=="He stood in the line.","one configuration can add a family rank and override another medal");

local owner="provider",metric=owner+":marks",badge=owner+":first",later=owner+":higher",family=owner+":family";
function medal(rank,threshold){return {Name="Example medal",Description="Credited example progress",Flavor="",Icon="ui/icons/special.png",Metric=metric,Threshold=threshold,Family=family,Rank=rank};}
E.registerMetric(owner,metric,{Name="Marks",Description="Native comparator supplied observations",Maximum=3});
E.registerFamily(owner,family,{Name="Examples"});
E.registerMilestone(owner,badge,medal(1,1));E.registerMilestone(owner,later,medal(2,2));
local old=S.newData(2,1,1,0,0,false);
E.freeze();E.increment(owner,old,metric,1,2);
E.Frozen=false; // Simulates restarting with an updated provider installed.
local supplied={Passive={Bravery=1},Active={MeleeSkill=2}};
foreach(invalid in [{Passive={},Active={}},{Passive={Bravery=0},Active={}},{Passive={Hitpoints=1},Active={}},
    {Passive={Bravery=4},Active={}},{Passive={},Active={Bravery=6}},{Passive={Initiative=1.0},Active={}},
    {Passive={RangedSkill=-1},Active={}},{Passive={Bravery=1},Active={},Coins=1}])
    check(rejects(function(){E.registerMilestoneBonus(owner,badge,invalid);}),"unsupported or unbounded bonus is refused");
check(rejects(function(){E.registerMilestoneBonus("other",badge,supplied);}) && rejects(function(){E.registerRecordStat(owner,badge);}),"registration cannot borrow another owner's medal or display a nonmetric");
E.registerMilestoneBonus(owner,badge,supplied);E.registerRecordStat(owner,metric);
local N=D.Narrative,storyID=owner+":story",legacyID=owner+":legacy",options={Tier="Notable",Inset=0};
check(rejects(function(){E.registerMilestoneSymbol("other",badge,options);}) && rejects(function(){E.registerMilestoneSymbol(owner,metric,options);}),"framing is limited to owned registered medals");
check(rejects(function(){E.registerMilestoneSymbol(owner,badge,{Tier="Legendary",Inset=0});})
    && rejects(function(){E.registerMilestoneSymbol(owner,badge,{Tier="Notable",Inset=26});}),"framing cannot change the registered tier or exceed the crop limit");
E.registerMilestoneSymbol(owner,badge,options);options.Inset=25;
check(rejects(function(){E.registerMilestoneSymbol(owner,badge,options);}),"a provider opts in at most once");
local story={Name="Legend example",Description="A proved deed",Flavor="",Icon="ui/traits/test.png",Tier="Legendary",Hidden=true,Title="",Benefit=""};
N.register(owner,storyID,story);N.register(owner,legacyID,story);
E.registerMilestoneSymbol(owner,storyID,{Tier="Legendary",Inset=10});
supplied.Passive.Bravery=3;
check(rejects(function(){E.registerMilestoneBonus(owner,badge,supplied);}) && rejects(function(){E.registerRecordStat(owner,metric);}),"bonus and stat reference register exactly once");
check(R.snapshot(old).MedalIDs.len()==0 && E.recordStats(old)[0].Value==1,"old trophy gains no effect while its observed counter may be displayed");
E.freeze();check(rejects(function(){E.registerMilestoneBonus(owner,later,supplied);}),"late bonus registration refuses after world settlement");
local current=S.newData(3,1,1,0,0,false),owned=E.increment(owner,current,metric,1,3);
check(owned.Awards.len()==1 && owned.Awards[0]==badge && E.recordStats(current)[0].Value==1,"one atomic threshold award supplies the displayed value");
local proof={Event=owner+":event",Choice=owner+":choice",Instance=owner+":instance",Title="A deed",Text="A credited deed",Participants=[],Item=""};
N.record(owner,current,proof,3);
N.award(owner,current,storyID,N.key(proof),3);N.award(owner,current,legacyID,N.key(proof),3);
function presented(data,id){foreach(row in M.list(data))if(row.ID==id)return row;return null;}
local road=presented(current,badge),legend=presented(current,storyID),legacy=presented(current,legacyID);
check(road.IconFrame=="ui/milestones/dcd_tier/notable.png" && road.IconInset==0 && road.Icon=="ui/icons/special.png","framing uses the immutable registered tier, inset and original symbol");
check(legend.IconFrame=="ui/milestones/dcd_tier/legendary.png" && legend.IconInset==10 && !("IconFrame" in legacy),"story opt-in uses its own tier while a legacy definition retains its complete icon");
check(!("IconFrame" in current.StoryData.Awards[storyID].Definition) && !("IconFrame" in E.definition(owner,current,badge)),"only presentation changes; stored definitions keep their old fields");
local before=D.Honours.snapshot(S.newData(3,1,1,0,0,false)),honours=D.Honours.compare(before,current,"Hermann");
check(honours.Awards.len()==1 && honours.Awards[0].IconFrame==road.IconFrame,"eligible threshold honours use the same frame and retain normal eligibility");
local stats=R.totals(R.snapshot(current),"general",{});
check(stats.Bravery==1 && !("MeleeSkill" in stats) && R.firstMythic(current)==null,"passive is detached and no custom rank grants mythic perk authority");
R.ensure(current).ActiveID=badge;stats=R.totals(R.snapshot(current),"general",{});
check(stats.Bravery==1 && stats.MeleeSkill==2 && R.totals(R.snapshot(current,false),"general",{}).len()==0,"selected bonus shares the existing setting and active slot");
local restored=S.restore(C.unpack(C.pack(current)),current.UID);
check(R.snapshot(restored).ActiveID==badge && E.recordStats(restored)[0].Value==1,"existing codec round trips the owned active and counter");
local history=restored.History.len();
check(!E.increment(owner,restored,metric,0,4).Changed && restored.History.len()==history,"zero write cannot duplicate an award");
check(rejects(function(){E.increment(owner,restored,metric,3,4);}) && E.getCounter(owner,restored,metric)==1,"overflow leaves the accepted counter unchanged");
local provider=E.Providers[owner];delete E.Providers[owner];
check(!("IconFrame" in presented(restored,storyID)) && presented(restored,storyID).Icon==story.Icon,"absent provider retains its historical fallback without visible new frame authority");
check(S.restore(C.unpack(C.pack(restored)),restored.UID).Distinctions.ActiveID==badge
    && R.snapshot(restored).ActiveID==null && R.totals(R.snapshot(restored),"general",{}).len()==0
    && E.recordStats(restored).len()==0 && E.getCounter(owner,restored,metric)==1,"absent provider retains a readable save and stored count while dropping live authority");
E.Providers[owner] <- provider;
E.increment(owner,restored,metric,1,5);
check(R.snapshot(restored).ActiveID==null && R.snapshot(restored).MedalIDs.len()==0,"higher descriptive family rank replaces the lower bonus rather than stacking it");
print("PASS "+checks+" modder milestone checks\n");
