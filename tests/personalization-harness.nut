// Run the real native rename function and guarded DCD UI actions. Engine actor,
// world and tooltip services are narrow facades; game files are never modified.
local root=vargv[0],checks=0,hooks={},tooltipDefinitions=null,tactical=false;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rowCount(data,type){local count=0;foreach(entry in data.History)if(entry.Type==type)count++;return count;}
function same(a,b) {
    if(typeof a!=typeof b)return false;
    if(typeof a=="table" || typeof a=="array") {
        if(a.len()!=b.len())return false;
        foreach(key,value in a)if(!(key in b) || !same(value,b[key]))return false;
        return true;
    }
    return a==b;
}
::inherit <- function(path,definition){return definition;};
::Math <- {max=function(a,b){return a>b?a:b;},maxf=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={Injury=1,PermanentInjury=2},FatalityType={None=0},MoraleCheckType={Default=0},
    XP={MaxLevelWithPerkpoints=11},Items={ItemFilter={All=0}},CharacterScreen={ErrorCode={FailedToFindEntity=1}}};
::logInfo <- function(text){};::logWarning <- function(text){};
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/player.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/ui/screens/character/character_screen.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,
    Mod={Tooltips={setTooltips=function(definitions){tooltipDefinitions=definitions;}}},
    MH={hook=function(path,callback){
        local q={convertEntityToUIData=null,getObituaryInfo=null,create=null,addFallen=null,onSerialize=null,onDeserialize=null,
            gatherBrothers=null,general_onUpdateNameAndTitle=null,convertFallenToUIData=null,onClose=null,hide=null,onScreenHidden=null,onScreenDisconnected=null,
            topbar_options_module_onObituaryButtonClicked=null,toggleMenuScreen=null};
        if(!(path in hooks))hooks[path] <- [];
        hooks[path].push(q);callback(q);
    }}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
function flags(){return {values={},has=function(key){return key in this.values;},get=function(key){return key in this.values?this.values[key]:false;},
    getAsInt=function(key){return key in this.values?this.values[key]:0;},set=function(key,value){this.values[key] <- value;},
    increment=function(key,amount){this.set(key,this.getAsInt(key)+amount);}};}
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
::World <- {Flags=flags(),State={},Assets={m={DailyWageMult=1.0}},Statistics={m={Fallen=[]},getFallen=function(){return this.m.Fallen;}},
    getPlayerRoster=function(){return roster;},getTime=function(){return {Days=20};}};
