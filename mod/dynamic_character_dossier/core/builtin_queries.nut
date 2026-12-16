// API1 thin reads: no presentation, Chronicle copying, reward grants or callbacks.
::DynamicCharacterDossier.BuiltinQueries <- {
    TurningPointTitles={recruited="Joined the company",first_kill="First blood",first_observed_kill="First recorded kill",
        permanent_injury="A lasting wound",struck_down_survived="Returned from the brink",recovery_again="Returned once more",
        name_changed="A new name",vanilla_event="A camp memory",champion_kill="Champion slain",legendary_deed="A legendary deed",
        narrative_event="A story remembered",death="His final chapter"},
    teachingCount=function(data,id) {
        local D=::DynamicCharacterDossier;
        if(id=="teacher" || id=="camp_mentor") {
            if(!("Extensions" in D) || !("Extensions" in data))throw "Canonical teaching data is unavailable; start a new campaign";
            D.Extensions.validateSaved(data);return data.Extensions.Students.len();
        }
        local total=D.VanillaMemories.roleCount(data,id=="trade_remembered" ? "crafter" : "learner");
        if(id=="learned_on_road" && total==0 && id in data.MilestoneDetails
            && this.attestedLesson(data,id,data.MilestoneDetails[id]))total=1;
        return total;
    },
    observedDetail=function(data,id,detail) {
        if(detail==null || detail.day==null)return false;
        if(detail.source=="observed")return true;
        return this.attestedLesson(data,id,detail);
    },
    attestedLesson=function(data,id,detail) {
        if(detail==null || detail.day==null || ["teacher","learned_on_road","camp_mentor"].find(id)==null
            || !("Extensions" in data))return false;
        // Canonical attested lessons preserve native/provider provenance. The
        // source prefix alone cannot turn an explicit award into observation.
        local separator=detail.source.find(":");
        if(detail.source!="observed" && (separator==null || separator==0))return false;
        if("Extensions" in ::DynamicCharacterDossier)::DynamicCharacterDossier.Extensions.validateSaved(data);
        local fields=detail.Data;
        if(id=="camp_mentor")return "students" in fields && fields.students==3 && data.Extensions.Students.len()==3;
        local key=id=="teacher" ? "studentUID" : "teacherUID";
        if(!(key in fields) || typeof fields[key]!="integer" || fields[key]<1
            || fields[key]>::DynamicCharacterDossier.Store.Maximum || fields[key]==data.UID)return false;
        return id=="learned_on_road" || fields[key].tostring() in data.Extensions.Students;
    },
    teachingTrackingDay=function(data,id) {
        if((id=="teacher" || id=="camp_mentor") && "Extensions" in data)
            return "TrackingDay" in data ? data.TrackingDay : null;
        return "VanillaMemories" in data ? data.VanillaMemories.TrackingDay : null;
    },
    eligibility=function(data,id) {
        local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones;
        if(typeof id!="string")throw "Built-in eligibility ID must be a string";
        local result={ID=id,Eligible=false,Value=0,Required=1,Day=null,Observed=false,Source="unrecorded",
            TrackingDay="TrackingDay" in data ? data.TrackingDay : null,Data={}};
        if(id=="first_lifetime_kill") {
            local first="FirstKill" in data ? data.FirstKill : null;
            if(first!=null && "first_lifetime" in first && first.first_lifetime) {
                result.Eligible=true;result.Value=1;result.Day="day" in first ? first.day : null;
                result.Observed=result.Day!=null;result.Source=result.Observed ? "observed" : "unknown";
                result.Data={enemy=first.enemy};
            }
            return result;
        }
        if(id=="company_retreats") {
            result.Value="company_retreats" in data.Counters ? data.Counters.company_retreats : 0;
            result.Required=M.definition("mark_of_flight").threshold;
            result.Eligible=result.Value>=result.Required;result.Source="observed";
            if("mark_of_flight" in data.MilestoneDetails) {
                local detail=data.MilestoneDetails.mark_of_flight;
                if(detail.source=="observed") {result.Day=detail.day;result.Observed=result.Day!=null;}
            }
            return result;
        }
        if(["champions_bane","veteran","leviathans_bane","teacher","trade_remembered","learned_on_road","camp_mentor"].find(id)==null)
            throw "Unknown built-in eligibility ID";
        result.Eligible=M.has(data,id);result.Value=result.Eligible ? 1 : 0;
        if(id=="veteran") {result.Value=data.Counters.battles;result.Required=M.definition(id).threshold;}
        if(id=="camp_mentor")result.Required=3;
        if(id in data.MilestoneDetails && result.Eligible) {
            local detail=data.MilestoneDetails[id];result.Day=detail.day;result.Source=detail.source;
            result.Observed=this.observedDetail(data,id,detail);result.Data=S.copy(detail.Data);
        }
        if(["teacher","trade_remembered","learned_on_road","camp_mentor"].find(id)!=null) {
            local total=this.teachingCount(data,id);
            result.Value=result.Eligible && total==0 ? null : total;
            result.TrackingDay=this.teachingTrackingDay(data,id);
        }
        return result;
    },
    progress=function(data,days,id) {
        if(typeof id!="string")throw "Built-in progress ID must be a string";
        local D=::DynamicCharacterDossier,M=D.Milestones,def=M.definition(id);
        local families=[];foreach(family in M.Families)families.push(family.ID);
        if(def==null && families.find(id)==null)throw "Unknown built-in progress ID";
        if(def==null) {
            local definitions=[];
            foreach(candidate in M.Catalogue) {
                local rank=M.progression(candidate);
                if(rank!=null && rank.family==id)definitions.push(candidate);
            }
            if("ConfiguredRanks" in M && id in M.ConfiguredRanks)
                definitions.sort(function(a,b){return M.progression(a).rank-M.progression(b).rank;});
            foreach(candidate in definitions)if(!M.has(data,candidate.id)){def=candidate;break;}
            if(def==null && definitions.len()>0)def=definitions.top();
        }
        if(def==null)return null;
        local earned=M.has(data,def.id),role=null;
        if(["teacher","trade_remembered","learned_on_road","camp_mentor"].find(def.id)!=null)
            role=def.id=="teacher" || def.id=="camp_mentor" ? "teacher" : def.id=="trade_remembered" ? "crafter" : "learner";
        // Undiscovered standalone encounters have no public progress projection.
        if(def.metric==null && role==null && !earned)return null;
        local value=role!=null ? this.teachingCount(data,def.id) : def.metric!=null ? M.value(data,def,days) : earned ? 1 : 0;
        if(role!=null && earned && value==0)value=null; // Explicit awards are not observed lesson/craft counts.
        local required=def.id=="camp_mentor" ? 3 : role!=null || def.metric==null ? 1 : def.threshold;
        local detail=earned && def.id in data.MilestoneDetails ? data.MilestoneDetails[def.id] : null;
        return {ID=id,MilestoneID=def.id,Eligible=earned,Earned=earned,Value=value,Required=required,
            Remaining=earned ? 0 : value<required ? required-value : 0,NextID=earned ? null : def.id,
            Day=detail!=null ? detail.day : null,Observed=this.observedDetail(data,def.id,detail),
            Source=detail!=null ? detail.source : role!=null && !("VanillaMemories" in data) && !("Extensions" in data) ? "unrecorded" : def.metric=="kills" || def.metric=="battles" || def.metric=="arena_victories" || def.metric=="days" ? "native_lifetime" : "observed",
            TrackingDay=role!=null ? this.teachingTrackingDay(data,def.id) : "TrackingDay" in data ? data.TrackingDay : null,
            Data=detail!=null ? D.Store.copy(detail.Data) : {}};
    },
    turningPoints=function(view) {
        local result=[],kinds=["recruited","first_kill","first_observed_kill","permanent_injury","struck_down_survived","recovery_again","name_changed","vanilla_event","champion_kill","legendary_deed","death"];
        local D=::DynamicCharacterDossier,personal="Retirement" in D ? D.Retirement.personalMemory(view):null;
        for(local i=view.History.len()-1;i>=0 && result.len()<5;i--) {
            local entry=view.History[i],meaningful=kinds.find(entry.Type)!=null;
            if(entry.Type=="battle_episode")meaningful=("recovered" in entry.Data && entry.Data.recovered==true)
                || ("injury" in entry.Data && typeof entry.Data.injury=="string" && entry.Data.injury.len()>0)
                || ("champion" in entry.Data && typeof entry.Data.champion=="string" && entry.Data.champion.len()>0);
            if(entry.Type=="narrative_event")meaningful="Importance" in entry && entry.Importance==::DynamicCharacterDossier.Store.Importance.anchor;
            if(entry.Type=="narrative_outcome" && personal!=null && entry.Day==personal.Day) {
                local proof=entry.Data;
                meaningful="event" in proof && "choice" in proof && "instance" in proof
                    && proof.event==personal.Event && proof.choice==personal.Choice && proof.instance==personal.Instance;
            }
            if(!meaningful)continue;
            local fallback=entry.Type in this.TurningPointTitles ? this.TurningPointTitles[entry.Type] : "Career turning point";
            if(entry.Type=="battle_episode") {
                local recovered="recovered" in entry.Data && entry.Data.recovered==true;
                local wounded="injury" in entry.Data && typeof entry.Data.injury=="string" && entry.Data.injury.len()>0;
                fallback=recovered && wounded ? "Wounded, but returned" : recovered ? "Returned from the brink" : wounded ? "A lasting wound" : "Champion slain";
            }
            local title="title" in entry.Data && typeof entry.Data.title=="string" && entry.Data.title.len()>0 ? entry.Data.title
                : "Title" in entry && typeof entry.Title=="string" && entry.Title.len()>0 ? entry.Title : fallback;
            local text="Text" in entry && typeof entry.Text=="string" ? entry.Text : "text" in entry.Data && typeof entry.Data.text=="string" ? entry.Data.text : "";
            result.push({ID="history:"+i,HistoryIndex=i,Day=entry.Day,Kind=entry.Type,
                Title=title,Text=text});
        }
        if("Departure" in view) {
            if(result.len()==5)result.pop();
            result.insert(0,{ID="departure",HistoryIndex=null,Day=view.Departure.Day,Kind="departure",Title="Left the company",
                Text="Reason" in view.Departure ? view.Departure.Reason : ""});
        }
        return result;
    }
};
