// Codec2 inner wire: lossless plain values, bounded dictionaries and complete tokens.
// Only the current compact wire is supported.
::DynamicCharacterDossier.CompactCodec <- {
    Codec=2, ChunkSize=16384, MaxInteger=2147483647, MaxStrings=32768, MaxShapes=1024,
    digest=function(tokens,chunks) {
        // Adler's two sums remain below 131041 before each reduction even in
        // native signed32 Squirrel. Include framing, not only payload bytes.
        local low=1,high=0;
        local pieces=[tokens.tostring()+";"];
        foreach(chunk in chunks){pieces.push(chunk.len().tostring()+":");pieces.push(chunk);}
        foreach(piece in pieces)foreach(c in piece) {low=(low+(c & 0xff))%65521;high=(high+low)%65521;}
        return "a1:"+low+":"+high;
    },
    countText=function(value) {
        if(typeof value!="string" || value.len()==0 || value.len()>10) throw "Invalid compact count";
        foreach(c in value) if(c<48 || c>57) throw "Invalid compact count";
        local result=value.tointeger();
        if(result<0 || result>this.MaxInteger || result.tostring()!=value) throw "Noncanonical compact count";
        return result;
    },
    keys=function(value) {
        local result=[];
        foreach(k,v in value) {
            if(typeof k!="string" && typeof k!="integer") throw "Unsupported compact key";
            result.push(k);
        }
        result.sort(function(a,b){
            if(typeof a!=typeof b) return typeof a=="integer" ? -1 : 1;
            return a<b ? -1 : a>b ? 1 : 0;
        });
        return result;
    },
    shape=function(keys) {
        local result="";
        foreach(k in keys) result+=typeof k=="integer" ? "i"+k+";" : "s"+k.len()+":"+k;
        return result;
    },
    visit=function(value,state,depth=0) {
        if(depth>32) throw "Compact input is cyclic or too deeply nested";
        local type=typeof value;
        if(type=="string") {
            if(value in state.Frequencies)state.Frequencies[value]++;
            else if(state.Frequencies.len()<this.MaxStrings)state.Frequencies[value] <- 1;
        }
        else if(type=="table") {
            local keys=this.keys(value),shape=this.shape(keys);
            if(!(shape in state.Shapes) && state.Shapes.len()<this.MaxShapes) state.Shapes[shape] <- {Keys=keys,Count=0};
            if(shape in state.Shapes)state.Shapes[shape].Count++;
            foreach(k in keys) {this.visit(k,state,depth+1);this.visit(value[k],state,depth+1);}
        } else if(type=="array") foreach(v in value) this.visit(v,state,depth+1);
        else if(["null","bool","integer","float"].find(type)==null) throw "Unsupported compact value";
    },
    emit=function(out,token) {
        if(token.len()>this.ChunkSize) throw "Compact token exceeds complete-token chunk size";
        if(out.Chunk.len()+token.len()>this.ChunkSize) {out.Chunks.push(out.Chunk);out.Chunk="";}
        out.Chunk+=token;out.Tokens++;
    },
    write=function(value,out,depth=0) {
        if(depth>32) throw "Compact input is cyclic or too deeply nested";
        switch(typeof value) {
            case "null": this.emit(out,"n");break;
            case "bool": this.emit(out,value ? "t" : "f");break;
            case "integer":
                if(value<(-this.MaxInteger-1) || value>this.MaxInteger) throw "Compact integer outside native signed range";
                this.emit(out,"i"+value+";");break;
            case "float":
                if(!::DynamicCharacterDossier.ArchiveCodec.finite(value)) throw "Invalid compact float";
                this.emit(out,"d"+format("%.9g",value)+";");break;
            case "string":
                if(value in out.StringIDs) this.emit(out,"r"+out.StringIDs[value]+";");
                else this.emit(out,"s"+value.len()+":"+value);
                break;
            case "array":
                this.emit(out,"a"+value.len()+";");foreach(v in value)this.write(v,out,depth+1);break;
            case "table":
                local keys=this.keys(value),shape=this.shape(keys);
                if(shape in out.ShapeIDs) {
                    this.emit(out,"e"+out.ShapeIDs[shape]+";");
                    foreach(k in keys) this.write(value[k],out,depth+1);
                } else {
                    this.emit(out,"o"+value.len()+";");
                    foreach(k in keys) {this.write(k,out,depth+1);this.write(value[k],out,depth+1);}
                }
                break;
            default: throw "Unsupported compact value";
        }
    },
    pack=function(value,mode="envelopes") {
        if(["tags","intern","envelopes"].find(mode)==null) throw "Unknown compact encoding mode";
        local out={Chunk="",Chunks=[],Tokens=0,StringIDs={},ShapeIDs={}},strings=[],shapes=[];
        if(mode!="tags") {
            local state={Frequencies={},Shapes={}};this.visit(value,state);
            local candidates=[];
            foreach(text,count in state.Frequencies) if(count>1) candidates.push(text);
            candidates.sort();
            foreach(text in candidates) {
                local literal=1+text.len().tostring().len()+1+text.len(),reference=2+strings.len().tostring().len();
                if(state.Frequencies[text]*(literal-reference)>literal) {
                    out.StringIDs[text] <- strings.len();strings.push(text);
                }
            }
            if(mode=="envelopes") {
                local repeated=[];
                foreach(shape,row in state.Shapes) if(row.Count>1 && row.Keys.len()>0) repeated.push(shape);
                repeated.sort();
                foreach(shape in repeated) {
                    out.ShapeIDs[shape] <- shapes.len();shapes.push(state.Shapes[shape].Keys);
                }
            }
        }
        this.emit(out,"p"+strings.len()+";");
        foreach(text in strings) this.emit(out,"s"+text.len()+":"+text);
        this.emit(out,"q"+shapes.len()+";");
        foreach(keys in shapes) this.write(keys,out);
        this.write(value,out);
        if(out.Chunk.len()>0)out.Chunks.push(out.Chunk);
        return {Codec=this.Codec,Tokens=out.Tokens,Chunks=out.Chunks,Digest=this.digest(out.Tokens,out.Chunks)};
    },
    atom=function(input) {
        if(input.Tokens>=input.Expected)throw "Exceeded compact token count";
        while(input.Chunk<input.Chunks.len() && input.At==input.Chunks[input.Chunk].len()) {input.Chunk++;input.At=0;}
        if(input.Chunk>=input.Chunks.len()) throw "Truncated compact input";
        local chunk=input.Chunks[input.Chunk],at=input.At,tag=chunk.slice(at,at+1),text=null,count=null;
        at++;
        if(["n","t","f"].find(tag)!=null) {
            input.At=at;input.Tokens++;return {Tag=tag};
        }
        if(["p","q","i","d","a","o","e","r","s"].find(tag)==null) throw "Unknown compact tag";
        local end=chunk.find(tag=="s" ? ":" : ";",at);
        if(end==null)throw "Truncated compact token";
        text=chunk.slice(at,end);at=end+1;
        if(tag=="s") {
            count=this.countText(text);
            if(count>chunk.len()-at)throw "Truncated compact string";
            text=chunk.slice(at,at+count);at+=count;
        } else if(["p","q","a","o","e","r"].find(tag)!=null) count=this.countText(text);
        input.At=at;input.Tokens++;
        return {Tag=tag,Text=text,Count=count};
    },
    read=function(input,depth=0) {
        if(depth>32)throw "Compact input is too deeply nested";
        local token=this.atom(input),result=null;
        switch(token.Tag) {
            case "n": return null;
            case "t": return true;
            case "f": return false;
            case "s": return token.Text;
            case "r":
                if(token.Count>=input.Strings.len())throw "Bad compact string reference";
                return input.Strings[token.Count];
            case "i":
                result=token.Text.tointeger();
                if(result.tostring()!=token.Text || result<(-this.MaxInteger-1) || result>this.MaxInteger)throw "Invalid compact integer";
                return result;
            case "d":
                if(!::DynamicCharacterDossier.ArchiveCodec.floatText(token.Text))throw "Invalid compact float";
                result=token.Text.tofloat();
                if(result==0.0 && token.Text.len()>0 && token.Text[0]==45)result=-0.0;
                if(!::DynamicCharacterDossier.ArchiveCodec.finite(result))throw "Invalid compact float";
                return result;
            case "a":
                if(token.Count>input.Expected)throw "Impossible compact array count";
                result=[];for(local i=0;i<token.Count;i++)result.push(this.read(input,depth+1));return result;
            case "o":
                if(token.Count>input.Expected/2)throw "Impossible compact table count";
                result={};
                for(local i=0;i<token.Count;i++) {
                    local key=this.read(input,depth+1);
                    if((typeof key!="string" && typeof key!="integer") || key in result)throw "Invalid or duplicate compact key";
                    result[key] <- this.read(input,depth+1);
                }
                return result;
            case "e":
                if(token.Count>=input.Shapes.len())throw "Bad compact envelope reference";
                result={};foreach(key in input.Shapes[token.Count])result[key] <- this.read(input,depth+1);return result;
            default: throw "Unexpected compact header";
        }
    },
    unpack=function(packed) {
        if(typeof packed!="table" || !("Codec" in packed) || packed.Codec!=this.Codec || !("Tokens" in packed)
            || typeof packed.Codec!="integer" || typeof packed.Tokens!="integer" || packed.Tokens<3
            || !("Chunks" in packed) || typeof packed.Chunks!="array" || !("Digest" in packed) || typeof packed.Digest!="string")
            throw "Unsupported compact packing";
        foreach(key,field in packed)if(["Codec","Tokens","Chunks","Digest"].find(key)==null)throw "Unknown compact packing field";
        local totalBytes=0;
        foreach(chunk in packed.Chunks) {
            if(typeof chunk!="string" || chunk.len()==0 || chunk.len()>this.ChunkSize)throw "Invalid compact chunk";
            totalBytes+=chunk.len();
        }
        if(packed.Tokens>totalBytes)throw "Impossible compact token count";
        if(packed.Digest!=this.digest(packed.Tokens,packed.Chunks))throw "Compact checksum mismatch";
        local input={Chunks=packed.Chunks,Chunk=0,At=0,Tokens=0,Expected=packed.Tokens,Strings=[],Shapes=[]};
        local head=this.atom(input);
        if(head.Tag!="p" || head.Count>packed.Tokens || head.Count>this.MaxStrings)throw "Invalid compact string dictionary";
        local dictionarySeen={};
        for(local i=0;i<head.Count;i++) {
            local word=this.atom(input);
            if(word.Tag!="s" || word.Text in dictionarySeen)throw "Invalid compact dictionary word";
            dictionarySeen[word.Text] <- true;input.Strings.push(word.Text);
        }
        head=this.atom(input);
        if(head.Tag!="q" || head.Count>packed.Tokens || head.Count>this.MaxShapes)throw "Invalid compact envelope dictionary";
        for(local i=0;i<head.Count;i++) {
            local keys=this.read(input),seen={};
            if(typeof keys!="array")throw "Invalid compact envelope keys";
            foreach(key in keys) {
                if((typeof key!="string" && typeof key!="integer") || key in seen)throw "Invalid compact envelope key";
                seen[key] <- true;
            }
            input.Shapes.push(keys);
        }
        local result=this.read(input);
        if(input.Tokens!=packed.Tokens)throw "Compact token count mismatch";
        while(input.Chunk<input.Chunks.len() && input.At==input.Chunks[input.Chunk].len()) {input.Chunk++;input.At=0;}
        if(input.Chunk!=input.Chunks.len())throw "Unused compact input";
        return result;
    }
};