::Tactical <- {State=null,isActive=function(){return tactical;},getEntityByID=function(id){foreach(bro in roster.Brothers)if(::DynamicCharacterDossier.Characters.unwrap(bro).getID()==id)return ::DynamicCharacterDossier.Characters.unwrap(bro);return null;}};
function brother(id,name) {
    local f=flags();
    local actor={m={DCDData=null,Name=name,Title="",CurrentProperties={DailyWage=17,DailyWageMult=1.0,DailyFood=2.0}},id=id,days=100,alive=true,
        stats={Battles=25,Kills=50,MostPowerfulVanquishedXP=0},
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
        getName=function(){return this.m.Name+this.m.Title;},getNameOnly=function(){return this.m.Name;},getTitle=function(){return this.m.Title;},
        setName=function(value){this.m.Name=value;},setTitle=function(value){this.m.Title=value;},isPlayerControlled=function(){return true;},isAlive=function(){return this.alive;},
        getBackground=function(){return {getName=function(){return "Farmhand";}};},getDaysWithCompany=function(){return this.days;},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};},
        getDailyCost=::player.getDailyCost,getDailyFood=::player.getDailyFood
    };
    local inherited={isAlive=actor.isAlive,getBackground=actor.getBackground}.setdelegate(getroottable());
    delete actor.isAlive;delete actor.getBackground;return actor.setdelegate(inherited);
}
foreach(file in ["core/store","core/personal_records","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/observations","core/presentation","core/memorial_archive",
    "integration/characters","api","integration/memorials","integration/personalization","integration/ui","integration/memorial_ui"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,P=D.Personalization,a=brother(101,"Hermann"),b=brother(102,"Hermann");
check(!("getBackground" in a) && !("isAlive" in a) && a.isAlive(),"native delegate methods resolve without own-slot membership");
roster.Brothers=[a,b];D.Characters.ensureRoster();
local canonical=D.Characters.get(a),uid=canonical.UID,screen=hooks["scripts/ui/screens/character/character_screen"].top();
screen.m <- {JSHandle={},JSDataSourceHandle={}};screen.visible <- true;
screen.isVisible <- function(){return this.visible;};::World.State.m <- {CharacterScreen=screen};
function request(action,revision,text=null,noteID=null) {
    return {action=action,entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,revision=revision,text=text,noteId=noteID};
}
local before=D.Store.copy(canonical),publicBefore=::Dossier.get(a),view=P.project(a);
check(same(before,canonical) && !("PersonalRecords" in canonical),"Details projection does not initialize persistent supplement");
check(!("PersonalRecords" in ::Dossier.get(a)) && same(publicBefore,::Dossier.get(a)),"internal Details does not alter public capture");
check(view.PersonalDetails.Notes.len()==0 && view.PersonalDetails.NotesRevision==0 && view.PersonalDetails.NoteLimit==12
    && view.PersonalDetails.NoteTextLimit==240 && !("BestBattle" in view.PersonalDetails),"empty Details uses bounded notes and absent unknown record");
check(view.PersonalDetails.Families.len()==8 && view.PersonalDetails.Stats.len()==6,"Details contains all eight reward progressions and six covered statistics");
local ranked=0;
foreach(family in view.PersonalDetails.Families) {
    ranked+=family.Ranks.len();
    foreach(rank in family.Ranks)check(rank.ID!="leviathans_bane" && rank.ID!="lorebreaker" && rank.ID!="winters_bane"
        && rank.ID!="the_unbroken_line","unearned standalone mythic distinctions remain absent");
    if(family.ID=="kills")check(family.Ranks[0].Earned && family.Ranks[1].Earned && !family.Ranks[2].Earned
        && family.NextID=="seasoned_killer" && family.Value==50,"rank ladder uses earned state and next known rank");
}
check(ranked==25,"progression ladder includes scars, survivals and champion ranks without inventing standalone chains");
foreach(pair in [["scarred_once","iron_remains"],["survivor","twice_born"],["champions_bane","champion_hunter"]]) {
    local first=D.Milestones.progression(D.Milestones.definition(pair[0])),last=D.Milestones.progression(D.Milestones.definition(pair[1]));
    check(first.family==last.family && first.rank==1 && last.rank==(pair[1]=="iron_remains" ? 3 : 2),"earlier-rank family uses canonical reward ranks including War-Worn");
}
check(D.Milestones.progression(D.Milestones.definition("blooded"))==null,"Blooded remains independent of Veteran reward progression");
view.PersonalDetails.Families[0].Ranks[0].Name="Changed";view.PersonalDetails.Stats[0].Value=999;
check(P.project(a).PersonalDetails.Families[0].Ranks[0].Name!="Changed" && P.project(a).PersonalDetails.Stats[0].Value!=999,"Details rows are detached from definitions and actor state");
local result=screen.onDCDPersonalAction(request("add",0,"A steady hand."));
check(result.Success && result.Dossier.UID==uid && result.Dossier.PersonalDetails.Epoch==D.CampaignEpoch,"native action bridge returns same captured UID and epoch");
check(result.Dossier.PersonalDetails.Notes.len()==1 && result.Dossier.PersonalDetails.Notes[0].Text=="A steady hand.","accepted note projects with its own ID and day");
local noteID=result.Dossier.PersonalDetails.Notes[0].ID,revision=result.Dossier.PersonalDetails.NotesRevision;
result.Dossier.PersonalDetails.Notes[0].Text="Browser rewrite";
check(D.Records.notes(canonical)[0].Text=="A steady hand." && !("PersonalRecords" in ::Dossier.get(a)),"browser edits cannot mutate owned note text or public supplements");
local staleResult=screen.onDCDPersonalAction(request("edit",0,"Stale",noteID));
check(!staleResult.Success && staleResult.Dossier.UID==uid && staleResult.Dossier.PersonalDetails.Epoch==D.CampaignEpoch
    && staleResult.Dossier.PersonalDetails.NotesRevision==revision && staleResult.Dossier.PersonalDetails.Notes[0].Text=="A steady hand.",
    "stale revision returns the correct current notes for review without rebasing the draft");
check(staleResult.Reason=="revision_conflict" && staleResult.RefreshRequired,"only an explicit revision conflict authorizes cached-record refresh");
staleResult.Dossier.PersonalDetails.Notes[0].Text="Rejected draft rewrite";
check(D.Records.notes(canonical)[0].Text=="A steady hand.","conflict recovery projection is detached and cannot write a note");
staleResult=screen.onDCDPersonalAction(request("add",0,"Duplicate queued add"));
check(!staleResult.Success && staleResult.Dossier.PersonalDetails.Notes.len()==1 && D.Records.notes(canonical).len()==1,
    "duplicate queued add recovers current notes without adding a second row");
check(screen.onDCDPersonalAction(request("edit",revision,"Held the rear guard.",noteID)).Success,"matching revision edits the captured note");
revision=canonical.PersonalRecords.NotesRevision;
check(D.Records.notes(canonical)[0].EditedDay==20,"edit day uses company day convention");
local publicEdited=::Dossier.get(a),publicNote=null;
foreach(entry in publicEdited.History) if(entry.Type=="captain_note")publicNote=entry;
check(publicNote!=null && !("DCDOwnedNote" in publicNote) && !("noteID" in publicNote.Data)
    && publicNote.Data.editedDay==20 && publicNote.Data.text=="Held the rear guard.","public history keeps visible edited note metadata without operational ownership or IDs");
check("DCDOwnedNote" in canonical.History.filter(function(i,entry){return entry.Type=="captain_note";})[0],"public stripping cannot remove canonical note ownership");
local saved=D.Store.copy(canonical);
foreach(bad in [null,0,"bad",{},request("unknown",revision),request("add",revision,"text","wrong"),
    request("edit",revision,"text",noteID+0.5),request("edit",revision,"text",null)])
    check(!screen.onDCDPersonalAction(bad).Success && same(saved,canonical),"malformed action is harmless and cannot change records");
local wrong=request("edit",revision,"Wrong brother",noteID);wrong.dossierUID=D.Characters.uid(b);
local rejected=screen.onDCDPersonalAction(wrong);
check(!rejected.Success && !("Dossier" in rejected) && same(saved,canonical),"same-name brother cannot receive another UID's note or recovery projection");
wrong=request("edit",revision,"Wrong brother",noteID);wrong.entityId=b.id;
check(!screen.onDCDPersonalAction(wrong).Success && same(saved,canonical),"runtime ID and stable UID must identify one actor");
wrong=request("edit",revision,"Wrong campaign",noteID);wrong.epoch++;
rejected=screen.onDCDPersonalAction(wrong);
check(!rejected.Success && !("Dossier" in rejected) && same(saved,canonical),"stale campaign epoch rejects a live UID reused by rollback and reveals no recovery projection");
wrong=request("edit",revision,"Fractional identity",noteID);wrong.entityId+=0.5;
check(!screen.onDCDPersonalAction(wrong).Success,"fractional identity is rejected");
wrong=request("edit",revision,"Overflow identity",noteID);wrong.entityId=1e30;
check(!screen.onDCDPersonalAction(wrong).Success,"out-of-range numeric identity is harmless");
wrong=request("edit",revision,"Integral JSON identity",noteID);wrong.entityId=wrong.entityId.tofloat();wrong.dossierUID=wrong.dossierUID.tofloat();
check(screen.onDCDPersonalAction(wrong).Success,"exact integral JSON identities remain supported");
revision=canonical.PersonalRecords.NotesRevision;saved=D.Store.copy(canonical);
screen.visible=false;
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"queued note action cannot mutate after native screen closes");screen.visible=true;
local dataHandle=screen.m.JSDataSourceHandle;screen.m.JSDataSourceHandle=null;
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"disconnected native screen cannot write a note");screen.m.JSDataSourceHandle=dataHandle;
::World.State.m.CharacterScreen={};
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"foreign visible screen cannot mutate current company's notes");::World.State.m.CharacterScreen=screen;
a.alive=false;
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"dead actor still awaiting native roster removal is read-only");a.alive=true;
local duplicate=clone a;roster.Brothers.push(duplicate);
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"ambiguous numeric/UID identity rejects notes without selecting first match");roster.Brothers.pop();
local lookup=::Tactical.getEntityByID;::Tactical.getEntityByID=function(id){return duplicate;};
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"native entity lookup must resolve the exact roster actor");::Tactical.getEntityByID=lookup;
local worldOwner=::World.State;::World.State=::WeakTableRef(worldOwner);
local noopText=D.Records.notes(canonical)[0].Text;
check(screen.onDCDPersonalAction(request("edit",revision,noopText,noteID)).Success && same(saved,canonical),"native weak world owner permits a valid visible note action");::World.State=worldOwner;
local tacticalScreen=clone screen;tacticalScreen.m=clone screen.m;
local tacticalOwner={m={CharacterScreen=tacticalScreen}};::Tactical.State=::WeakTableRef(tacticalOwner);tactical=true;
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"old world character screen is inactive while tactical screen owns the Chronicle");
check(tacticalScreen.onDCDPersonalAction(request("edit",revision,noopText,noteID)).Success && same(saved,canonical),"current native weak tactical owner keeps living Captain notes available during combat");
tactical=false;::Tactical.State=null;
local stableClock=::World.getTime,stableFlags=::World.Flags;
::World.getTime=function(){::World.Flags=flags();return {Days=20};};
local lateClockResult=screen.onDCDPersonalAction(request("edit",revision,"A stale company note",noteID));
::World.getTime=stableClock;::World.Flags=stableFlags;
check(!lateClockResult.Success && same(saved,canonical),"company replacement during the last native day read cannot commit a note");
check(!P.action(request("edit",revision,"No native screen",noteID),null).Success && same(saved,canonical),
    "missing native screen returns a harmless note refusal");
