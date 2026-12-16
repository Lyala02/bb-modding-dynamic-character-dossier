// A fixed achievement catalogue. Gameplay rewards are owned separately by
// core/distinctions; public achievement IDs and descriptive queries stay stable.
::DynamicCharacterDossier.Milestones <- {
    // One tier controls both the displayed classification and the shared frame.
    // Historical family/rarity fields remain descriptive API metadata.
    Tiers = {
        blooded="Common",first_blood="Common",scarred_once="Common",mark_of_flight="Common",company_hand="Common",first_bout="Common",
        veteran="Notable",old_guard="Notable",killer="Notable",survivor="Notable",arena_blooded="Notable",teacher="Notable",trade_remembered="Notable",learned_on_road="Notable",war_worn="Notable",
        seasoned_killer="Renowned",champions_bane="Renowned",iron_remains="Renowned",twice_born="Renowned",orcslayer="Renowned",grave_walker="Renowned",beast_hunter="Renowned",camp_mentor="Renowned",seasoned="Renowned",company_pillar="Renowned",arena_contender="Renowned",
        battle_hardened_100="Legendary",company_relic="Legendary",deaths_companion="Legendary",arena_champion="Legendary",champion_hunter="Legendary",
        arena_legend="Mythical",leviathans_bane="Mythical",the_unbroken_line="Mythical",lorebreaker="Mythical",winters_bane="Mythical"
    },
    tier = function(id) {return id in this.Tiers ? this.Tiers[id] : "Notable";},
    classification = function(id) {return this.tier(id)+" Distinction";},
    decorate = function(def) {
        if(!(def.id in this.Tiers))return def;
        def.className <- this.classification(def.id);
        def.tier <- this.tier(def.id);
        def.icon = "ui/milestones/dcd_0614/"+def.id+".png";
        return def;
    },
    Catalogue = [
        {id="veteran",name="Veteran",description="Survived 25 battles",flavor="He has seen enough fighting to no longer mistake courage for ignorance.",family="honor",category="service",rarity="uncommon",tags=["combat","experience","discipline"],icon="ui/milestones/dcd/veteran.png",metric="battles",threshold=25},
        {id="old_guard",name="Old Guard",description="Served 100 days with the company",flavor="He remained when many others would have gone.",family="honor",category="service",rarity="uncommon",tags=["service","loyalty","company"],icon="ui/milestones/dcd/old_guard.png",metric="days",threshold=100},
        {id="blooded",name="Blooded",description="Survived a first battle with the company",flavor="He lived through his first battle beside the company.",family="honor",category="combat",rarity="common",tags=["combat","early-career","confidence"],icon="ui/milestones/dcd/blooded.png",metric="battles",threshold=1},
        {id="first_blood",name="First Blood",description="Claimed a first kill",flavor="Every sellsword remembers the first life he took.",family="honor",category="combat",rarity="common",tags=["kill","combat","violence","early-career"],icon="ui/milestones/dcd/first_blood.png",metric="kills",threshold=1},
        {id="killer",name="Killer's Mark",description="Claimed 50 kills",flavor="His tally has grown too long to remember by face.",family="honor",category="combat",rarity="uncommon",tags=["kill","combat","violence","reputation"],icon="ui/milestones/dcd/killers_mark.png",metric="kills",threshold=50},
        {id="seasoned_killer",name="Reaper",description="Claimed 100 kills",flavor="Too many dead now follow in his wake.",family="honor",category="combat",rarity="rare",tags=["kill","combat","death","occult-candidate"],icon="ui/milestones/dcd/reaper.png",metric="kills",threshold=100},
        {id="champions_bane",name="Champion's Bane",description="Killed an enemy champion",flavor="He felled a foe whose death is remembered by name.",family="honor",category="combat",rarity="rare",tags=["champion","enemy","combat","reputation"],icon="ui/milestones/dcd/champions_bane.png",metric=null,threshold=0},
        {id="scarred_once",name="Scarred",description="Suffered a permanent injury",flavor="The world has written itself onto his flesh.",family="mark",category="survival",rarity="common",tags=["injury","trauma","body","survival"],icon="ui/milestones/dcd/scarred.png",metric="permanent",threshold=1},
        {id="iron_remains",name="Iron Remains",description="Suffered three distinct permanent injuries",flavor="What remains is not untouched, only unremoved.",family="mark",category="survival",rarity="rare",tags=["injury","body","endurance","survival"],icon="ui/milestones/dcd/iron_remains.png",metric="permanent",threshold=3},
        {id="survivor",name="Death-Dodger",description="Was struck down and lived to return",flavor="He has already looked over the edge once.",family="mark",category="survival",rarity="uncommon",tags=["near-death","survival","fate"],icon="ui/milestones/dcd/death_dodger.png",metric="survivals",threshold=1},
        {id="twice_born",name="Twice-Born",description="Returned from being struck down in three battles",flavor="Some men survive by luck. Others refuse the grave out of habit.",family="mark",category="survival",rarity="rare",tags=["near-death","survival","fate","occult-candidate"],icon="ui/milestones/dcd/twice_born.png",metric="survivals",threshold=3},
        {id="orcslayer",name="Orcslayer",description="Killed an Orc Warrior, Berserker or Warlord",flavor="He has broken one of the green tide's true killers.",family="honor",category="enemy",rarity="rare",tags=["orc","enemy","combat","reputation"],icon="ui/milestones/dcd/orcslayer.png",metric=null,threshold=0},
        {id="grave_walker",name="Grave-Walker",description="Fought in ten battles against predominantly undead foes",flavor="He has marched where the dead do not stay buried.",family="mark",category="enemy",rarity="rare",tags=["undead","enemy","death","occult-candidate"],icon="ui/milestones/dcd/grave_walker.png",metric="undead_battles",threshold=10},
        {id="beast_hunter",name="Beast Hunter",description="Killed an Unhold, adult Schrat or Lindwurm",flavor="He has brought down something that should have remained a story.",family="honor",category="enemy",rarity="uncommon",tags=["beast","enemy","hunt","reputation"],icon="ui/milestones/dcd/beast_hunter.png",metric=null,threshold=0},
        {id="mark_of_flight",name="Mark of Flight",description="Retreated with the company from three battles",flavor="He has lived through days better forgotten and done what was needed to leave them alive.",family="mark",category="story",rarity="uncommon",tags=["retreat","survival","trauma","company"],icon="ui/milestones/dcd/mark_of_flight.png",metric="company_retreats",threshold=3}
    ],
    // Current earned-rank families.
    Progressions = {
        veteran={className="Notable Distinction",family="battle_service",rank=1},
        old_guard={className="Notable Distinction",family="company_service",rank=2},
        first_blood={className="Common Distinction",family="kills",rank=1},
        killer={className="Notable Distinction",family="kills",rank=2},
        seasoned_killer={className="Renowned Distinction",family="kills",rank=3}
    },
    Families = [
        {ID="kills",Name="Kills",Group="kills",Metric="kills",Unit="kills"},
        {ID="battle_service",Name="Battle service",Group="battles",Metric="battles",Unit="battles"},
        {ID="company_service",Name="Company service",Group="days",Metric="days",Unit="days"},
        {ID="arena",Name="Arena victories",Group="arena",Metric="arena_victories",Unit="wins"},
        {ID="teaching",Name="Teaching",Group="teaching",Metric="teaching",Unit="distinct students"},
        {ID="champions",Name="Champion slayer",Group="champions",Metric="champions",Unit="champions"},
        {ID="scars",Name="Lasting wounds",Group="scars",Metric="permanent",Unit="distinct lasting injuries"},
        {ID="survivals",Name="Survival",Group="survivals",Metric="survivals",Unit="rescues"}
    ],
    progression = function(def) {
        // Reward grouping/rank is authoritative; the UI only supplies labels.
        local D=::DynamicCharacterDossier;
        if("Distinctions" in D) {
            local reward=D.Distinctions.definition(def.id);
            if(reward!=null) foreach(family in this.Families) if(family.Group==reward.Group)
                return {family=family.ID,rank=reward.Rank};
        }
        local legacy=def.id in this.Progressions ? this.Progressions[def.id] : null;
        return legacy!=null ? {family=legacy.family,rank=legacy.rank}
            : "progression" in def ? {family=def.progression,rank=def.rank} : null;
    },
    resolve = function(id) { return id; },
    definition = function(id) {
        id=this.resolve(id);
        foreach(def in this.Catalogue) if(def.id==id) return def;
        return null;
    },
    configureBuiltins = function(overrides) {
        if(typeof overrides!="table" || overrides.getdelegate()!=null)throw "Invalid built-in milestone overrides";
        if(overrides.len()==0)return;
        local D=::DynamicCharacterDossier,E=D.Extensions,R=D.Distinctions,S=D.Store;
        local displayFields={Name="name",Description="description",Flavor="flavor",Icon="icon"},changes={};
        local ranks="ConfiguredRanks" in this ? clone this.ConfiguredRanks : {};
        local stats={},conditions={};
        foreach(reward in R.Catalogue)foreach(kind in ["Passive","Active"])foreach(effect in reward[kind]) {
            stats[effect.Stat] <- true;conditions[effect.Condition] <- true;
        }
        foreach(id,patch in overrides) {
            local original=this.definition(id),originalReward=R.definition(id);
            if(original==null || "extensionOwner" in original || originalReward==null)throw "Unknown built-in milestone: "+id;
            if(typeof patch!="table" || patch.getdelegate()!=null)throw "Invalid built-in milestone patch: "+id;
            local medal=S.copy(original),reward=S.copy(originalReward),family=this.progression(original);
            foreach(key,value in patch) {
                if(key in displayFields) {
                    if(key=="Icon")E.icon(value);else E.text(value,key=="Name" ? 80 : 240,key,key=="Flavor");
                    medal[displayFields[key]]=value;
                } else if(key=="Metric" || key=="Threshold") {
                    if(original.metric==null)throw "This milestone is awarded by a native or story observation: "+id;
                    if(key=="Threshold")medal.threshold=E.integer(value,1,S.Maximum,"built-in threshold");
                    else {
                        if(E.NativeMetrics.find(value)==null)throw "Unknown built-in metric";
                        if(value!=original.metric && (family!=null || ["veteran","mark_of_flight"].find(id)!=null))
                            throw "Keep the existing metric for this milestone progression or public eligibility query";
                        medal.metric=value;
                    }
                } else if(key=="Rank") {
                    if(family==null)throw "Standalone milestones do not have configurable family ranks";
                    reward.Rank=E.integer(value,1,16,"built-in family rank");
                    if(reward.Rank!=originalReward.Rank)ranks[family.family] <- true;
                } else if(key=="Passive" || key=="Active") {
                    if(!(key+"Text" in patch))throw "Give a matching tooltip when overriding a built-in effect";
                    if(typeof value!="array" || value.len()>6)throw "Invalid built-in effect list";
                    local seen={};
                    foreach(effect in value) {
                        E.plain(effect,["Stat","Value","Condition","Phase"],"invalid built-in effect");
                        if(!(effect.Stat in stats) || !(effect.Condition in conditions)
                            || ["general","attack","defense","damage"].find(effect.Phase)==null)throw "Unsupported built-in effect";
                        E.integer(effect.Value,-50,50,"built-in effect value");
                        local signature=effect.Stat+":"+effect.Phase+":"+effect.Condition;
                        if(signature in seen)throw "Duplicate built-in effect";
                        seen[signature] <- true;
                    }
                    reward[key]=S.copy(value);
                } else if(key=="PassiveText" || key=="ActiveText") {
                    reward[key]=E.text(value,480,"built-in effect tooltip");
                    if(key=="ActiveText")reward.ConfiguredActiveText <- true;
                } else throw "Unknown built-in milestone setting: "+key;
            }
            reward.Name=medal.name;
            changes[id] <- {Medal=medal,Reward=reward};
        }
        local groups={};
        foreach(original in R.Catalogue) {
            local id=original.ID,reward=id in changes ? changes[id].Reward : original;
            local medal=id in changes ? changes[id].Medal : this.definition(id);
            if(!(reward.Group in groups))groups[reward.Group] <- [];
            foreach(other in groups[reward.Group]) {
                if(other.Rank==reward.Rank)throw "Duplicate built-in family rank";
                if(medal.metric!=null && other.Metric==medal.metric && (id in changes || other.ID in changes)
                    && (other.Rank<reward.Rank ? other.Threshold>=medal.threshold : other.Threshold<=medal.threshold))
                    throw "Built-in family thresholds must increase by rank";
            }
            groups[reward.Group].push({ID=id,Rank=reward.Rank,Metric=medal.metric,Threshold=medal.threshold});
        }
        foreach(i,medal in this.Catalogue)if(medal.id in changes)this.Catalogue[i]=changes[medal.id].Medal;
        foreach(i,reward in R.Catalogue)if(reward.ID in changes)R.Catalogue[i]=changes[reward.ID].Reward;
        this.ConfiguredRanks <- ranks;
    },
    addBuiltins = function(rows) {
        if(typeof rows!="table" || rows.getdelegate()!=null || rows.len()>16)throw "Invalid built-in milestone additions";
        if(rows.len()==0)return;
        local D=::DynamicCharacterDossier,E=D.Extensions,R=D.Distinctions,staged=[],familyRanks={};
        foreach(spec in this.Families)familyRanks[spec.ID] <- [];
        foreach(medal in this.Catalogue) {
            local progression=this.progression(medal);
            if(progression!=null && progression.family in familyRanks)
                familyRanks[progression.family].push({Rank=progression.rank,Metric=medal.metric,Threshold=medal.threshold});
        }
        foreach(id,row in rows) {
            E.text(id,48,"built-in milestone ID");E.id("builtin_author","builtin_author:"+id);
            if(id.find(".")!=null || this.definition(id)!=null || R.definition(id)!=null)throw "Duplicate or invalid built-in milestone ID: "+id;
            local keys=["Name","Description","Flavor","Icon","Metric","Threshold"];
            if(typeof row=="table")foreach(key in ["Family","Rank","Tier","Bonus"])if(key in row)keys.push(key);
            E.plain(row,keys,"invalid built-in milestone row");
            E.text(row.Name,80,"milestone name");E.text(row.Description,240,"milestone description");
            E.text(row.Flavor,240,"milestone flavor",true);E.icon(row.Icon);
            if(E.NativeMetrics.find(row.Metric)==null)throw "Unknown built-in metric";
            E.integer(row.Threshold,1,D.Store.Maximum,"built-in milestone threshold");
            local tier="Tier" in row ? row.Tier : "Notable";
            if(["Common","Notable","Renowned","Legendary"].find(tier)==null)throw "Unsupported new built-in tier";
            local family="Family" in row ? row.Family : null,rank=0,group="@builtin/"+id;
            if(family==null) {
                if("Rank" in row)throw "A family is required for a built-in milestone rank";
            } else {
                local spec=null;foreach(current in this.Families)if(current.ID==family){spec=current;break;}
                if(spec==null || spec.Metric!=row.Metric || !("Rank" in row))throw "New ranks require an existing family and its tracked metric";
                group=spec.Group;rank=E.integer(row.Rank,1,16,"built-in family rank");
                foreach(other in familyRanks[family]) {
                    if(other.Rank==rank)throw "Duplicate built-in family rank";
                    if(other.Metric==row.Metric && (other.Rank<rank ? other.Threshold>=row.Threshold : other.Threshold<=row.Threshold))
                        throw "Built-in family thresholds must increase by rank";
                }
                familyRanks[family].push({Rank=rank,Metric=row.Metric,Threshold=row.Threshold});
            }
            local medal={id=id,name=row.Name,description=row.Description,flavor=row.Flavor,icon=row.Icon,metric=row.Metric,threshold=row.Threshold,
                family="honor",category="story",rarity="uncommon",tags=[],className=tier+" Distinction",tier=tier};
            local reward=null;
            if("Bonus" in row && row.Bonus==null)throw "Omit Bonus when this medal has no effects";
            if(family!=null || "Bonus" in row) {
                reward=E.compileMilestoneBonus(id,row.Name,group,rank,"Bonus" in row ? row.Bonus : null);
                reward.Declarative <- true;
            }
            staged.push({Medal=medal,Reward=reward,Family=family});
        }
        if(!("ConfiguredRanks" in this))this.ConfiguredRanks <- {};
        foreach(row in staged) {
            this.Tiers[row.Medal.id] <- row.Medal.tier;
            this.Catalogue.push(row.Medal);
            if(row.Reward!=null) R.Catalogue.push(row.Reward);
            if(row.Family!=null)this.ConfiguredRanks[row.Family] <- true;
        }
    },
    has = function(d,id) { return typeof id=="string" && (this.resolve(id) in d.Milestones
        || ("StoryData" in d && id in d.StoryData.Awards)); },
    award = function(d,id,day=null,source="explicit",data=null,chronicle=true) {
        id=this.resolve(id);
        if (this.definition(id)==null) throw "Unknown dossier milestone";
        local S=::DynamicCharacterDossier.Store;
        if(day!=null && (typeof day!="integer" || day<1 || day>S.Maximum))throw "Invalid milestone award day";
        if(typeof source!="string" || source.len()==0 || source.len()>S.IdentifierLimit)throw "Invalid milestone award source";
        if (data==null) data={};
        S.validateFields(data);
        if (id in d.Milestones) return false;
        if (chronicle) {
            local entry={milestone=id,category="milestones"};
            // Keep the public eight-scalar contract and bounded internal context.
            foreach(key in ["enemy","enemyType","injury","battleResult","location","weapon"])
                if(key in data) entry[key] <- data[key];
            S.record(d,"milestone",entry,day);
        }
        // Record admission can refuse an exhausted count. Commit ownership only
        // after it succeeds, so a rejected attestation never grants rewards.
        d.Milestones[id] <- day;
        d.MilestoneDetails[id] <- {day=day,source=source,Data=S.copy(data)};
        return true;
    },
    value = function(d,def,days) {
        return def.metric=="days" ? days : def.metric=="permanent" ? d.PermanentInjuryIDs.len()
            : def.metric=="survivals" ? d.Survivals : def.metric=="champions" ? ::DynamicCharacterDossier.Store.count(d,"champion_kill") : d.Counters[def.metric];
    },
    evaluate = function(d,days,day=null,source="native_total") {
        foreach(def in this.Catalogue) {
            if(def.metric==null || this.has(d,def.id) || this.value(d,def,days)<def.threshold) continue;
            local shared=["blooded","first_blood","scarred_once","survivor"].find(def.id)!=null;
            this.award(d,def.id,day,source,null,day!=null && !shared);
        }
    },
    list = function(d) {
        local S=::DynamicCharacterDossier.Store,result=[];
        foreach(category in ["service","combat","survival","enemy","story"])
        foreach(def in this.Catalogue) if(def.category==category && def.id in d.Milestones) {
            local detail=d.MilestoneDetails[def.id];
            result.push({ID=def.id,Name=def.name,Description=def.description,FlavorText=def.flavor,Family=def.family,Category=def.category,Rarity=def.rarity,
                Tags=S.copy(def.tags),Icon=def.icon,Day=detail.day,Source=detail.source,Data=S.copy(detail.Data)});
            local item=result.top(),rank=this.progression(def),classification=def.id in this.Progressions ? this.Progressions[def.id] : null;
            if(item.Icon=="" && "extensionOwner" in def && ::DynamicCharacterDossier.Extensions.qualifiedBonus(d,def.id))
                item.Icon="ui/icons/special.png";
            item.Tier <- this.tier(def.id);
            item.Class <- this.classification(def.id);
            if("extensionOwner" in def)::DynamicCharacterDossier.Extensions.applyMilestoneSymbol(item,def.extensionOwner);
            item.ProgressionFamily <- rank!=null ? rank.family : null;
            item.Rank <- rank!=null ? rank.rank : 0;
            item.DisplayHighestOnly <- item.ProgressionFamily!=null;
        }
        // An absent provider retains earned descriptive state, without any
        // evaluation or authority to activate a DCD reward.
        if("Extensions" in d && "Extensions" in ::DynamicCharacterDossier)
        foreach(owner,state in d.Extensions.Providers) foreach(id,fallback in state.MilestoneFallbacks)
        if(this.definition(id)==null && id in d.Milestones) {
            local detail=d.MilestoneDetails[id];
            result.push({ID=id,Name=fallback.Name,Description=fallback.Description,FlavorText=fallback.Flavor,
                Family="honor",Category="story",Rarity="uncommon",Tags=[],Icon="",Day=detail.day,Source=detail.source,
                Data=S.copy(detail.Data),Class="Notable Distinction",Tier="Notable",ProgressionFamily=fallback.Family,Rank=fallback.Rank,
                DisplayHighestOnly=fallback.Family!=null,ProviderAvailable=false});
        }
        if("Narrative" in ::DynamicCharacterDossier)foreach(item in ::DynamicCharacterDossier.Narrative.list(d))result.push(item);
        return result;
    },
    displayList = function(items) {
        local highest={},result=[];
        foreach(item in items) if("ProgressionFamily" in item && item.ProgressionFamily!=null && item.DisplayHighestOnly)
            if(!(item.ProgressionFamily in highest) || item.Rank>highest[item.ProgressionFamily]) highest[item.ProgressionFamily] <- item.Rank;
        foreach(item in items) if(!("ProgressionFamily" in item) || item.ProgressionFamily==null || !item.DisplayHighestOnly || item.Rank==highest[item.ProgressionFamily]) result.push(item);
        return result;
    }
};

