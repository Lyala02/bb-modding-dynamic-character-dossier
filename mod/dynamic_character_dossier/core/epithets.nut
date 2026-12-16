// Earned title suggestions are derived from existing medals. Native Name/Title
// and the ordinary confirmed rename memory remain the only persistent owners.
::DynamicCharacterDossier.Epithets <- {
    Catalogue = [
        ["veteran", "the Veteran"], ["seasoned", "the Seasoned"],
        ["battle_hardened_100", "the Battle-Hardened"],
        ["company_hand", "the Company Hand"], ["old_guard", "the Old Guard"],
        ["company_pillar", "the Company Pillar"], ["company_relic", "the Company Relic"],
        ["seasoned_killer", "the Reaper"], ["deaths_companion", "Death's Companion"],
        ["champions_bane", "the Champion-Slayer"], ["champion_hunter", "the Champion Hunter"],
        ["scarred_once", "the Scarred"], ["war_worn", "the War-Worn"], ["iron_remains", "the Iron Remains"],
        ["survivor", "the Death-Dodger"],
        ["twice_born", "the Twice-Born"], ["orcslayer", "the Orcslayer"],
        ["grave_walker", "the Grave-Walker"], ["beast_hunter", "the Beast Hunter"],
        ["first_bout", "the Arena Novice"], ["arena_blooded", "the Arena-Blooded"],
        ["arena_contender", "the Arena Contender"],
        ["arena_champion", "the Arena Champion"], ["arena_legend", "the Arena Legend"],
        ["teacher", "the Teacher"], ["camp_mentor", "the Camp Mentor"],
        ["trade_remembered", "the Craftsman"], ["learned_on_road", "the Learned"],
        ["blooded", "the Blooded"], ["first_blood", "the Bloodletter"],
        ["killer", "the Slayer"], ["mark_of_flight", "the Uncaught"],
        ["beyond_the_last_tale", "the Unwritten"],
        ["leviathans_bane", "Leviathan's Bane"], ["the_unbroken_line", "the Unbroken"],
        ["lorebreaker", "the Lorebreaker"], ["winters_bane", "Winter's Bane"]
    ],
    title = function(id,data=null) {
        if(typeof id!="string")return null;
        foreach(row in this.Catalogue)if(row[0]==id)return row[1];
        if(data!=null && "StoryData" in data && id in data.StoryData.Awards) {
            local title=data.StoryData.Awards[id].Definition.Title;return title.len()>0 ? title : null;
        }
        return null;
    },
    eligible = function(data,id) {
        if(!::DynamicCharacterDossier.Milestones.has(data,id))return false;
        local M=::DynamicCharacterDossier.Milestones,def=M.definition(id);
        if(def==null)return true; // Saved descriptive story awards have no rank.
        local rank=M.progression(def);if(rank==null)return true;
        foreach(other in M.Catalogue)if(other.id in data.Milestones) {
            local next=M.progression(other);
            if(next!=null && next.family==rank.family && next.rank>rank.rank)return false;
        }
        return true;
    },
    choices = function(data,name) {
        local result=[];
        foreach(row in this.Catalogue)if(this.eligible(data,row[0]))
            result.push({MilestoneID=row[0],Title=row[1],Preview=name+" "+row[1]});
        if("StoryData" in data)foreach(id,row in data.StoryData.Awards)if(row.Definition.Title.len()>0)
            result.push({MilestoneID=id,Title=row.Definition.Title,Preview=name+" "+row.Definition.Title});
        return result;
    }
};