local lateReplyGuard=P.captureReply(screen,a),stableIDGetter=a.getID;
a.getID=function(){::World.Flags=flags();return this.id;};
local lateReplyCurrent=P.replyCurrent(lateReplyGuard);
a.getID=stableIDGetter;::World.Flags=stableFlags;
check(!lateReplyCurrent,"company replacement inside the final native actor lookup refuses a stale UI reply");
local publicationGuard=P.captureReply(screen,a),publicationResponse={Success=true,Dossier=P.project(a)},publicationReads=0;
a.getID=function(){publicationReads++;return this.id;};
check(P.replyCurrent(publicationGuard),"ordinary current native reply remains admissible");
local guardReads=publicationReads;publicationReads=0;
a.getID=function(){publicationReads++;if(publicationReads==guardReads+1)::World.Flags=flags();return this.id;};
local latePublication=P.nativeReply(screen,a,publicationResponse,{id=a.id,character={}},publicationGuard);
a.getID=stableIDGetter;::World.Flags=stableFlags;
check(!latePublication.Success && !("Brother" in latePublication),
    "final converted actor ID lookup cannot publish into a replaced campaign");
D.Loading=true;check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"loading suppresses note mutation");D.Loading=false;
local state=::World.State;::World.State=null;
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"closed campaign suppresses note mutation");::World.State=state;
roster.Brothers.remove(0);
check(!screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && same(saved,canonical),"removed actor cannot be edited through a stale request");roster.Brothers.insert(0,a);
check(screen.onDCDPersonalAction(request("delete",revision,null,noteID)).Success && D.Records.notes(canonical).len()==0,"matching revision deletes only its owned note");

