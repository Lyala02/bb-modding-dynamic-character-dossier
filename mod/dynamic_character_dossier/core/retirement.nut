// Retirement adds one earned memory to a native background ending. These
// paragraphs describe the completed career, never a new life or a promised fate.
::DynamicCharacterDossier.Retirement <- {
    // Fixed priority: exceptional deeds before service or tallies. Selection of
    // a gameplay benefit has no bearing on what happened in a brother's life.
    Endings = [
        ["beyond_the_last_tale", "He stops you before you reach the chronicler in the farewell. You had begun to arrange the ending rather handsomely. He says he has already had trouble with one man doing that. You shut the book. A strap catches as he lifts his pack; he frees it with an impatient curse and asks you to leave that part in, if you must write anything."],
        ["leviathans_bane", "He draws a deep breath before lifting his pack. You ask whether he has any parting advice. Keep out of deep water, he says, and do not trust shallow water simply because you can see the bottom. After the battle against the Kraken, you make a point of listening."],
        ["the_unbroken_line", "At the mention of the Black Monolith, he falls quiet. You wait. He asks whether you still have the tally of who came back. You turn to the page and he reads down it, touching each name with a finger. Then he closes the book and puts it back in your hands."],
        ["lorebreaker", "At the mention of the Lorekeeper, he stops fastening his baggage. For a moment you think he means to tell the whole story again. Instead he asks whether the Sunken Library ever troubles your sleep. You answer without laughing. He gives a firm nod, and neither of you presses the question before saying goodbye."],
        ["winters_bane", "He is ready to leave when the Ijirok comes up. He stops in the doorway and says he ought to have asked for more. You ask whether he means when he joined. For that one, at least, he says. You can hardly dispute it. He pulls the door shut behind him."],
        ["arena_legend", "Without a crowd to salute, he seems briefly unsure what to do at the goodbye. You spare him an introduction worthy of fifty arena victories and simply use his name. He grins, gives you a short nod and starts to leave. At the last moment he turns back for one small bow. You allow him that."],
        ["champion_hunter", "You mention the five champions. He asks which was the most troublesome, waits for your answer and disagrees at once. The argument lasts until his pack is on. At the door he starts correcting one final detail. You tell him to send the correction from wherever he goes. He says you would only put it in the wrong place."],
        ["company_relic", "After two hundred and fifty days together, the parting keeps catching on small things. A place-name recalls a bad camp; that recalls a quarrel about the road which neither of you has quite surrendered. He shoulders his pack while you are still arguing. You concede the camp, and keep your opinion of the road."],
        ["battle_hardened_100", "He studies the hundred-battle tally and finds an early entry. You both remember choosing that ground rather more confidently than it deserved. He asks whose idea it was. You give the answer you gave then; he gives the objection he gave then. For a little while the intervening battles seem very close."],
        ["deaths_companion", "You put a finger beneath the two hundred kills. He takes the book and finds an entry early in the tally. You begin recalling it; he interrupts over where you were standing. Soon you are arguing about the view instead of the number. He leaves you the open page when he shoulders his pack. The rest of the tally can wait."],
        ["arena_champion", "He keeps finding small things to do before leaving: settling his pack, checking the fastening, shifting it back again. You ask whether twenty-five arena victories have made him any better at goodbyes. Apparently not. You make this one brief, and he thanks you for it."],
        ["camp_mentor", "Before leaving, he asks you to name the three brothers who learned from him. Then he asks which would teach the lesson properly. You make a choice. He disagrees so energetically that for a moment the farewell becomes another lesson. At last he picks his pack up, still explaining what your candidate would get wrong. You will have to try the man to hear the end of it."],
        ["twice_born", "Three times down, three times back: you begin counting on your fingers. He catches your hand at the third. He would rather hear where you mean to march tomorrow. You tell him, and he asks a question about the ground. For once you can answer without discussing what happened to his body. He lets your hand go and fastens his pack."],
        ["iron_remains", "He catches you watching how he fits the straps around his old injuries. \"Hold that,\" he says. You take the strap. He makes you move it twice before the load sits as he wants it. Asked whether it will do, he tells you he has been carrying himself rather longer than you have. You give him the strap and make room at the door."],
        ["champions_bane", "You begin describing the champion he killed. He listens until you reach the celebrated opening, then asks whether the ordinary days counted as work too. You say they did. \"Good. Less competition for the praise.\" He tests the weight of his pack and lets you finish the farewell without performing the fight again."],
        ["orcslayer", "He lowers his voice when he thanks you. It seems odd coming from the man who killed that formidable orc. He catches your look and asks whether you expected a bellow. You say you would be glad to part with your hearing intact. His laugh leaves the matter in some doubt."],
        ["beast_hunter", "Something rattles in his pack while you are praising the beast he brought down. He shifts the load. It rattles again. You suggest his quarry has followed him; he tells you to hold the pack while he fixes the fastening. The thing falls quiet at last. He takes it back and says he would like one employer to notice that part of the work."],
        ["grave_walker", "After ten fights against the dead, he says, a man appreciates a goodbye that stays said. You agree. He wishes you well, takes a few steps and turns back because he has thought of something else. You let him finish without pointing out the contradiction."],
        ["old_guard", "A hundred days with the company have made its little routines his own. While you are saying goodbye he turns at a familiar sound from the baggage, ready to see to it. Then he stops and looks back at you. You give him time. Neither of you finds the parting as natural as the work."],
        ["veteran", "He has survived twenty-five battles with the company. Before leaving, he asks what you thought of him after the first. You take a moment to give an honest answer. He returns the courtesy, though you find yourself wishing you had chosen a less inviting place for the conversation."],
        ["teacher", "You ask him to show you what he taught the other man. He begins too quickly, sees your expression and makes you move through it yourself. You get the awkward part wrong. This pleases him enormously: apparently he had meant to correct you for some time. When he finally leaves, you are still standing as instructed. He turns back once to lower your elbow."],
        ["trade_remembered", "You thank him for the skilled work he finished. He asks whether you ever understood the troublesome part, then takes your answer as permission to explain it. His pack remains at his feet while you discover several things the short entry leaves out. You finally lift it for him. He accepts the hint, but adds one last correction before taking the weight." ]
    ],
    // These are three concrete API 1 consumers, not a provider registry. NE
    // records them only after a deployed participant survives the site battle,
    // chooses Keep and receives the actual item. Equipment ownership alone is
    // never qualification, and provider absence does not erase accepted facts.
    ArtifactEndings = [
        ["mournmail", "At the farewell he asks what became of the copied marks from Mournmail's crypt. You tell him where the company kept its account. He makes you find the page. The forgotten cousin's name is still there. Your departing brother taps it once and gives the book back before lifting his own baggage."],
        ["last_man_falchion", "The Last Man's Falchion comes up while he is readying his pack. He remembers the watch book with one name filling every duty. You start to speak of loyalty. He asks whether you have found enough men for tonight's watch instead. You answer that question before saying goodbye. It seems to be the answer he wanted."],
        ["pilgrims_coat", "He recalls the caretaker asking for his borrowed needle back after offering the Pilgrim's Coat. You had remembered the garment first. He says useful things tend to go missing while captains discuss valuable ones. You ask whether he has all of his own. He checks his kit once more, leaving you to bear the joke."]
    ],
    // Three fixed accepted NE finales; hiring/background membership alone is
    // never proof. The final field is factual living/archive summary prose.
    PersonalEndings = [
        ["sapper", [
            ["braced", "He asks whether you remember lowering the shelter roof onto the new brace. You remember the owner's questions. He remembers the fastening he took out and set again. At the farewell he holds two fingers apart to show the little movement that bothered him. \"That much.\" He closes them, picks his pack up and leaves you with a better idea of what he did.", "He completed a careful brace for a damaged structure used by travellers."],
            ["propped", "He catches your description of the shelter before you finish. \"Propped.\" You correct yourself. He makes you say it once more, smiling this time. Then he shoulders his pack and tells you what must be done before a prop comes out. Apparently one employer at a time is not enough to stop him teaching the distinction.", "He completed a limited temporary prop; it was not a finished repair."]
        ]],
        ["bailiff", [
            ["supported", "He looks over the statement and the separate receipt for the witnesses' lodging. You reach to put them together; he keeps them apart. \"They will think the money bought the words.\" His own name is on the statement. There is still no verdict to add. You return both papers to their places before shaking his hand.", "He gave a statement under his own name after the company funded safe lodging for witnesses."],
            ["testified", "At the farewell he finds a blot on the copy of his statement. For a moment you think he means to have it written again. Instead he points to the short sentence beneath it, the one he put in after striking out an elegant explanation. He leaves that sentence alone. So do you when you close the book.", "He gave a statement under his own name, without funding new witness lodging."]
        ]],
        ["veteran", [
            ["remembered", "He asks who told the cook story at the paid remembrance. You say he did. He denies having made the fellow sound quite so foolish, then adds something the man once said with a ladle in his hand. You laugh before remembering this was a goodbye. He folds the pennon over the list, keeping the missing men's places open.", "He held a modest remembrance for the known dead and missing of his former company."],
            ["names", "Before leaving, he unfolds the private list to check Rolf's inn. A fold has gone through the place name. He smooths it against your table and reads it aloud. The directions to Oswin's burial remain on the back; Dietmar still has no answer. He packs the page loosely enough to take another message and asks you to send one if any comes.", "He preserved the known names privately, keeping the dead distinct from the missing."]
        ]]
    ],
    personalMemory = function(data) {
        local D=::DynamicCharacterDossier;
        if(typeof data!="table" || !("Narrative" in D) || !("StoryData" in data)
            || !("UID" in data) || typeof data.UID!="integer" || data.UID<1 || data.UID>D.Store.Maximum)return null;
        local owner="mod_narrative_expansion_stage1",saved=D.Narrative.validateSaved(data);
        foreach(def in this.PersonalEndings) {
            local found=null;
            foreach(branch in def[1])foreach(row in saved.Outcomes) {
                local proof=row.Outcome,event=owner+":ne013_"+def[0]+"_finale",choice=owner+":"+branch[0];
                if(row.Owner!=owner || proof.Event!=event || proof.Choice!=choice || proof.Instance!=event+"."+branch[0]
                    || proof.Item!="" || typeof row.Day!="integer" || row.Day<1 || proof.Participants.len()!=1)continue;
                local person=proof.Participants[0];
                if(person.Role!="recipient" || person.UID!=data.UID)continue;
                // Both mutually exclusive branches are ambiguous evidence.
                if(found!=null)return null;
                found={Key=def[0],Branch=branch[0],Day=row.Day,Event=proof.Event,Choice=proof.Choice,Instance=proof.Instance,
                    Text=branch[1],Summary=branch[2]};
            }
            if(found!=null)return found;
        }
        return null;
    },
    artifactEpilogue = function(data) {
        local D=::DynamicCharacterDossier;
        if(!("UID" in data) || typeof data.UID!="integer" || data.UID<1 || data.UID>D.Store.Maximum
            || !("StoryData" in data))return "";
        local owner="mod_narrative_expansion_stage1",saved=D.Narrative.validateSaved(data);
        foreach(def in this.ArtifactEndings)foreach(row in saved.Outcomes) {
            local outcome=row.Outcome,key=def[0];
            if(row.Owner!=owner || outcome.Event!=owner+":artifact_"+key
                || outcome.Choice!=owner+":keep" || outcome.Instance!=owner+":artifact."+key
                || outcome.Item!="ne_"+key || typeof row.Day!="integer")continue;
            foreach(person in outcome.Participants)
                if(person.UID==data.UID && person.Role=="recipient")return def[1];
        }
        return "";
    },
    epilogue = function(data) {
        if(typeof data!="table" || !("Milestones" in data) || typeof data.Milestones!="table"
            || "Death" in data || "Departure" in data) return "";
        // Fixed factual priority, independent of the selected gameplay reward.
        for(local i=0;i<5;i++)if(this.Endings[i][0] in data.Milestones)return this.Endings[i][1];
        local artifact=this.artifactEpilogue(data);if(artifact.len()>0)return artifact;
        for(local i=5;i<7;i++)if(this.Endings[i][0] in data.Milestones)return this.Endings[i][1];
        local personal=this.personalMemory(data);if(personal!=null)return personal.Text;
        for(local i=7;i<this.Endings.len();i++)if(this.Endings[i][0] in data.Milestones)return this.Endings[i][1];
        return "";
    }
};
