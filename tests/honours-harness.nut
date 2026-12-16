// Production comparisons against real catalogue and personal records. No battle
// history is saved, and an award date alone never proves a new achievement.
local root=vargv[0],checks=0;
function check(value,label){if(!value)throw "FAIL "+label;checks++;}
::Math <- {max=function(a,b){return a>b?a:b;}};
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/distinctions","core/camp_mentor","core/personal_records","core/honours"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,H=D.Honours;
function fresh(uid=1){return ::DynamicCharacterDossier.Store.newData(uid,10,1,0,0,false);}
function award(data,id){::DynamicCharacterDossier.Milestones.award(data,id,10,"test");}
function ids(rows){local result=[];foreach(row in rows)result.push(row.MilestoneID);return result;}
local data=fresh();award(data,"killer");local before=H.snapshot(data);
check(H.compare(before,data,"Hermann").Awards.len()==0,"existing same-day medals are not replayed");
before.Milestones.killer=false;
check(H.compare(before,data,"Hermann").Awards.len()==0,"set membership rather than truthiness determines prior awards");
before=H.snapshot(fresh());
foreach(id in ["blooded","first_blood","scarred_once","survivor","mark_of_flight","beast_hunter"])award(data,id);
local newOnly=H.compare(H.snapshot(fresh()),data,"Hermann");
check(newOnly.Awards.len()==3 && ids(newOnly.Awards).find("killer")!=null && ids(newOnly.Awards).find("survivor")!=null && ids(newOnly.Awards).find("beast_hunter")!=null,"Common firsts remain quiet; Notable survival and Renowned enemy distinctions receive recognition");
award(data,"seasoned_killer");
newOnly=H.compare(H.snapshot(fresh()),data,"Hermann");
check(newOnly.Awards.len()==3 && ids(newOnly.Awards).find("seasoned_killer")!=null && ids(newOnly.Awards).find("killer")==null,"only highest newly reached family rank is displayed");
foreach(id in ["veteran","old_guard","champions_bane","orcslayer","grave_walker","leviathans_bane","winters_bane","the_unbroken_line","lorebreaker"])award(data,id);
newOnly=H.compare(H.snapshot(fresh()),data,"<b>Hermann</b>","withdrawal");
local awarded=ids(newOnly.Awards);
foreach(id in ["veteran","old_guard","champions_bane","orcslayer","grave_walker","leviathans_bane","winters_bane","the_unbroken_line","lorebreaker"])
    check(awarded.find(id)!=null,"substantial progression or rare standalone included "+id);
foreach(row in newOnly.Awards)check(row.Outcome=="withdrawal" && row.Name=="<b>Hermann</b>","outcome and plain names retained without synthetic victory");
foreach(row in newOnly.Awards)if(row.Class=="Mythical Distinction")check(row.RewardText=="Mythical rewards are checked after returning to the world.","mythic presentation never promises an immediate perk");
local mismatch=D.Store.copy(data);mismatch.UID=2;
check(H.compare(before,mismatch,"Other").Awards.len()==0,"different stable identity cannot inherit honours");
data=fresh();before=H.snapshot(data);data.Counters.kills=3;D.Records.considerBest(data,3,10,false,{Outcome="victory"});
local personal=H.compare(before,data,"Hermann","victory");
check(personal.Bests.len()==1 && personal.Bests[0].Kills==3,"new observed three-kill record agrees with actual deployment delta");
check(H.assemble([personal],1,1,10,"Watchtower","victory")==null,"PB alone never opens a sheet or notice");
award(data,"champions_bane");personal=H.compare(before,data,"Hermann","victory");
local result=H.assemble([personal],1,1,10,"Watchtower","victory");
check(result.AwardCount==1 && result.Entries.len()==2 && result.Entries[0].Kind=="milestone" && result.Entries[1].Kind=="personal_best","PB is muted supplementary to meaningful awards");
check(H.compare(H.snapshot(data),data,"Hermann").Bests.len()==0,"tied or stale records are not replayed");
local badDelta=D.Store.copy(data);badDelta.Counters.kills=4;
check(H.compare(before,badDelta,"Hermann").Bests.len()==0,"stale observed best with mismatching native delta is skipped");
local small=fresh();small.Counters.kills=2;D.Records.considerBest(small,2,10,false);
check(H.compare(before,small,"Hermann").Bests.len()==0,"routine one or two-kill initial records remain quiet");
local legacy=fresh();legacy.Counters.kills=9;D.Store.record(legacy,"notable_battle",{personalKills=9,battleResult="victory"},10);
check(D.Records.best(legacy)==null && H.compare(before,legacy,"Hermann").Bests.len()==0,"legacy estimates are not current battle records");
local fatal=fresh();fatal.Counters.kills=5;award(fatal,"killer");D.Records.considerBest(fatal,5,10,true,{Outcome="victory"});
local final=H.compare(before,fatal,"Hermann","victory",true);
check(final.Awards[0].Fatal && final.Awards[0].Outcome=="unknown" && final.Bests[0].Title=="Final battle record" && final.Bests[0].Outcome=="unknown","fatal honours do not invent a last stand or attribute company victory");
local independent=fresh(2);award(independent,"champions_bane");
result=H.assemble([H.compare(H.snapshot(fresh(2)),independent,"Dietrich"),H.compare(before,data,"Hermann")],1,2,10,"","non_victory");
check(result.Entries.len()==3 && result.Entries[2].Kind=="personal_best","other brother's award permits supplementary PB without PB prompt");
local many=[];for(local i=0;i<130;i++)many.push({Awards=[{Kind="milestone",UID=i+1}],Bests=[]});
result=H.assemble(many,1,3,10,"","unknown");
check(result.Entries.len()==128 && result.Truncated && result.AwardCount==130,"single-battle payload has strict display bound without altering awards");
before=H.snapshot(data);before.Milestones.champions_bane=false;before.Best.Kills=99;
check(data.Milestones.champions_bane==10 && D.Records.best(data).Kills==3,"deployment baseline is detached from live durable data");
print("PASS "+checks+" battle honours checks\n");