// Original native rename is exercised, including its converter and failure path.
local nativeCalls=0;
local converter=hooks["scripts/ui/global/data_helper"].top().convertEntityToUIData(function(entity,active){
    nativeCalls++;return {nativeName=entity.getNameOnly(),nativeTitle=entity.getTitle(),nativeMarker="untouched"};
});
::UIDataHelper <- {convertEntityToUIData=function(entity,active){return converter.call({},entity,active);}};
local host={helper_convertErrorToUIData=function(code){return {error=code,nativeMarker="error"};}}.setdelegate(getroottable());
local rename=screen.general_onUpdateNameAndTitle(::character_screen.general_onUpdateNameAndTitle);
local renamed=rename.call(host,[a.id,"Hermann","the Eyeless"]);
check(renamed.nativeMarker=="untouched" && renamed.nativeName=="Hermann" && renamed.nativeTitle=="the Eyeless" && nativeCalls==1,"rename wrapper preserves native return and calls native converter once");
check(rowCount(canonical,"name_changed")==1 && renamed.dossier.History.top().Type=="name_changed","one grouped actual title/name change appears in refreshed dossier");
rename.call(host,[a.id,"Hermann","the Eyeless"]);check(rowCount(canonical,"name_changed")==1,"identical native name/title does not manufacture history");
rename.call(host,[a.id,"Heinrich",""]);check(rowCount(canonical,"name_changed")==2 && a.m.Name=="Heinrich" && a.m.Title=="","grouped rename records actual before and after values");
check(rename.call(host,[999,"Nobody",""]).error==1 && rowCount(canonical,"name_changed")==2,"failed native lookup stays an error without a record");
D.Loading=true;rename.call(host,[a.id,"Loaded name",""]);D.Loading=false;
check(a.m.Name=="Loaded name" && rowCount(canonical,"name_changed")==2,"loading preserves native rename but suppresses DCD observation");
local epochRename=screen.general_onUpdateNameAndTitle(function(data){P.advanceEpoch();return ::character_screen.general_onUpdateNameAndTitle.call(this,data);});
epochRename.call(host,[a.id,"New campaign name",""]);
check(a.m.Name=="New campaign name" && rowCount(canonical,"name_changed")==2,"campaign change during a native rename cannot record an old-campaign memory");
local replaced=brother(a.id,"Replacement");replaced.getFlags().set("DCD.UID",uid);
local replacedRename=screen.general_onUpdateNameAndTitle(function(data){
    a.setName("Removed actor name");roster.Brothers[0]=replaced;return {nativeMarker="replaced"};
});
local replacementResult=replacedRename.call(host,[a.id,"Removed actor name",""]);
check(replacementResult.nativeMarker=="replaced" && !("dossier" in replacementResult) && rowCount(canonical,"name_changed")==2,
    "replacement actor with reused numeric identities cannot record a captured actor's rename");
