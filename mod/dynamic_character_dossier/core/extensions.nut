// Bounded, owner-scoped extension definitions and plain campaign supplements.
// Public live-handle admission, notifications and UI belong to the API/runtime.
::DynamicCharacterDossier.Extensions <- {
    Version=1, Frozen=false, Providers={}, MilestoneSymbols={},
    MaxProviders=8, MaxMetrics=16, MaxMilestones=16, MaxFamilies=8, MaxPresentations=4, MaxStudents=3,
    MaxRecordStats=2, MaxBonusGroups=2,
    BonusStats=["Bravery","Initiative","MeleeSkill","RangedSkill","MeleeDefense","RangedDefense"],
    NativeMetrics=["battles","kills","victories","retreats","injuries","permanent_injuries","observed_battles","company_retreats","undead_battles","arena_victories","days","permanent","survivals","champions"],
    fail=function(message){throw "Dossier extension: "+message;},
    plain=function(value,keys,message) {
        if(typeof value!="table" || value.getdelegate()!=null)this.fail(message);
        foreach(key,v in value)if(typeof key!="string" || keys.find(key)==null)this.fail(message);
        foreach(key in keys)if(!(key in value))this.fail(message);
        return value;
    },
    text=function(value,limit,label,empty=false) {
        if(typeof value!="string" || value.len()>limit || (!empty && value.len()==0))this.fail("invalid "+label);
        // Squirrel iterates UTF-8 as signed bytes. Test decoded code points so
        // real names/prose are accepted without admitting malformed/control text.
        for(local i=0;i<value.len();i++) {
            local ch=value[i] & 0xff;
            local point=ch,extra=0,minimum=0;
            if(ch>=0xc2 && ch<=0xdf){point=ch & 0x1f;extra=1;minimum=0x80;}
            else if(ch>=0xe0 && ch<=0xef){point=ch & 0x0f;extra=2;minimum=0x800;}
            else if(ch>=0xf0 && ch<=0xf4){point=ch & 0x07;extra=3;minimum=0x10000;}
            else if(ch>=0x80)this.fail("invalid "+label);
            if(i+extra>=value.len())this.fail("invalid "+label);
            for(local j=0;j<extra;j++) {
                local next=value[++i] & 0xff;
                if(next<0x80 || next>0xbf)this.fail("invalid "+label);
                point=(point << 6) | (next & 0x3f);
            }
            if(point<minimum || point>0x10ffff || (point>=0xd800 && point<=0xdfff)
                || point<32 || (point>=0x7f && point<=0x9f) || point==0x2028 || point==0x2029)this.fail("invalid "+label);
        }
        return value;
    },
    owner=function(value) {
        this.text(value,32,"provider");
        if(["dcd","native","core","mod_dynamic_character_dossier"].find(value)!=null)this.fail("reserved provider");
        foreach(ch in value)if(!(ch>=97 && ch<=122) && !(ch>=48 && ch<=57) && ch!=95)this.fail("invalid provider namespace");
        if(value[0]<97 || value[0]>122)this.fail("provider must start with a letter");
        return value;
    },
    id=function(owner,id) {
        this.owner(owner);this.text(id,64,"semantic ID");
        local prefix=owner+":";
        if(id.len()<=prefix.len() || id.slice(0,prefix.len())!=prefix)this.fail("semantic ID belongs to another provider");
        local part=id.slice(prefix.len());
        foreach(ch in part)if(!(ch>=97 && ch<=122) && !(ch>=48 && ch<=57) && ch!=95 && ch!=46)this.fail("invalid semantic ID");
        if(part[0]<97 || part[0]>122 || part[part.len()-1]==46 || part.find("..")!=null)this.fail("invalid semantic ID");
        return id;
    },
    integer=function(value,minimum,maximum,label) {
        if(typeof value!="integer" || value<minimum || value>maximum)this.fail("invalid "+label);
        return value;
    },
    day=function(day) {
        if(day!=null)this.integer(day,1,::DynamicCharacterDossier.Store.Maximum,"observation day");
        return day;
    },
    icon=function(value) {
        this.text(value,160,"icon",true);
        if(value=="")return value;
        if(value.len()<8 || value.slice(0,3)!="ui/" || value.slice(value.len()-4)!=".png"
            || value.find("..")!=null || value.find("\\")!=null || value.find(":")!=null)this.fail("invalid icon path");
        foreach(ch in value)if(!(ch>=65 && ch<=90) && !(ch>=97 && ch<=122) && !(ch>=48 && ch<=57) && [47,46,95,45].find(ch)==null)this.fail("invalid icon path");
        return value;
    },
    startup=function() {if(this.Frozen)this.fail("registration is frozen for this campaign");},
    provider=function(owner,create=false) {
        this.owner(owner);
        if(owner in this.Providers)return this.Providers[owner];
        if(!create)return null;
        if(this.Providers.len()>=this.MaxProviders)this.fail("provider registry is full");
        this.Providers[owner] <- {Metrics={},Families={},Milestones={},Presentations={}};
        return this.Providers[owner];
    },
    available=function(owner) {return this.provider(owner)!=null;},
    duplicate=function(owner,id) {
        if("StoryRewards" in ::DynamicCharacterDossier && id in ::DynamicCharacterDossier.StoryRewards.Definitions)this.fail("story reward ID collision");
        if("Narrative" in ::DynamicCharacterDossier && id in ::DynamicCharacterDossier.Narrative.Definitions)this.fail("story distinction ID collision");
        local p=this.provider(owner);
        if(p!=null)foreach(kind in ["Metrics","Families","Milestones","Presentations"])
            if(id in p[kind])this.fail("semantic ID already registered");
        if(::DynamicCharacterDossier.Milestones.definition(id)!=null)this.fail("milestone ID collision");
    },
    registerMetric=function(owner,id,definition) {
        this.startup();this.id(owner,id);this.duplicate(owner,id);
        this.plain(definition,["Name","Description","Maximum"],"invalid metric definition");
        this.text(definition.Name,80,"metric name");this.text(definition.Description,240,"metric description",true);
        this.integer(definition.Maximum,1,::DynamicCharacterDossier.Store.Maximum,"metric maximum");
        if(this.NativeMetrics.find(id.slice(owner.len()+1))!=null)this.fail("native credited metrics cannot be registered");
        local p=this.provider(owner);if(p!=null && p.Metrics.len()>=this.MaxMetrics)this.fail("metric registry is full");
        p=this.provider(owner,true);p.Metrics[id] <- ::DynamicCharacterDossier.Store.copy(definition);
        return id;
    },
    registerFamily=function(owner,id,definition) {
        this.startup();this.id(owner,id);this.duplicate(owner,id);
        this.plain(definition,["Name"],"invalid family definition");this.text(definition.Name,80,"family name");
        local p=this.provider(owner);if(p!=null && p.Families.len()>=this.MaxFamilies)this.fail("family registry is full");
        p=this.provider(owner,true);p.Families[id] <- ::DynamicCharacterDossier.Store.copy(definition);
        return id;
    },
    validateMilestone=function(owner,id,definition,registered=false) {
        this.id(owner,id);
        local keys=["Name","Description","Flavor","Icon","Metric","Threshold","Family","Rank"];
        if(!registered && typeof definition=="table" && "Bonus" in definition)keys.push("Bonus");
        this.plain(definition,keys,"invalid milestone definition");
        if("Bonus" in definition)this.validateBonus(definition.Bonus);
        this.text(definition.Name,80,"milestone name");this.text(definition.Description,240,"milestone description");
        this.text(definition.Flavor,240,"milestone flavor",true);this.icon(definition.Icon);
        this.id(owner,definition.Metric);this.integer(definition.Threshold,1,::DynamicCharacterDossier.Store.Maximum,"milestone threshold");
        this.integer(definition.Rank,0,16,"milestone rank");
        if(definition.Family==null) {if(definition.Rank!=0)this.fail("standalone milestone rank must be zero");}
        else {this.id(owner,definition.Family);this.integer(definition.Rank,1,16,"milestone rank");}
        if(registered) {
            local p=this.provider(owner);
            if(p==null || !(definition.Metric in p.Metrics))this.fail("milestone metric is not registered");
            if(definition.Threshold>p.Metrics[definition.Metric].Maximum)this.fail("unreachable milestone threshold");
            if(definition.Family!=null && !(definition.Family in p.Families))this.fail("milestone family is not registered");
            foreach(otherID,other in p.Milestones)if(definition.Family!=null && other.Family==definition.Family) {
                if(other.Rank==definition.Rank)this.fail("duplicate family rank");
                if(other.Metric!=definition.Metric)this.fail("family ranks need one metric");
                if((other.Rank<definition.Rank && other.Threshold>=definition.Threshold)
                    || (other.Rank>definition.Rank && other.Threshold<=definition.Threshold))this.fail("family thresholds must increase by rank");
            }
        }
        return definition;
    },
    registerMilestone=function(owner,id,definition) {
        this.startup();this.duplicate(owner,id);this.validateMilestone(owner,id,definition,true);
        local p=this.provider(owner);if(p.Milestones.len()>=this.MaxMilestones)this.fail("milestone registry is full");
        local saved=::DynamicCharacterDossier.Store.copy(definition);
        // Native milestone evaluation must never index foreign Counters. The
        // extension evaluator is the only threshold provider for these IDs.
        local canonical={id=id,name=saved.Name,description=saved.Description,flavor=saved.Flavor,icon=saved.Icon,
            metric=null,threshold=saved.Threshold,family="honor",category="story",rarity="uncommon",tags=[],
            className="Distinction",progression=saved.Family,rank=saved.Rank,extensionOwner=owner};
        p.Milestones[id] <- saved;::DynamicCharacterDossier.Milestones.Catalogue.push(canonical);
        return id;
    },
    registerMilestoneSymbol=function(owner,id,options) {
        this.startup();this.id(owner,id);
        this.plain(options,["Tier","Inset"],"invalid milestone symbol");
        this.integer(options.Inset,0,25,"milestone symbol inset");
        local D=::DynamicCharacterDossier,p=this.provider(owner),story=null,icon=null,tier=null;
        if("Narrative" in D && id in D.Narrative.Definitions)story=D.Narrative.Definitions[id];
        if(story!=null && story.Owner==owner) {icon=story.Definition.Icon;tier=story.Definition.Tier;}
        else if(p!=null && id in p.Milestones) {icon=p.Milestones[id].Icon;tier=D.Milestones.tier(id);}
        if(icon==null || icon=="" || options.Tier!=tier || ["Common","Notable","Renowned","Legendary","Mythical"].find(tier)==null)
            this.fail("milestone symbol needs an owned icon and matching tier");
        if(id in this.MilestoneSymbols)this.fail("milestone symbol already registered");
        this.MilestoneSymbols[id] <- {Owner=owner,Icon=icon,Tier=tier,Inset=options.Inset};
        return id;
    },
    applyMilestoneSymbol=function(row,owner) {
        if(!(row.ID in this.MilestoneSymbols) || !this.available(owner))return;
        local art=this.MilestoneSymbols[row.ID];
        if(art.Owner!=owner || art.Icon!=row.Icon || art.Tier!=row.Tier)return;
        row.IconFrame <- "ui/milestones/dcd_tier/"+art.Tier.tolower()+".png";
        row.IconInset <- art.Inset;
    },
    validateBonus=function(bonus) {
        this.plain(bonus,["Passive","Active"],"invalid milestone bonus");
        local count=0;
        foreach(kind in ["Passive","Active"]) {
            local stats=bonus[kind],maximum=kind=="Passive" ? 3 : 5;
            if(typeof stats!="table" || stats.getdelegate()!=null || stats.len()>3)this.fail("invalid milestone bonus stats");
            foreach(stat,value in stats) {
                if(this.BonusStats.find(stat)==null)this.fail("unsupported milestone bonus stat");
                this.integer(value,1,maximum,"milestone bonus value");
                count++;
            }
        }
        if(count==0)this.fail("empty milestone bonus");
    },
    compileMilestoneBonus=function(id,name,group,rank,bonus) {
        if(bonus!=null)this.validateBonus(bonus);
        local D=::DynamicCharacterDossier,reward={ID=id,Name=name,Group=group,Rank=rank,Passive=[],Active=[]};
        foreach(kind in ["Passive","Active"]) {
            local words=[];
            if(bonus!=null)foreach(stat in this.BonusStats)if(stat in bonus[kind]) {
                local value=bonus[kind][stat];
                reward[kind].push({Stat=stat,Value=value,Condition="always",Phase="general"});
                words.push("+"+value+" "+D.Distinctions.StatLabels[stat]);
            }
            local text="";foreach(i,word in words)text+=(i==0 ? "" : ", ")+word;
            reward[kind+"Text"] <- text=="" ? "None." : text+".";
        }
        return reward;
    },
    registerMilestoneBonus=function(owner,id,bonus) {
        this.startup();this.id(owner,id);this.validateBonus(bonus);
        local p=this.provider(owner),D=::DynamicCharacterDossier;
        if(p==null || !(id in p.Milestones))this.fail("milestone is not registered");
        local mark=p.Milestones[id];if("Bonus" in mark)this.fail("milestone bonus already registered");
        local group=mark.Family==null ? id : mark.Family,groups={};
        foreach(other,row in p.Milestones)if("Bonus" in row)groups[row.Family==null ? other : row.Family] <- true;
        if(!(group in groups) && groups.len()>=this.MaxBonusGroups)this.fail("milestone bonus groups are full");
        local reward=this.compileMilestoneBonus(id,mark.Name,group,mark.Rank,bonus);
        reward.Provider <- owner;
        if(!("BonusDefinitions" in p))p.BonusDefinitions <- {};
        mark.Bonus <- D.Store.copy(bonus);p.BonusDefinitions[id] <- reward;
        return id;
    },
    activeBonusDefinition=function(id) {
        local separator=id.find(":");if(separator==null)return null;
        local owner=id.slice(0,separator);
        if(!(owner in this.Providers))return null;
        local p=this.Providers[owner];
        return "BonusDefinitions" in p && id in p.BonusDefinitions ? p.BonusDefinitions[id] : null;
    },
    earnedBonus=function(data,id) {
        local separator=id.find(":");if(separator==null || !("Extensions" in data))return null;
        local owner=id.slice(0,separator),providers=data.Extensions.Providers;
        if(!(owner in providers) || !(id in providers[owner].MilestoneFallbacks))return null;
        local earned=providers[owner].MilestoneFallbacks[id];
        return "Bonus" in earned ? earned : null;
    },
    qualifiedBonus=function(data,id) {
        local reward=this.activeBonusDefinition(id),earned=this.earnedBonus(data,id);
        if(reward==null || earned==null)return false;
        local p=this.Providers[reward.Provider],current=p.Milestones[id];
        if(earned.Metric!=current.Metric || earned.Threshold!=current.Threshold
            || earned.Family!=current.Family || earned.Rank!=current.Rank)return false;
        foreach(kind in ["Passive","Active"]) {
            if(earned.Bonus[kind].len()!=current.Bonus[kind].len())return false;
            foreach(stat,value in earned.Bonus[kind])if(!(stat in current.Bonus[kind]) || current.Bonus[kind][stat]!=value)return false;
        }
        return true;
    },
    awardedBonusIDs=function(data) {
        local ids=[];
        if("Extensions" in data)foreach(owner,state in data.Extensions.Providers) {
            if(!(owner in this.Providers))continue;
            local highest={};
            // A higher descriptive rank still replaces its lower family rank.
            foreach(id,earned in state.MilestoneFallbacks)if(id in data.Milestones) {
                local group=earned.Family==null ? id : earned.Family;
                if(!(group in highest) || highest[group].Rank<earned.Rank)highest[group] <- {ID=id,Rank=earned.Rank};
            }
            foreach(group,rank in highest)if(this.qualifiedBonus(data,rank.ID))ids.push(rank.ID);
        }
        ids.sort();return ids;
    },
    registerRecordStat=function(owner,id) {
        this.startup();this.id(owner,id);
        local p=this.provider(owner);
        if(p==null || !(id in p.Metrics))this.fail("metric is not registered");
        if(!("RecordStats" in p))p.RecordStats <- {};
        if(id in p.RecordStats || p.RecordStats.len()>=this.MaxRecordStats)this.fail("record stat slots are full or already registered");
        p.RecordStats[id] <- true;return id;
    },
    recordStats=function(data) {
        local rows=[];
        if(!("Extensions" in data))return rows;
        foreach(owner,state in data.Extensions.Providers)if(owner in this.Providers) {
            local p=this.Providers[owner];if(!("RecordStats" in p))continue;
            foreach(id,registered in p.RecordStats)if(id in state.Metrics && id in p.Metrics) {
                local metric=p.Metrics[id];
                rows.push({ID=id,Provider=owner,Name=metric.Name,Value=state.Metrics[id],Coverage=metric.Description});
            }
        }
        rows.sort(function(a,b){return a.ID<b.ID ? -1 : a.ID>b.ID ? 1 : 0;});return rows;
    },
    registerPresentation=function(owner,id,kind) {
        this.startup();this.id(owner,id);this.duplicate(owner,id);
        if(typeof kind!="string" || ["training","text"].find(kind)==null)this.fail("unsupported presentation kind");
        local p=this.provider(owner);if(p!=null && p.Presentations.len()>=this.MaxPresentations)this.fail("presentation registry is full");
        p=this.provider(owner,true);p.Presentations[id] <- kind;return id;
    },
    freeze=function() {this.Frozen=true;return true;},
    validateRow=function(row) {
        this.plain(row,["Kind","Title","Text","Icon","Day","Enabled"],"invalid presentation row");
        if(typeof row.Kind!="string" || ["training","text"].find(row.Kind)==null)this.fail("unsupported saved presentation kind");
        this.text(row.Title,80,"presentation title");this.text(row.Text,240,"presentation text");this.icon(row.Icon);this.day(row.Day);
        if(typeof row.Enabled!="bool")this.fail("invalid presentation enabled flag");
        return row;
    },
    validateSaved=function(data) {
        if(!("Extensions" in data))return data;
        local s=data.Extensions,S=::DynamicCharacterDossier.Store;
        this.plain(s,["Version","Providers","Students"],"invalid saved extension envelope");
        if(typeof s.Version!="integer" || s.Version!=this.Version)this.fail("unsupported saved extension version");
        if(typeof s.Providers!="table" || s.Providers.getdelegate()!=null || s.Providers.len()>this.MaxProviders)this.fail("invalid saved provider owners");
        foreach(owner,p in s.Providers) {
            this.owner(owner);this.plain(p,["Metrics","MilestoneFallbacks","Presentations"],"invalid saved provider state");
            foreach(kind in ["Metrics","MilestoneFallbacks","Presentations"]) {
                local maximum=kind=="Metrics" ? this.MaxMetrics : kind=="MilestoneFallbacks" ? this.MaxMilestones : this.MaxPresentations;
                if(typeof p[kind]!="table" || p[kind].getdelegate()!=null || p[kind].len()>maximum)this.fail("invalid saved provider capacity");
            }
            local registered=this.provider(owner);
            foreach(id,value in p.Metrics) {
                this.id(owner,id);this.integer(value,0,S.Maximum,"saved metric");
                if(this.NativeMetrics.find(id.slice(owner.len()+1))!=null)this.fail("native metric cannot appear in provider storage");
                if(id in p.MilestoneFallbacks || id in p.Presentations)this.fail("saved semantic ID collision");
                if(registered!=null && id in registered.Metrics && value>registered.Metrics[id].Maximum)this.fail("saved metric exceeds registered maximum");
            }
            foreach(id,definition in p.MilestoneFallbacks) {
                this.validateMilestone(owner,id,definition);
                if(definition.Family!=null)foreach(otherID,other in p.MilestoneFallbacks)if(otherID!=id && "Family" in other && other.Family==definition.Family) {
                    if(!("Rank" in other) || !("Metric" in other) || !("Threshold" in other))this.fail("invalid saved family progression");
                    if(other.Rank==definition.Rank || other.Metric!=definition.Metric
                        || (other.Rank<definition.Rank && other.Threshold>=definition.Threshold)
                        || (other.Rank>definition.Rank && other.Threshold<=definition.Threshold))this.fail("inconsistent saved family progression");
                }
                if(!(id in data.Milestones) || !(id in data.MilestoneDetails))this.fail("fallback milestone is not owned");
                if(id in p.Presentations || !(definition.Metric in p.Metrics) || p.Metrics[definition.Metric]<definition.Threshold)this.fail("fallback qualification is not recorded");
                local detail=data.MilestoneDetails[id];
                if(typeof detail!="table" || !("source" in detail) || detail.source!=owner || !("Data" in detail)
                    || typeof detail.Data!="table" || !("metric" in detail.Data) || detail.Data.metric!=definition.Metric
                    || !("value" in detail.Data) || typeof detail.Data.value!="integer"
                    || detail.Data.value<definition.Threshold || detail.Data.value>p.Metrics[definition.Metric])
                    this.fail("fallback ownership evidence is inconsistent");
            }
            foreach(id,row in p.Presentations) {this.id(owner,id);this.validateRow(row);}
        }
        // Namespaced owned trophies are admitted only through their provider's
        // threshold transaction. Their fallback is required even when that
        // provider is absent, so an owned record cannot become unreadable.
        foreach(id,day in data.Milestones)if(typeof id=="string" && id.find(":")!=null) {
            local owner=id.slice(0,id.find(":"));this.id(owner,id);
            if(!(owner in s.Providers) || !(id in s.Providers[owner].MilestoneFallbacks))
                this.fail("owned foreign milestone is missing its fallback");
        }
        if(typeof s.Students!="table" || s.Students.getdelegate()!=null || s.Students.len()>this.MaxStudents)this.fail("invalid saved distinct students");
        foreach(id,known in s.Students) {
            if(typeof id!="string" || id.len()==0 || id.len()>10 || id[0]==48 || typeof known!="bool" || !known)this.fail("invalid saved student UID");
            foreach(ch in id)if(ch<48 || ch>57)this.fail("invalid saved student UID");
            local uid=id.tointeger();this.integer(uid,1,S.Maximum,"saved student UID");
            if(uid.tostring()!=id || ("UID" in data && uid==data.UID))this.fail("invalid saved student UID");
        }
        return data;
    },
    ensure=function(data) {
        this.validateSaved(data);
        if(!("Extensions" in data))data.Extensions <- {Version=this.Version,Providers={},Students={}};
        return data.Extensions;
    },
    state=function(owner,data,create=false) {
        this.owner(owner);this.validateSaved(data);
        if("Extensions" in data && owner in data.Extensions.Providers)return data.Extensions.Providers[owner];
        if(!create)return null;
        local s=this.ensure(data);if(s.Providers.len()>=this.MaxProviders)this.fail("saved provider owners are full");
        s.Providers[owner] <- {Metrics={},MilestoneFallbacks={},Presentations={}};return s.Providers[owner];
    },
    getCounter=function(owner,data,id) {
        this.id(owner,id);local p=this.state(owner,data);
        return p!=null && id in p.Metrics ? p.Metrics[id] : 0;
    },
    requireRuntime=function(owner) {
        if(!this.Frozen)this.fail("updates require a settled frozen registry");
        local p=this.provider(owner);if(p==null)this.fail("provider is unavailable");return p;
    },
    commit=function(data,trial) {
        foreach(key in ["Extensions","Milestones","MilestoneDetails","History","Counts"])data[key] <- trial[key];
    },
    increment=function(owner,data,id,amount=1,day=null) {
        this.id(owner,id);local p=this.requireRuntime(owner),S=::DynamicCharacterDossier.Store;
        if(!(id in p.Metrics))this.fail("metric is not registered");
        this.integer(amount,0,S.Maximum,"metric increment");this.day(day);this.validateSaved(data);
        local current=this.getCounter(owner,data,id),maximum=p.Metrics[id].Maximum;
        if(current>maximum || amount>maximum-current)this.fail("metric maximum would be exceeded");
        if(amount==0)return {Changed=false,Value=current,Awards=[]};
        local trial=S.copy(data),state=this.state(owner,trial,true),awards=[];
        if(!(id in state.Metrics) && state.Metrics.len()>=this.MaxMetrics)this.fail("saved metrics are full");
        state.Metrics[id] <- current+amount;
        foreach(milestone,definition in p.Milestones)if(definition.Metric==id && current+amount>=definition.Threshold
            && !(milestone in trial.Milestones)) {
            if(state.MilestoneFallbacks.len()>=this.MaxMilestones)this.fail("saved milestone fallbacks are full");
            if(::DynamicCharacterDossier.Milestones.award(trial,milestone,day,owner,{metric=id,value=current+amount})) {
                state.MilestoneFallbacks[milestone] <- S.copy(definition);awards.push(milestone);
            }
        }
        this.validateSaved(trial);this.commit(data,trial);
        return {Changed=true,Value=current+amount,Awards=awards};
    },
    definition=function(owner,data,id) {
        this.id(owner,id);local p=this.provider(owner);
        if(p!=null && id in p.Milestones)return ::DynamicCharacterDossier.Store.copy(p.Milestones[id]);
        local s=this.state(owner,data);
        return s!=null && id in s.MilestoneFallbacks ? ::DynamicCharacterDossier.Store.copy(s.MilestoneFallbacks[id]) : null;
    },
    getProgress=function(owner,data,id) {
        local definition=this.definition(owner,data,id);if(definition==null)return null;
        local value=this.getCounter(owner,data,definition.Metric),earned=id in data.Milestones;
        return {Owner=owner,ID=id,Value=value,Required=definition.Threshold,Remaining=earned || value>=definition.Threshold ? 0 : definition.Threshold-value,
            Earned=earned,Eligible=earned || value>=definition.Threshold,Day=earned ? data.Milestones[id] : null,
            Available=owner in this.Providers && id in this.Providers[owner].Milestones};
    },
    getFacts=function(owner,data) {
        this.owner(owner);local s=this.state(owner,data),S=::DynamicCharacterDossier.Store,result={Owner=owner,Available=this.available(owner),Metrics={},Milestones=[]};
        if(s==null)return result;
        result.Metrics=S.copy(s.Metrics);
        foreach(id,definition in s.MilestoneFallbacks) {
            local available=owner in this.Providers && id in this.Providers[owner].Milestones;
            result.Milestones.push({ID=id,Name=definition.Name,Description=definition.Description,Icon=available ? definition.Icon : "",
                Family=definition.Family,Rank=definition.Rank,Day=data.Milestones[id],Available=available});
        }
        return result;
    },
    setPresentation=function(owner,data,id,row) {
        this.id(owner,id);local p=this.requireRuntime(owner);
        if(!(id in p.Presentations))this.fail("presentation is not registered");
        this.plain(row,["Title","Text","Icon","Day","Enabled"],"invalid presentation input");
        local saved=::DynamicCharacterDossier.Store.copy(row);saved.Kind <- p.Presentations[id];this.validateRow(saved);
        this.validateSaved(data);local trial=::DynamicCharacterDossier.Store.copy(data),s=this.state(owner,trial,true);
        if(!(id in s.Presentations) && s.Presentations.len()>=this.MaxPresentations)this.fail("saved presentations are full");
        s.Presentations[id] <- saved;this.validateSaved(trial);data.Extensions <- trial.Extensions;
        return true;
    },
    getRows=function(owner,data) {
        this.owner(owner);local s=this.state(owner,data),result=[];if(s==null)return result;
        local p=this.provider(owner);
        foreach(id,row in s.Presentations) {
            local copy=::DynamicCharacterDossier.Store.copy(row);copy.ID <- id;copy.Owner <- owner;
            copy.Available <- p!=null && id in p.Presentations && p.Presentations[id]==row.Kind;
            copy.Enabled=copy.Enabled && copy.Available;
            if(!copy.Available)copy.Icon="";
            result.push(copy);
        }
        return result;
    },
    recordTeaching=function(teacher,student,day,source="observed") {
        local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones;
        if(!this.Frozen)this.fail("teaching requires a settled frozen registry");
        this.integer(teacher.UID,1,S.Maximum,"teacher UID");this.integer(student.UID,1,S.Maximum,"student UID");
        if(teacher==student || teacher.UID==student.UID)this.fail("teacher and student must be distinct");
        this.integer(day,1,S.Maximum,"lesson day");this.text(source,64,"lesson source");
        S.validateSaved(teacher,teacher.UID);S.validateSaved(student,student.UID);this.validateSaved(teacher);this.validateSaved(student);
        local taught=S.copy(teacher),learned=S.copy(student),state=this.ensure(taught),key=student.UID.tostring();this.ensure(learned);
        local fresh=!(key in state.Students) && state.Students.len()<this.MaxStudents;
        if(fresh)state.Students[key] <- true;
        local teacherAwarded=M.award(taught,"teacher",day,source,{studentUID=student.UID},false);
        local studentAwarded=M.award(learned,"learned_on_road",day,source,{teacherUID=teacher.UID},false),mentorAwarded=false;
        if(state.Students.len()>=this.MaxStudents)mentorAwarded=M.award(taught,"camp_mentor",day,source,{students=this.MaxStudents},false);
        this.validateSaved(taught);this.validateSaved(learned);
        this.commit(teacher,taught);this.commit(student,learned);
        return {Changed=fresh || teacherAwarded || studentAwarded || mentorAwarded,Count=state.Students.len(),
            TeacherAwarded=teacherAwarded,StudentAwarded=studentAwarded,MentorAwarded=mentorAwarded};
    }
};
