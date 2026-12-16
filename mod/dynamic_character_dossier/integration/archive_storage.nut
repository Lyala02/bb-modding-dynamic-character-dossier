// Campaign save adapter. The public dossier remains plain schema 1; only the
// archive's internal wire/container and retained storage change in 0.5.4.
::DynamicCharacterDossier.ArchiveStorage <- {
    deserializeFlags = function(id,flags) {
        // MSU returns its default for both an absent owner and a stream with a
        // missing data flag. Inspect our envelope before MSU consumes any flags;
        // incomplete saved history must never become an apparently empty owner.
        local D=::DynamicCharacterDossier;
        local mod={getID=function(){return "mod_dynamic_character_dossier";}};
        local input=::MSU.Class.FlagDeserializationEmulator(mod,id,flags),prefix=input.getEmulatorString(),extra=prefix+".";
        local owned=0;
        foreach(key,value in flags.m) if(key==prefix || (key.len()>=extra.len() && key.slice(0,extra.len())==extra)) owned++;
        if(!flags.has(prefix)) {
            if(owned!=0) throw "Orphan dossier serialization flags";
            return null;
        }
        local count=flags.get(prefix);
        if(typeof count!="integer" || count<=0 || count>32767) throw "Invalid dossier serialization length";
        if(!::MSU.Mod.Serialization.isSavedVersionAtLeast("1.4.0-a",input.getMetaData()))
            throw "Unsupported pre-1.4 MSU dossier flag format";
        if(owned!=count*2+1) throw "Incomplete dossier serialization flags";
        for(local i=0;i<count;i++) {
            local dataKey=prefix+".data."+i,typeKey=prefix+".type."+i;
            if(!flags.has(dataKey) || !flags.has(typeKey)) throw "Incomplete dossier serialization flags";
            local type=flags.get(typeKey);
            if(typeof type!="integer" || type<2 || type>11) throw "Invalid dossier primitive type";
            D.ArchiveCodec.validatePrimitive(flags.get(dataKey),::MSU.Serialization.DataType.getKeyForValue(type));
        }
        if(!input.loadDataFromFlagContainer()) throw "Incomplete dossier serialization stream";
        D.ArchiveCodec.preflight(input.SerializationData,count);
        local value=::MSU.Serialization.deserialize(input);
        if(input.Idx!=count-1 || value==null) throw "Invalid dossier serialization root";
        return value;
    },
    newMemorial = function(rows=0) {
        return ::DynamicCharacterDossier.ArchivePages.newData("memorial",array(rows,null));
    },
    validateLinks = function(archive) {
        local A=::DynamicCharacterDossier.MemorialArchive;
        if(typeof archive.Links!="array") throw "Invalid obituary links";
        local seen={};
        foreach(link in archive.Links) if(link!=null) {
            if(typeof link!="table" || !("UID" in link) || typeof link.UID!="integer" || !("Row" in link)
                || !A.contains(archive,link.UID) || typeof link.Row!="table" || !A.sameRow(link.Row,link.Row)) throw "Invalid obituary link";
            if(link.UID in seen) throw "A memorial UID cannot bind multiple obituary rows";
            seen[link.UID] <- true;
            local row=link.Row;
            if(typeof row.Name!="string" || typeof row.KilledBy!="string" || typeof row.Expendable!="bool") throw "Invalid obituary fingerprint";
            foreach(key in ["Time","TimeWithCompany","Kills","Battles"])
                if(typeof row[key]!="integer" || row[key]<0) throw "Invalid obituary fingerprint total";
        }
    },
    loadMemorial = function(packed,nativeRows) {
        local D=::DynamicCharacterDossier;
        if(packed==null) return this.newMemorial(nativeRows.len());
        if(typeof packed!="table" || !("Codec" in packed) || packed.Codec!=2)
            throw "Unsupported memorial packing; start a new campaign";
        local archive=D.ArchivePages.restore(packed,"memorial",function(s){return ::DynamicCharacterDossier.MemorialArchive.validateView(s);});
        this.validateLinks(archive);
        return archive;
    },
    loadFormer = function(packed) {
        local D=::DynamicCharacterDossier;
        if(packed==null) return D.FormerArchive.newData();
        if(typeof packed!="table" || !("Codec" in packed) || packed.Codec!=2) throw "Unsupported former archive packing";
        local archive=D.ArchivePages.restore(packed,"former",function(s){return ::DynamicCharacterDossier.FormerArchive.validateSnapshot(s);});
        if(archive.Links.len()!=0) throw "Former archive must not contain obituary links";
        return archive;
    },
    verifyDistinct = function(memorial,former) {
        local P=::DynamicCharacterDossier.ArchivePages;
        foreach(uid in P.uids(former)) if(P.contains(memorial,uid)) throw "A dossier cannot be both fallen and dismissed";
    },
    pack = function(archive,kind) {
        local D=::DynamicCharacterDossier,P=D.ArchivePages;
        if(!P.validKind(kind)) throw "Invalid archive packing kind";
        if(!P.isPaged(archive)) throw "Invalid current archive owner";
        if(archive.PageState.Kind!=kind) throw "Mismatched archive packing owner";
        // Links can change independently of immutable snapshots. Validate them
        // on every save so native serialization cannot emit an unloadable owner.
        if(kind=="memorial") this.validateLinks(archive);
        else if(archive.Links.len()!=0) throw "Former archive must not contain obituary links";
        return P.pack(archive);
    }
};