roster.Brothers[0]=a;
// Native conversion happens after both setters; a failed response must not erase
// the fact that the actor's actual name was already committed.
local oldConverter=::UIDataHelper.convertEntityToUIData,priorNameRows=rowCount(canonical,"name_changed");
::UIDataHelper.convertEntityToUIData=function(entity,active){throw "native rename response error";};
seterrorhandler(function(e){if(e!="native rename response error")print("FAIL unexpected exception "+e+"\n");});
local renameThrew=false;try{rename.call(host,[a.id,"Confirmed despite response failure","the Patient"]);}catch(e){renameThrew=e=="native rename response error";}
::UIDataHelper.convertEntityToUIData=oldConverter;
check(renameThrew && a.m.Name=="Confirmed despite response failure" && a.m.Title=="the Patient"
    && rowCount(canonical,"name_changed")==priorNameRows+1,"failed native UI response preserves its error and one memory of the actual committed rename");
local observation=D.Records.recordNameChange;
D.Records.recordNameChange=function(data,bn,bt,an,at,day){throw "dossier observation error";};
seterrorhandler(function(e){if(e!="dossier observation error")print("FAIL unexpected exception "+e+"\n");});
local unaffected=rename.call(host,[a.id,"Native result survives","the Calm"]);
check(unaffected.nativeMarker=="untouched" && a.m.Name=="Native result survives","dossier observation failure cannot replace a successful native rename result");
D.Records.recordNameChange=observation;

// The real native setter/converter may replace owners without advancing epoch.
foreach(ownerCase in ["Flags","State","Statistics","Roster","ActorFlags","Data","Loading","LateDay"]) {
    local ownerFlags=::World.Flags,ownerState=::World.State,ownerStatistics=::World.Statistics,ownerRosterGetter=::World.getPlayerRoster;
    local ownerClock=::World.getTime,ownerActorFlags=a.getFlags,ownerData=a.m.DCDData,ownerEpoch=D.CampaignEpoch;
    local priorRenameRows=rowCount(ownerData,"name_changed"),nativeName="Owner guard "+ownerCase;
    local ownerRename=screen.general_onUpdateNameAndTitle(function(data) {
        local native=::character_screen.general_onUpdateNameAndTitle.call(this,data);
        if(ownerCase=="Flags")::World.Flags=flags();
        else if(ownerCase=="State")::World.State={m={CharacterScreen=screen}};
        else if(ownerCase=="Statistics")::World.Statistics=clone ownerStatistics;
        else if(ownerCase=="Roster") {
            local newRoster={Brothers=clone roster.Brothers,getAll=function(){return this.Brothers;}};
            ::World.getPlayerRoster=function(){return newRoster;};
        } else if(ownerCase=="ActorFlags") {
            local newFlags=flags();newFlags.set("DCD.UID",uid);a.getFlags=function(){return newFlags;};
        } else if(ownerCase=="Data")a.m.DCDData=D.Store.copy(ownerData);
        else if(ownerCase=="Loading")D.Loading=true;
        else ::World.getTime=function(){::World.Flags=flags();return {Days=20};};
        return native;
    });
    local ownerResult=ownerRename.call(host,[a.id,nativeName,""]);
    check(ownerResult.nativeMarker=="untouched" && a.m.Name==nativeName && D.CampaignEpoch==ownerEpoch,
        "same-epoch "+ownerCase+" transition retains the actual native rename and result");
    check(rowCount(ownerData,"name_changed")==priorRenameRows && rowCount(a.m.DCDData,"name_changed")==priorRenameRows
        && !("dossier" in ownerResult),"same-epoch "+ownerCase+" transition refuses stale rename memory and refresh");
    ::World.Flags=ownerFlags;::World.State=ownerState;::World.Statistics=ownerStatistics;::World.getPlayerRoster=ownerRosterGetter;
    ::World.getTime=ownerClock;a.getFlags=ownerActorFlags;a.m.DCDData=ownerData;D.Loading=false;
}
local stableRenameState=::World.State;::World.State=::WeakTableRef(stableRenameState);
local weakRenameRows=rowCount(canonical,"name_changed"),weakRename=rename.call(host,[a.id,"Weak owner rename",""]);
check(weakRename.nativeMarker=="untouched" && rowCount(canonical,"name_changed")==weakRenameRows+1 && "dossier" in weakRename,
    "exact native weak world owner accepts the real rename once");
