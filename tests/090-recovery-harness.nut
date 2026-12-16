local root=vargv[0],native=vargv[1],passed=0,wrapped=null,members=[];
function check(v,label){if(!v)throw label;passed++;}
::Const <- {SkillType={Injury=12,PermanentInjury=8}};
::DynamicCharacterDossier <- {CampaignEpoch=1,Loading=false,MH={function hook(path,callback){local q={onUse=null};callback(q);wrapped=q.onUse;}}};
::World <- {Flags={}};local D=::DynamicCharacterDossier;
dofile(root+"/mod/dynamic_character_dossier/core/store.nut");
dofile(root+"/mod/dynamic_character_dossier/core/presentation.nut");
D.Characters <- {function active(b){return members.find(b)!=null;},function get(b){return b.m.DCDData;},function day(){return 150;}};
dofile(root+"/mod/dynamic_character_dossier/integration/recovery.nut");
::inherit <- function(parent,definition){return definition;};
dofile(native+"/scripts/items/special/fountain_of_youth_item.nut");
local item=::fountain_of_youth_item;
item.Const <- ::Const;item.Sound <- {function play(path,volume){}};item.Const.Sound <- {Volume={Inventory=1}};
local skillMap={},actor={m={DCDData=D.Store.newData(1,10,10,50,80,false)},
    Skills={function hasSkill(id){return id in skillMap;},function hasSkillOfType(type){return this.getAllSkillsOfType(type).len()>0;},
        function getAllSkillsOfType(type){local out=[];foreach(id,row in skillMap)if((row.Type&type)!=0)out.push(row);return out;},
        function removeByType(type){local ids=[];foreach(id,row in skillMap)if((row.Type&type)!=0)ids.push(id);foreach(id in ids)delete skillMap[id];},
        function removeByID(id){if(id in skillMap)delete skillMap[id];}},Flags={Rows={},function set(k,v){this.Rows[k] <- v;}},
    function getSkills(){return this.Skills;},function getFlags(){return this.Flags;},function setHitpoints(v){},function getHitpointsMax(){return 60;},
    function getSprite(name){return {Visible=true,function resetBrush(){}};}
};members.push(actor);
function add(id,type,name){skillMap[id] <- {ID=id,Type=type,Name=name,function getID(){return this.ID;},function getNameOnly(){return this.Name;}};}
add("injury.missing_eye",8,"Missing Eye");add("injury.maimed_foot",8,"Maimed Foot");add("trait.old",1,"Old");
local data=actor.m.DCDData;data.Counters.permanent_injuries=3;data.PermanentInjuryIDs["injury.missing_eye"] <- true;data.Milestones["iron_remains"] <- 40;
D.Store.record(data,"permanent_injury",{injury="injury.missing_eye",name="Missing Eye"},20);
local use=wrapped(item.onUse),result=use.call(item,actor,null);
check(result && skillMap.len()==0,"real native Water Skin removes native injuries and Old");
check(D.Store.count(data,"bodily_recovery")==1,"one observed recovery");
check(data.Counters.permanent_injuries==3 && data.PermanentInjuryIDs["injury.missing_eye"] && data.Milestones["iron_remains"]==40,"lifetime injury proof and distinction retained");
check(data.History[0].Day==20 && data.History.top().Day==150,"past date retained, recovery observed now");
local prose=D.Presentation.describe(data.History.top());check(prose.find("Old age")!=null && prose.find("Water Skin")!=null,"plain recovery prose");
check(!use.call(item,actor,null) && D.Store.count(data,"bodily_recovery")==1,"native refusal cannot duplicate memory");
add("injury.missing_eye",8,"Missing Eye");check(use.call(item,actor,null) && D.Store.count(data,"bodily_recovery")==2,"a later real injury can recover again");
check(data.Counters.permanent_injuries==3 && data.History[0].Day==20,"recovery never subtracts lifetime observations");
add("injury.broken_ribs",4,"Broken Ribs");check(use.call(item,actor,null) && D.Store.count(data,"bodily_recovery")==2,"temporary-only medicine avoids miracle spam");
add("injury.missing_eye",8,"Missing Eye");local old=item.onUse;
local loadDuring=function(bro,other=null){local r=old.call(item,bro,other);D.CampaignEpoch++;return r;};
check(wrapped(loadDuring).call(item,actor,null) && D.Store.count(data,"bodily_recovery")==2,"reentrant load cannot attribute old medicine to another epoch");
add("injury.missing_eye",8,"Missing Eye");local removeDuring=function(bro,other=null){local r=old.call(item,bro,other);members.clear();return r;};
check(wrapped(removeDuring).call(item,actor,null) && D.Store.count(data,"bodily_recovery")==2,"removed actor cannot gain late history");
print("PASS "+passed+" observed native recovery090 checks\n");