// Additive catalogue extension; approved 0.2.1 IDs and art remain unchanged.
local M=::DynamicCharacterDossier.Milestones;
foreach(def in [
    {id="teacher",name="Teacher",description="Taught another brother a lesson he took to heart",flavor="What he knows has begun to outlive his own hands.",
        family="honor",category="story",rarity="uncommon",tags=["teaching","company","experience"],icon="ui/milestones/dcd/stories/teacher.png",metric=null,threshold=1,className="Distinction",progression="teaching",rank=1},
    {id="trade_remembered",name="A Trade Remembered",description="Put an old trade to use for the company",flavor="The company has use for more than the hand that holds a blade.",
        family="honor",category="story",rarity="uncommon",tags=["craft","company","past"],icon="ui/milestones/dcd/stories/trade_remembered.png",metric=null,threshold=1,className="Distinction"},
    {id="learned_on_road",name="Learned on the Road",description="Took another brother's lesson to heart",flavor="There is still something to learn beside a campfire.",
        family="honor",category="story",rarity="uncommon",tags=["learning","company","experience"],icon="ui/milestones/dcd/stories/learned_on_road.png",metric=null,threshold=1,className="Distinction"}
])M.Catalogue.push(def);
foreach(def in [
    {id="battle_hardened_100",name="Battle-Hardened",description="Survived 100 battles with the company",flavor="A hundred fields of battle have failed to break him.",category="service",metric="battles",threshold=100,className="Legendary Distinction",progression="battle_service",rank=3,tags=["battle","veteran","endurance","mentor"],art="battle_hardened"},
    {id="company_relic",name="Company Relic",description="Served 250 days with the company",flavor="He has become part of the company's history.",category="service",metric="days",threshold=250,className="Legendary Distinction",progression="company_service",rank=4,tags=["service","loyalty","old_guard","company","mentor"],art="company_relic"},
    {id="deaths_companion",name="Death's Companion",description="Claimed 200 credited kills",flavor="Death has learned to follow where he walks.",category="combat",metric="kills",threshold=200,className="Legendary Distinction",progression="kills",rank=4,tags=["kills","legendary","reputation","death","veteran"],art="deaths_companion"},
    {id="arena_blooded",name="Arena Blooded",description="Won 5 arena fights",flavor="The sand has tasted his blood, and the crowd knows his face.",category="combat",metric="arena_victories",threshold=5,className="Distinction",progression="arena",rank=2,tags=["arena","combat","gladiator"],art="arena_blooded"},
    {id="arena_champion",name="Arena Champion",description="Won 25 arena fights",flavor="He has earned the roar that greets him on the sand.",category="combat",metric="arena_victories",threshold=25,className="Legendary Distinction",progression="arena",rank=4,tags=["arena","champion","reputation"],art="arena_champion"},
    {id="arena_legend",name="Legend of the Arena",description="Won 50 arena fights",flavor="His name is carried beyond the walls that watched him fight.",category="combat",metric="arena_victories",threshold=50,className="Mythical Distinction",progression="arena",rank=5,tags=["arena","mythic","legend","duelist","reputation"],art="arena_legend"},
    {id="champion_hunter",name="Champion Hunter",description="Personally killed 5 enemy champions",flavor="More than one celebrated foe has met his end at this man's hand.",category="combat",metric="champions",threshold=5,className="Legendary Distinction",tags=["champion","elite-kill","hunter","reputation"],art="champion_hunter"},
    {id="leviathans_bane",name="Leviathan's Bane",description="Survived the victorious battle against the Kraken",flavor="When the men speak of the mire, he listens before he says a word.",category="enemy",metric=null,threshold=0,className="Mythical Distinction",tags=["kraken","boss","mythic","beast","survivor"],art="leviathans_bane"},
    {id="the_unbroken_line",name="The Unbroken Line",description="Survived the victorious Black Monolith battle",flavor="When he speaks of the Monolith, he starts with the march home.",category="enemy",metric=null,threshold=0,className="Mythical Distinction",tags=["black_monolith","undead","ancient_dead","mythic","survivor"],art="the_unbroken_line"},
    {id="lorebreaker",name="Lorebreaker",description="Survived the victorious Sunken Library battle",flavor="He entered the keeper's domain and lived to leave it behind.",category="enemy",metric=null,threshold=0,className="Mythical Distinction",tags=["lorekeeper","library","mythic","undead","arcane"],art="lorebreaker"},
    {id="winters_bane",name="Winter's Bane",description="Survived the victorious Ijirok battle",flavor="He has one more reason to remember the cold.",category="enemy",metric=null,threshold=0,className="Mythical Distinction",tags=["ijirok","beast","mythic","survivor","north"],art="winters_bane"}
]) {
    def.family <- "honor";def.rarity <- "rare"; // Old API metadata retained, never rendered as rarity.
    def.icon <- "ui/milestones/dcd/deeds/"+def.art+".png";
    M.Catalogue.push(def);
}
foreach(def in [
    {id="company_hand",name="Company Hand",description="Served 50 days with the company",flavor="He knows the work that keeps a company moving.",family="honor",category="service",rarity="common",tags=["service","company","loyalty"],icon="",metric="days",threshold=50,progression="company_service",rank=1},
    {id="company_pillar",name="Company Pillar",description="Served 150 days with the company",flavor="Others have come to lean on his steady presence.",family="honor",category="service",rarity="rare",tags=["service","company","loyalty","veteran"],icon="",metric="days",threshold=150,progression="company_service",rank=3},
    {id="seasoned",name="Seasoned",description="Survived 50 battles with the company",flavor="Experience has taught him how to last.",family="honor",category="service",rarity="rare",tags=["battle","service","endurance"],icon="",metric="battles",threshold=50,progression="battle_service",rank=2},
    {id="first_bout",name="First Bout",description="Won a first arena fight",flavor="He has left the sand to hear the crowd once more.",family="honor",category="combat",rarity="common",tags=["arena","combat","early-career"],icon="",metric="arena_victories",threshold=1,progression="arena",rank=1},
    {id="arena_contender",name="Arena Contender",description="Won 15 arena fights",flavor="Few on the sand still mistake him for an easy opponent.",family="honor",category="combat",rarity="rare",tags=["arena","combat","gladiator"],icon="",metric="arena_victories",threshold=15,progression="arena",rank=3},
    {id="war_worn",name="War-Worn",description="Suffered two distinct permanent injuries",flavor="His old wounds have begun to tell one another's stories.",family="mark",category="survival",rarity="uncommon",tags=["injury","body","endurance","survival"],icon="",metric="permanent",threshold=2,progression="scars",rank=2}
])M.Catalogue.push(def);
foreach(def in M.Catalogue)M.decorate(def);