::World.State=stableRenameState;
local stableProject=P.project,stableRenameConverter=::UIDataHelper.convertEntityToUIData,projectionFlags=::World.Flags;
// Keep the actual native rename body, isolating the optional DCD projection.
::UIDataHelper.convertEntityToUIData=function(entity,active){return {nativeMarker="projection",nativeName=entity.getNameOnly()};};
P.project=function(bro){local projected=stableProject.call(this,bro);::World.Flags=flags();return projected;};
local projectionRows=rowCount(canonical,"name_changed"),projectionRename=rename.call(host,[a.id,"Committed before projection",""]);
P.project=stableProject;::UIDataHelper.convertEntityToUIData=stableRenameConverter;::World.Flags=projectionFlags;
check(projectionRename.nativeMarker=="projection" && a.m.Name=="Committed before projection"
    && rowCount(canonical,"name_changed")==projectionRows+1 && !("dossier" in projectionRename),
    "owner change during post-commit projection retains the accepted actual rename but refuses stale refresh");

// The last screen/tactical getter cannot invalidate cached actor admission.
foreach(lastCase in ["Roster","Alive","UID"]) {
    local activeGetter=::Tactical.isActive,rosterGetter=::World.getPlayerRoster,lastReads=0;
    local priorData=D.Store.copy(canonical),priorAlive=a.alive,priorUID=a.getFlags().getAsInt("DCD.UID");
    ::Tactical.isActive=function() {
        lastReads++;
        if(lastReads==4) {
            if(lastCase=="Roster") {
                local replacement={getAll=function(){return [b];}};::World.getPlayerRoster=function(){return replacement;};
            } else if(lastCase=="Alive")a.alive=false;
            else a.getFlags().set("DCD.UID",priorUID+1000);
        }
        return activeGetter();
    };
    local lastResult=null,lastError=null;
    try {lastResult=P.action(request("add",canonical.PersonalRecords.NotesRevision,"Stale final "+lastCase),screen);}catch(e){lastError=e;}
    ::Tactical.isActive=activeGetter;::World.getPlayerRoster=rosterGetter;a.alive=priorAlive;a.getFlags().set("DCD.UID",priorUID);
    check(lastReads==4,"final tactical "+lastCase+" test reaches the actual last screen-state read");
    check(lastError==null && lastResult!=null && !lastResult.Success && !("Dossier" in lastResult) && same(priorData,canonical),
        "final tactical "+lastCase+" change refuses the note before mutation and refresh");
}
foreach(lastCase in ["Alive","UID"]) {
    local rosterGetter=::World.getPlayerRoster,lastReads=0,priorAlive=a.alive,priorUID=a.getFlags().getAsInt("DCD.UID");
    local priorRows=rowCount(canonical,"name_changed");
    local lastRename=screen.general_onUpdateNameAndTitle(function(data) {
        local native=::character_screen.general_onUpdateNameAndTitle.call(this,data);
        ::World.getPlayerRoster=function() {
            lastReads++;
            if(lastReads==2) {if(lastCase=="Alive")a.alive=false;else a.getFlags().set("DCD.UID",priorUID+1000);}
            return roster;
        };
        return native;
    });
    local lastResult=lastRename.call(host,[a.id,"Final roster "+lastCase,""]);
    ::World.getPlayerRoster=rosterGetter;a.alive=priorAlive;a.getFlags().set("DCD.UID",priorUID);
    check(lastReads>=2 && lastResult.nativeMarker=="untouched" && a.m.Name=="Final roster "+lastCase,
        "last roster "+lastCase+" test retains the actual native rename");
    check(rowCount(canonical,"name_changed")==priorRows && !("dossier" in lastResult),
        "last roster "+lastCase+" change refuses stale rename observation and projection");
}

