// Native-style delegated child m tables, exercising the production wrappers.
local root=vargv[0],passed=0,hooks={},rows=[],active=null,charge={Armed=true,Spent=false},other=null,throws=false,round=1;
function check(ok,message){if(!ok)throw message;passed++;}
charge.selected <- function(){return true;};charge.m <- charge;
::DynamicCharacterDossier <- {MH={hook=function(path,callback){local q={m={}};
    foreach(name in path=="scripts/skills/skill" ? ["getFatigueCost","use","attackEntity","isUsingHitchance","getHitchance"] : path=="scripts/skills/skill_container" ? ["buildPropertiesForUse","buildPropertiesForDefense","callSkillsFunction"] : ["onDamageReceived"])q[name] <- null;
    callback(q);hooks[path] <- q;}}};
local actor={getID=function(){return 7;}};active=actor;
::Tactical <- {TurnSequenceBar={getActiveEntity=function(){return active;}}};
::Time <- {getRound=function(){return round;}};
dofile(root+"/mod/dynamic_character_dossier/integration/unwritten_blow.nut");
local q=hooks["scripts/skills/skill"],parent=clone q.m;
parent.IsWeaponSkill <- true;parent.Item <- {isNull=function(){return false;}};parent.DirectDamageMult <- 0.15;
local container={getActor=function(){return actor;},getSkillByID=function(id){return id=="actives.dcd_unwritten_blow" ? charge : null;}};
container.buildPropertiesForUse <- hooks["scripts/skills/skill_container"].buildPropertiesForUse(function(skill,target){
    check(this==container && this.getActor()==actor,"native property builder retains its skill-container receiver");
    check(skill.isUsingHitchance(),"native weapon perk callbacks retain normal attack classification");
    return {DamageDirectMult=1.0,DamageDirectAdd=0.0,DamageDirectMeleeAdd=0.0,DamageDirectRangedAdd=0.0,DamageArmorMult=0.75};});
container.buildPropertiesForDefense <- hooks["scripts/skills/skill_container"].buildPropertiesForDefense(function(attacker,skill){
    check(this==container && this.getActor()==actor,"native defense builder retains its skill-container receiver");return true;});
local target={getID=function(){return 8;},isAlive=function(){return true;},isAttackable=function(){return true;}};
local tile={getEntity=function(){return target;}};
target.protectedDamage <- hooks["scripts/entity/tactical/actor"].onDamageReceived(function(attacker,skill,info){
    check(this==target && this.isAlive(),"native damage callback retains its target receiver");
    // Native Nimble's guard uses isUsingHitchance before applying its reduction.
    return skill.isUsingHitchance() ? info.Damage*0.4 : info.Damage;});
