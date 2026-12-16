// A detached before/after comparison, never an additional saved battle history.
::DynamicCharacterDossier.Honours <- {
    MaximumBrothers=64,
    MaximumEntries=128,
    MinimumBestKills=3,
    snapshot=function(data) {
        local D=::DynamicCharacterDossier,earned={};
        foreach(id,day in data.Milestones)earned[id] <- true;
        return {UID=data.UID,Milestones=earned,Kills=data.Counters.kills,Best=D.Records.best(data)};
    },
    metadata=function(def) {
        local M=::DynamicCharacterDossier.Milestones,rank=M.progression(def),classification=def.id in M.Progressions ? M.Progressions[def.id] : null;
        local item={
            ID=def.id,Name=def.name,Description=def.description,Icon=def.icon,Rarity=def.rarity,
            Class=M.classification(def.id),Tier=M.tier(def.id),
            Family=rank!=null ? rank.family : null,
            Rank=rank!=null ? rank.rank : 0
        };
        if("extensionOwner" in def)::DynamicCharacterDossier.Extensions.applyMilestoneSymbol(item,def.extensionOwner);
        return item;
    },
    substantial=function(item) {
        if(item.Family!=null)return item.Tier!="Common" && item.Rank>0;
        return ["Renowned","Legendary","Mythical"].find(item.Tier)!=null;
    },
    compare=function(before,after,name,outcome="unknown",fatal=false) {
        local D=::DynamicCharacterDossier,awards=[],bests=[],highest={};
        if(before.UID!=after.UID)return {Awards=awards,Bests=bests};
        foreach(def in D.Milestones.Catalogue) {
            if(!(def.id in after.Milestones) || def.id in before.Milestones)continue;
            local item=this.metadata(def);
            if(!this.substantial(item))continue;
            if(item.Family!=null && (!(item.Family in highest) || item.Rank>highest[item.Family]))highest[item.Family] <- item.Rank;
            awards.push(item);
        }
        local rows=[];
        foreach(item in awards) {
            if(item.Family!=null && item.Rank!=highest[item.Family])continue;
            local row={Kind="milestone",UID=before.UID,Name=name,MilestoneID=item.ID,Title=item.Name,Icon=item.Icon,
                Text=item.Description,Class=item.Class,Fatal=fatal,Outcome=fatal ? "unknown" : outcome};
            if("IconFrame" in item) {row.Tier <- item.Tier;row.IconFrame <- item.IconFrame;row.IconInset <- item.IconInset;}
            if(item.Class=="Mythical Distinction" && !fatal)row.RewardText <- "Mythical rewards are checked after returning to the world.";
            rows.push(row);
        }
        local best=D.Records.best(after),prior=before.Best;
        // A new observed best must agree with this deployment's credited-kill
        // delta. Neither legacy estimates nor a date matching today is evidence.
        if(best!=null && best.Source=="observed" && best.Kills>=this.MinimumBestKills
            && (prior==null || best.Kills>prior.Kills) && best.Kills==after.Counters.kills-before.Kills) {
            bests.push({Kind="personal_best",UID=before.UID,Name=name,MilestoneID=null,
                Title=fatal ? "Final battle record" : "New personal best",Icon="ui/icons/kills.png",
                Text="Claimed "+best.Kills+" credited kills in this battle.",Kills=best.Kills,Fatal=fatal,
                Outcome=fatal ? "unknown" : outcome});
        }
        return {Awards=rows,Bests=bests};
    },
    assemble=function(comparisons,epoch,battleID,day,encounter,outcome) {
        local awards=[],bests=[];
        foreach(comparison in comparisons) {
            foreach(row in comparison.Awards)awards.push(row);
            foreach(row in comparison.Bests)bests.push(row);
        }
        // Personal bests supplement a meaningful distinction; they do not make
        // an otherwise ordinary battle open a new prompt or sheet.
        if(awards.len()==0)return null;
        local result={Epoch=epoch,BattleID=battleID,Day=day,Encounter=encounter,Outcome=outcome,
            AwardCount=awards.len(),Entries=[],Truncated=false};
        foreach(group in [awards,bests])foreach(row in group) {
            if(result.Entries.len()<this.MaximumEntries)result.Entries.push(row);
            else result.Truncated=true;
        }
        return result;
    }
};
