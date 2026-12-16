// Bounded, plain personal records. No actors, globals, UI handles or clocks.
::DynamicCharacterDossier.Records <- {
    Version = 1,
    NoteLimit = 12,
    NoteTextLimit = 240,
    MaxSequence = 2147483647,
    outcomes = ["victory","withdrawal","non_victory","unknown"],
    validDay = function(day) { return typeof day=="integer" && day>0; },
    ownedNote = function(entry) {
        return typeof entry=="table" && "DCDOwnedNote" in entry && entry.DCDOwnedNote==true;
    },
    validText = function(text) {
        if(typeof text!="string" || text.len()==0 || text.len()>this.NoteTextLimit) return false;
        local nonblank=false;
        for(local i=0;i<text.len();i++) {
            local c=text[i] & 0xff; // Native Squirrel may expose signed UTF-8 bytes.
            local point=c,extra=0,minimum=0;
            if(c>=0xc2 && c<=0xdf) {point=c & 0x1f;extra=1;minimum=0x80;}
            else if(c>=0xe0 && c<=0xef) {point=c & 0x0f;extra=2;minimum=0x800;}
            else if(c>=0xf0 && c<=0xf4) {point=c & 0x07;extra=3;minimum=0x10000;}
            else if(c>=0x80) return false;
            if(i+extra>=text.len()) return false;
            for(local j=0;j<extra;j++) {
                local next=text[++i] & 0xff;
                if(next<0x80 || next>0xbf) return false;
                point=(point << 6) | (next & 0x3f);
            }
            if(point<minimum || point>0x10ffff || (point>=0xd800 && point<=0xdfff)) return false;
            // One plain paragraph: no C0/C1 controls or Unicode line separators.
            if(point<32 || (point>=0x7f && point<=0x9f) || point==0x2028 || point==0x2029) return false;
            local space=point==32 || point==0xa0 || point==0x1680 || (point>=0x2000 && point<=0x200a)
                || point==0x202f || point==0x205f || point==0x3000 || point==0xfeff;
            if(!space) nonblank=true;
        }
        return nonblank;
    },
    validateBest = function(best) {
        if(typeof best!="table") throw "Invalid saved personal best";
        foreach(key,value in best)
            if(["Kills","Day","Fatal","Source","Outcome","Encounter"].find(key)==null) throw "Unknown personal best field";
        if(!("Kills" in best) || typeof best.Kills!="integer" || best.Kills<0 || best.Kills>this.MaxSequence
            || !("Day" in best) || (best.Day!=null && !this.validDay(best.Day))
            || !("Fatal" in best) || typeof best.Fatal!="bool" || !("Source" in best)
            || best.Source!="observed") throw "Invalid saved personal best";
        if(best.Source=="observed" && best.Day==null) throw "Observed personal best needs a day";
        if("Outcome" in best && (typeof best.Outcome!="string" || this.outcomes.find(best.Outcome)==null
            || (best.Fatal && best.Outcome!="unknown"))) throw "Invalid personal best outcome";
        if("Encounter" in best && (typeof best.Encounter!="string" || best.Encounter.len()==0
            || best.Encounter.len()>::DynamicCharacterDossier.Store.TextLimit)) throw "Invalid personal best encounter";
    },
    validate = function(data) {
        local state="PersonalRecords" in data ? data.PersonalRecords : null, ids={},count=0,maximum=0;
        if("PersonalRecords" in data) {
            if(typeof state!="table" || !("Version" in state) || typeof state.Version!="integer" || state.Version!=this.Version
                || !("NextNoteID" in state) || typeof state.NextNoteID!="integer" || state.NextNoteID<1 || state.NextNoteID>this.MaxSequence
                || !("NotesRevision" in state) || typeof state.NotesRevision!="integer" || state.NotesRevision<0 || state.NotesRevision>this.MaxSequence)
                throw "Invalid saved personal records";
            foreach(key,value in state) if(["Version","NextNoteID","NotesRevision","BestBattle"].find(key)==null) throw "Unknown personal records field";
            if("BestBattle" in state) this.validateBest(state.BestBattle);
        }
        foreach(entry in data.History) {
            if(typeof entry!="table" || !("DCDOwnedNote" in entry)) continue;
            if(entry.DCDOwnedNote!=true || state==null || entry.Type!="captain_note" || !this.validDay(entry.Day)
                || entry.Importance!=::DynamicCharacterDossier.Store.Importance.anchor || typeof entry.Data!="table") throw "Invalid owned captain note";
            local note=entry.Data;
            foreach(key,value in note) if(["text","title","noteID","editedDay"].find(key)==null) throw "Unknown captain note field";
            if(!("noteID" in note) || typeof note.noteID!="integer" || note.noteID<1 || note.noteID>=this.MaxSequence
                || note.noteID in ids || !("text" in note) || !this.validText(note.text)
                || !("title" in note) || note.title!="Captain's note"
                || ("editedDay" in note && (!this.validDay(note.editedDay) || note.editedDay<entry.Day))) throw "Invalid owned captain note";
            ids[note.noteID] <- true;count++;if(note.noteID>maximum)maximum=note.noteID;
        }
        // Every allocated ID came from a successful add, which also advanced
        // the revision. Deleted/trimmed rows do not erase either sequence.
        if(count>this.NoteLimit || (state!=null && (state.NextNoteID<=maximum || state.NotesRevision<state.NextNoteID-1)))
            throw "Invalid captain note limit, allocator or revision";
        return data;
    },
    best = function(data) {
        this.validate(data);
        return "PersonalRecords" in data && "BestBattle" in data.PersonalRecords
            ? ::DynamicCharacterDossier.Store.copy(data.PersonalRecords.BestBattle) : null;
    },
    ensure = function(data) {
        if(!("PersonalRecords" in data)) {
            local state={Version=this.Version,NextNoteID=1,NotesRevision=0};
            data.PersonalRecords <- state;
        }
        return data.PersonalRecords;
    },
    considerBest = function(data,kills,day,fatal=false,context=null) {
        this.validate(data);
        if(typeof kills!="integer" || kills<0 || kills>this.MaxSequence || !this.validDay(day) || typeof fatal!="bool") throw "Invalid observed personal best";
        if(context!=null && typeof context!="table") throw "Invalid personal best context";
        local candidate={Kills=kills,Day=day,Fatal=fatal,Source="observed",Outcome="unknown"};
        if(context!=null) {
            if("Outcome" in context) {
                if(typeof context.Outcome!="string" || this.outcomes.find(context.Outcome)==null) throw "Invalid observed battle outcome";
                if(!fatal) candidate.Outcome=context.Outcome;
            }
            if("Encounter" in context && context.Encounter!=null && context.Encounter!="") {
                if(typeof context.Encounter!="string" || context.Encounter.len()>::DynamicCharacterDossier.Store.TextLimit) throw "Invalid observed encounter";
                candidate.Encounter <- context.Encounter;
            }
        }
        local prior=this.best(data);
        if(prior!=null && kills<=prior.Kills) {
            return false;
        }
        this.ensure(data).BestBattle <- candidate;
        return true;
    },
    notes = function(data) {
        this.validate(data);
        local result=[];
        foreach(entry in data.History) if(this.ownedNote(entry))
            result.push({ID=entry.Data.noteID,Day=entry.Day,EditedDay="editedDay" in entry.Data ? entry.Data.editedDay : null,Text=entry.Data.text});
        return result;
    },
    mutateNote = function(data,action,noteID,text,revision,day) {
        this.validate(data);
        local current="PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0;
        local fail=function(message,reason=null) {
            local response={Success=false,Message=message,NotesRevision=current};
            if(reason!=null) response.Reason <- reason;
            return response;
        };
        if(typeof revision!="integer" || revision<0) return fail("Invalid note request.");
        if(revision!=current) return fail("These notes changed. Reopen the notes and try again.","revision_conflict");
        if(typeof action!="string" || ["add","edit","delete"].find(action)==null || !this.validDay(day)) return fail("Invalid note request.");
        if(current>=this.MaxSequence) return fail("These notes have reached their revision limit.");
        if(action=="add" && noteID!=null) return fail("Invalid note request.");
        if(action!="add" && (typeof noteID!="integer" || noteID<1 || noteID>=this.MaxSequence)) return fail("Invalid note request.");
        if(action!="delete" && !this.validText(text)) return fail("Write a short, nonempty paragraph.");
        local owned=this.notes(data),selected=null;
        if(action=="add" && owned.len()>=this.NoteLimit) return fail("A brother can retain at most 12 captain's notes.");
        if(action!="add") foreach(index,entry in data.History) if(this.ownedNote(entry) && entry.Data.noteID==noteID) {selected=index;break;}
        if(action!="add" && selected==null) return fail("That captain's note is no longer available.","note_missing");
        if(action=="edit" && (day<data.History[selected].Day
            || ("editedDay" in data.History[selected].Data && day<data.History[selected].Data.editedDay)))
            return fail("A note cannot be edited before its last recorded date.");
        if(action=="edit" && data.History[selected].Data.text==text) return {Success=true,Message="No changes to save.",NotesRevision=current,NoteID=noteID};
        // Stage the bounded list and supplement. Failed writes cannot consume IDs,
        // advance revisions, or modify another row through a shared reference.
        local trial={History=clone data.History};
        if("PersonalRecords" in data) trial.PersonalRecords <- ::DynamicCharacterDossier.Store.copy(data.PersonalRecords);
        local state=this.ensure(trial),entry=null;
        if(action=="add") {
            if(state.NextNoteID>=this.MaxSequence) return fail("These notes have reached their identifier limit.");
            noteID=state.NextNoteID;
            entry=::DynamicCharacterDossier.Store.newEntry("captain_note",{text=text,title="Captain's note",noteID=noteID},day,::DynamicCharacterDossier.Store.Importance.anchor);
            entry.DCDOwnedNote <- true;trial.History.push(entry);::DynamicCharacterDossier.Store.trim(trial);
            if(trial.History.find(entry)==null) return fail("The chronicle has no space for another captain's note.");
            state.NextNoteID++;
        } else if(action=="edit") {
            entry=::DynamicCharacterDossier.Store.copy(trial.History[selected]);
            entry.Data.text=text;entry.Data.editedDay <- day;trial.History[selected]=entry;
        } else trial.History.remove(selected);
        state.NotesRevision++;
        data.History=trial.History;data.PersonalRecords <- state;
        return {Success=true,Message=action=="delete" ? "Captain's note deleted." : "Captain's note saved.",NotesRevision=state.NotesRevision,NoteID=noteID};
    },
    recordNameChange = function(data,beforeName,beforeTitle,afterName,afterTitle,day) {
        this.validate(data);
        if(beforeName==afterName && beforeTitle==afterTitle) return false;
        if(!this.validDay(day)) return false;
        foreach(value in [beforeName,beforeTitle,afterName,afterTitle])
            if(typeof value!="string" || value.len()>::DynamicCharacterDossier.Store.TextLimit) return false;
        if(beforeName.len()==0 || afterName.len()==0) return false;
        local before=beforeName+(beforeTitle.len()>0 ? " "+beforeTitle : ""),after=afterName+(afterTitle.len()>0 ? " "+afterTitle : "");
        local text="From this day, "+before+" was known as "+after+".";
        if(text.len()>::DynamicCharacterDossier.Store.TextLimit) text="The captain changed his name or title.";
        ::DynamicCharacterDossier.Store.record(data,"name_changed",{oldName=beforeName,oldTitle=beforeTitle,newName=afterName,newTitle=afterTitle,title="Name changed",text=text,category="events"},day);
        return true;
    }
};