function skill(aoe=false){local m={AOE=aoe};m.setdelegate(parent);
    local s={m=m,getID=function(){return "actives.slash";},getContainer=function(){return container;},isAttack=function(){return true;},isAOE=function(){return this.m.AOE;}};
    s.isUsingHitchance <- q.isUsingHitchance(function(){return true;});
    s.getFatigueCost <- q.getFatigueCost(function(){return 9;});
    s.attackEntity <- q.attackEntity(function(user,target,diversion=true){local p=container.buildPropertiesForUse(this,target);
        rows.push({Owned="DCDFirstUnwritten" in this.m,Direct=p.DamageDirectMult*(this.m.DirectDamageMult+p.DamageDirectAdd),Armor=p.DamageArmorMult,Certain=!this.isUsingHitchance()});
        check(container.buildPropertiesForDefense(user,this),"native defense callback executes");
        check(target.protectedDamage(user,this,{Damage=40})==16,"native target damage protection remains effective");
        if(other!=null)check(!other.m.DCDDirectUse && !other.m.DCDFirstUnwritten,"sibling skill inherits no transient flags");
        if(throws)throw "native attack failure";return true;});
    s.use <- q.use(function(tile,free=false){return this.attackEntity(actor,target);});return s;
}
local a=skill(),b=skill();other=b;
check(!("DCDFirstUnwritten" in a.m) && !a.m.DCDFirstUnwritten,"flag begins on the native delegate");
check(a.getFatigueCost()==24,"flat surcharge follows reduced native cost");
check(a.use(tile),"direct committed attack executes");
check(rows[0].Owned && rows[0].Certain && rows[0].Direct==1.0 && rows[0].Armor==0.0,"first direct strike passes owned-slot admission and bypasses armour");
check(charge.Spent && !charge.Armed,"first strike consumes the reserve");
check(!parent.DCDDirectUse && !parent.DCDFirstUnwritten && !a.m.DCDDirectUse && !a.m.DCDFirstUnwritten && !a.m.DCDNativeHitchance,"defaults stay unchanged and all scopes restore");
check(a.getFatigueCost()==9,"consumed reserve adds no later cost");
a.attackEntity(actor,target);check(!rows.top().Certain && rows.top().Armor==0.75,"later multistrike stays native");
charge.Armed=true;charge.Spent=false;a.use(tile,true);
check(charge.Armed && !charge.Spent && !rows.top().Certain,"free reaction cannot spend or empower reserve");
local splash=skill(true);splash.use(tile);
check(charge.Armed && !charge.Spent && !rows.top().Certain,"AoE cannot empower its strike");
throws=true;try{a.use(tile);}catch(error){}
check(!a.m.DCDDirectUse && !a.m.DCDFirstUnwritten && !parent.DCDDirectUse,"native exception restores instance state without changing delegate");
throws=false;charge.Armed=true;charge.Spent=false;local scheduled=null,delayed=skill();
delayed.use=q.use(function(tile,free=false){scheduled=function(){return this.attackEntity(actor,tile.getEntity());}.bindenv(this);return true;});
check(delayed.use(tile) && !delayed.m.DCDDirectUse && delayed.m.DCDCommittedStrike!=null,"native scheduled first strike retains only its committed target after use returns");
local directUse=delayed.use;delayed.use=q.use(function(tile,free=false){return this.attackEntity(actor,tile.getEntity());});delayed.use(tile,true);delayed.use=directUse;
check(charge.Armed && !charge.Spent && !rows.top().Certain && delayed.m.DCDCommittedStrike!=null,"free attack cannot borrow a pending paid action's reservation");
check(scheduled() && rows.top().Certain && rows.top().Direct==1.0 && charge.Spent,"native scheduled first strike consumes and empowers the same armed action");
check(delayed.m.DCDCommittedStrike==null && !parent.DCDCommittedStrike,"scheduled commitment clears without modifying shared defaults");
charge.Armed=true;charge.Spent=false;delayed.use(tile);charge.Armed=false;scheduled();
check(!charge.Spent && !rows.top().Certain,"expired turn cannot empower a delayed attack");
charge.Armed=true;delayed.use(tile);round++;scheduled();
check(!charge.Spent && !rows.top().Certain,"a rearmed later round cannot empower the earlier committed action");
delayed.m.DCDCommittedStrike=null;
charge.Armed=true;charge.Spent=false;delayed.use=q.use(function(tile,free=false){return false;});
check(!delayed.use(tile) && delayed.m.DCDCommittedStrike==null && charge.Armed && !charge.Spent,"rejected native use cannot leave a deferred commitment or spend charge");
::inherit <- function(path,definition){return definition;};
::Const <- {SkillType={Active=1},SkillOrder={NonTargeted=2}};
dofile(root+"/mod/scripts/skills/actives/dcd_unwritten_blow.nut");
local nativeActive=::dcd_unwritten_blow;nativeActive.Const <- ::Const;
foreach(key in ["ID","Name","Description","Icon","IconDisabled","Overlay","Type","Order","IsActive","IsTargeted","ActionPointCost","FatigueCost","IsSerialized"])nativeActive.m[key] <- null;
nativeActive.create();
check(nativeActive.m.Icon=="ui/skills/dcd_unwritten_blow.png" && nativeActive.m.IconDisabled=="ui/skills/dcd_unwritten_blow_disabled.png",
    "the native active uses its own enabled and disabled artwork rather than the default star");
check(nativeActive.m.Order==2 && nativeActive.m.IsSerialized==false && nativeActive.m.ActionPointCost==0 && nativeActive.m.FatigueCost==0,"native active constructor completes with real NonTargeted order and transient zero-cost state");
print("PASS "+passed+" unwritten inheritance070\n");