// Epoch moves before the actual load/create callback, including a failed load.
local epoch=D.CampaignEpoch,stale=request("add",canonical.PersonalRecords.NotesRevision,"Prior save draft");
local loadHook=null;foreach(q in hooks["scripts/states/world_state"])if(q.onDeserialize!=null)loadHook=q;
local load=loadHook.onDeserialize(function(input){
    check(D.CampaignEpoch==epoch+1,"campaign epoch changes before original load callback");return input;
});
check(load.call({},17)==17 && !screen.onDCDPersonalAction(stale).Success,"load return is preserved and pending old-save actions are rejected");
epoch=D.CampaignEpoch;
seterrorhandler(function(e){if(e!="native load error")print("FAIL unexpected exception "+e+"\n");});
local failedLoad=loadHook.onDeserialize(function(input){throw "native load error";});
local threw=false;try{failedLoad.call({},null);}catch(e){threw=e=="native load error";}
check(threw && D.CampaignEpoch==epoch+1,"failed load also invalidates drafts without swallowing native error");
epoch=D.CampaignEpoch;
local create=hooks["scripts/statistics/statistics_manager"].top().create(function(){check(D.CampaignEpoch==epoch+1,"new campaign epoch advances before native statistics creation");return 23;});
check(create.call({})==23,"new campaign wrapper preserves native return");

// Frozen Details never reads another living brother's values or notes.
local added=screen.onDCDPersonalAction(request("add",canonical.PersonalRecords.NotesRevision,"Remembered in the company."));
check(added.Success,"living note created before frozen snapshot");
D.Records.considerBest(canonical,7,20,true,{Outcome="unknown",Encounter="Recorded encounter"});
D.Extensions.registerPresentation("audit","audit:training","training");D.Extensions.freeze();
D.Extensions.setPresentation("audit",canonical,"audit:training",{Title="Shield Drill",Text="Knock Back costs 3 less Fatigue.",Icon="ui/skills/active_04.png",Day=20,Enabled=true});
check(P.project(a).PersonalDetails.ExtensionRows[0].Enabled,"living Training row reflects the accepted enabled benefit");
local frozen=D.Characters.capture(a,true);
frozen.PersonalRecords <- D.Store.copy(canonical.PersonalRecords);
frozen.MemorialUID <- uid;frozen.OriginalDossierUID <- uid;frozen.Death <- {Day=20,Cause="Slain",Kind="other"};frozen.FinalInjuries <- [];frozen.Level <- 3;
D.MemorialArchive.add(D.Memorials.current(),frozen);
roster.Brothers.remove(0);b.stats.Kills=999;b.days=999;
local memorialHost={m={Visible=true,JSHandle={asyncCall=function(method,data){}}},isVisible=function(){return this.m.Visible;}},
    memorialRequest=hooks["scripts/ui/screens/world/world_obituary_screen"].top().onDCDMemorialRequest;
local memorial=memorialRequest.call(memorialHost,{uid=uid,epoch=D.MemorialEpoch});
check(!memorial.PersonalDetails.ExtensionRows[0].Enabled && memorial.PersonalDetails.ExtensionRows[0].Day==20,
    "deceased Training benefit is inactive while its award date remains recorded");
local formerView=D.Store.copy(memorial);formerView.Memorial=false;formerView.Former <- true;formerView.Kind <- "former";
local formerDetails=P.details(frozen,formerView);
check(!formerDetails.ExtensionRows[0].Enabled && formerDetails.ExtensionRows[0].Day==20,
    "departed Training benefit is inactive while its award date remains recorded");
check(D.Extensions.getRows("audit",canonical)[0].Enabled && frozen.Extensions.Providers.audit.Presentations["audit:training"].Enabled,
    "archive display does not rewrite living or frozen saved Training ownership/status");
check(memorial.PersonalDetails.Notes[0].Text=="Remembered in the company." && memorial.PersonalDetails.BestBattle.Kills==7,"frozen notes and best record survive detached archive projection");
check(!("PersonalRecords" in memorial) && !("CurrentUpkeep" in memorial) && memorial.PersonalDetails.Families[0].Value==50,"browser memorial receives clean frozen Details without raw supplement or live upkeep");
foreach(stat in memorial.PersonalDetails.Stats)check(stat.Coverage.find("Frozen")!=null,"frozen statistic discloses final coverage");
memorial.PersonalDetails.Notes[0].Text="Mutated detached memorial";
check(memorialRequest.call(memorialHost,{uid=uid,epoch=D.MemorialEpoch}).PersonalDetails.Notes[0].Text=="Remembered in the company.","detached archived notes cannot be edited by changing the browser object");
check(!screen.onDCDPersonalAction(request("add",canonical.PersonalRecords.NotesRevision,"Dead actor")).Success,"active-only endpoint rejects memorial edits");
check(memorialRequest.call(memorialHost,{uid=uid,epoch=D.MemorialEpoch+1})==null,"stale memorial epoch cannot reveal frozen Details");
local legacyMemorial=D.Store.copy(memorial);legacyMemorial.PersonalRecords <- D.Store.copy(canonical.PersonalRecords);
legacyMemorial.Counters.battles=26;legacyMemorial.Death.Kind="battle";
local legacyDetails=P.details(legacyMemorial,legacyMemorial);
check(legacyDetails.Stats[0].Value==0 && legacyDetails.Stats[0].Coverage.find("Frozen")!=null,
    "current memorial keeps its frozen native arena total");
foreach(family in legacyDetails.Families) {
    check(!("NextID" in family),"frozen progression does not invite a next distinction");
    foreach(rank in family.Ranks)check(rank.Earned,"frozen DTO contains no future rank names, artwork or thresholds");
    if(family.ID=="arena")check(family.Value==0,"current memorial arena family uses its recorded total");
    if(family.ID=="battle_service")check(family.Value==25 && legacyMemorial.Counters.battles==26,
        "fatal participation stays in career totals but is excluded from survival progression");
}
// Generic anchor retention can remove an owned note without changing its edit
// revision. Recover that exact failure without rewriting retention semantics.
local c=brother(103,"Archive fixture");roster.Brothers.push(c);
local cData=D.Characters.get(c),cUID=cData.UID;
local anchorRequest={action="add",entityId=c.id,dossierUID=cUID,epoch=D.CampaignEpoch,revision=0,text="An old retained note."};
local cAdded=screen.onDCDPersonalAction(anchorRequest),cNoteID=cAdded.Dossier.PersonalDetails.Notes[0].ID,cRevision=cAdded.NotesRevision;
for(local i=0;i<D.Store.HistoryLimit+12;i++)D.Store.record(cData,"anchor_fixture",{},20,{importance="anchor"});
check(cData.History.len()==D.Store.HistoryLimit && D.Records.notes(cData).len()==0 && cData.PersonalRecords.NotesRevision==cRevision,
    "all-anchor retention genuinely removes an owned row while preserving generic revision semantics");
local retainedBefore=D.Store.copy(cData);
anchorRequest.action="edit";anchorRequest.noteId <- cNoteID;anchorRequest.revision=cRevision;anchorRequest.text="A stale trimmed-note draft.";
local gone=screen.onDCDPersonalAction(anchorRequest);
check(!gone.Success && gone.Reason=="note_missing" && gone.RefreshRequired && gone.Dossier.UID==cUID
    && gone.Dossier.PersonalDetails.Notes.len()==0 && gone.Dossier.PersonalDetails.NotesRevision==cRevision && same(cData,retainedBefore),
    "missing owned row returns same-revision current notes for review without rebasing or mutating a draft");
anchorRequest.action="delete";anchorRequest.text=null;gone=screen.onDCDPersonalAction(anchorRequest);
check(!gone.Success && gone.Reason=="note_missing" && gone.RefreshRequired && same(cData,retainedBefore),
    "delete of a trimmed owned row also recovers the detached current record harmlessly");
anchorRequest.action="edit";anchorRequest.text="Invalid\nparagraph";gone=screen.onDCDPersonalAction(anchorRequest);
check(!gone.Success && !("Dossier" in gone) && !("RefreshRequired" in gone) && same(cData,retainedBefore),
    "ordinary invalid-text failure does not authorize a projection refresh");
anchorRequest.text="Wrong identity";anchorRequest.dossierUID=D.Characters.uid(b);gone=screen.onDCDPersonalAction(anchorRequest);
check(!gone.Success && !("Dossier" in gone) && !("RefreshRequired" in gone) && same(cData,retainedBefore),
    "missing-note recovery cannot cross a wrong actor UID");
anchorRequest.dossierUID=cUID;anchorRequest.epoch++;gone=screen.onDCDPersonalAction(anchorRequest);
check(!gone.Success && !("Dossier" in gone) && !("RefreshRequired" in gone) && same(cData,retainedBefore),
    "missing-note recovery cannot cross a stale campaign epoch");
anchorRequest.epoch=D.CampaignEpoch;anchorRequest.action="add";anchorRequest.noteId=null;anchorRequest.text="A new note after reviewing the current record.";
local reviewed=screen.onDCDPersonalAction(anchorRequest);
check(reviewed.Success && reviewed.NotesRevision==cRevision+1 && reviewed.NoteID!=cNoteID && reviewed.Dossier.PersonalDetails.Notes.len()==1,
    "only a new explicit action after review writes a note with a fresh identity");
print("PASS "+checks+" personalization bridge checks\n");
