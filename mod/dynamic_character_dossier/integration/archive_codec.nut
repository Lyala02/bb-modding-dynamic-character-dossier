// Validate the current MSU flag stream before its allocating deserializer.
// Historical archive wire codecs are intentionally unsupported.
::DynamicCharacterDossier.ArchiveCodec <- {
    ChunkSize=16384,
    Types=["Null","Bool","String","U8","U16","U32","I8","I16","I32","F32"],
    IntegerLimits={U8=[0,255],U16=[0,65535],U32=[0,2147483647],I8=[-128,127],I16=[-32768,32767],I32=[-2147483647-1,2147483647]},
    finite = function(value) {return value==value && value>=-3.402823466e+38 && value<=3.402823466e+38;},
    validatePrimitive = function(value,name) {
        if(name=="Null") {if(value!=null) throw "Invalid archive null primitive";}
        else if(name=="Bool") {if(typeof value!="bool") throw "Invalid archive bool primitive";}
        else if(name=="String") {if(typeof value!="string") throw "Invalid archive string primitive";}
        else if(name=="F32") {if(typeof value!="float" || !this.finite(value)) throw "Invalid archive float primitive";}
        else {
            if(!(name in this.IntegerLimits) || typeof value!="integer" || value<this.IntegerLimits[name][0]
                || value>this.IntegerLimits[name][1]) throw "Invalid archive integer primitive";
        }
    },
    floatText = function(value) {
        local at=0,size=value.len(),digits=0;
        if(size==0)return false;
        if(value[at]==43 || value[at]==45)at++;
        while(at<size && value[at]>=48 && value[at]<=57){at++;digits++;}
        if(at<size && value[at]==46) {
            at++;while(at<size && value[at]>=48 && value[at]<=57){at++;digits++;}
        }
        if(digits==0)return false;
        if(at<size && (value[at]==101 || value[at]==69)) {
            at++;if(at<size && (value[at]==43 || value[at]==45))at++;
            local exponent=at;
            while(at<size && value[at]>=48 && value[at]<=57)at++;
            if(at==exponent)return false;
        }
        return at==size;
    },
    preflight = function(data,tokens) {
        // MSU's ArrayData allocates array(savedLength) before reading children.
        // Check the plain-object grammar first so a corrupt collection count cannot
        // request an enormous allocation, even with only a few wire tokens.
        local types=::MSU.Serialization.DataType,stream={Values=data.getDataArray(),At=0},self=this;
        local take=function(type) {
            if(stream.At>=tokens) throw "Truncated MSU flag stream object";
            local value=stream.Values[stream.At++];
            if(value.getType()!=types[type]) throw "Mismatched MSU flag stream primitive";
            self.validatePrimitive(value.getData(),type);
            return value.getData();
        };
        local read=null;
        read=function(depth) {
            // MSU.serialize encloses the original plain value in one array.
            if(depth>33) throw "Legacy archive is too deeply nested";
            local type=take("U8"),name=types.getKeyForValue(type);
            if(name=="Null") return {Kind="null",Value=null};
            if(self.Types.find(name)!=null) return {Kind=name,Value=take(name)};
            if(name!="Array" && name!="Table") throw "Unsupported MSU flag stream object";
            local count=read(depth+1);
            if(["U8","U16","U32","I8","I16","I32"].find(count.Kind)==null || typeof count.Value!="integer"
                || count.Value<0 || count.Value>tokens-stream.At || (name=="Table" && count.Value%2!=0)) throw "Invalid MSU flag stream collection length";
            local seen={};
            for(local i=0;i<count.Value;i++) {
                local item=read(depth+1);
                if(name=="Table" && i%2==0) {
                    if(typeof item.Value!="string" && typeof item.Value!="integer") throw "Invalid MSU flag stream table key";
                    if(item.Value in seen) throw "Duplicate MSU flag stream table key";
                    seen[item.Value] <- true;
                }
            }
            return {Kind=name,Value=null};
        };
        // The outer one-element array is part of MSU's established wire format.
        if(take("U8")!=types.Array) throw "Invalid MSU flag stream root";
        local count=read(1);
        if(count.Value!=1 || ["U8","U16","U32","I8","I16","I32"].find(count.Kind)==null) throw "Invalid MSU flag stream root length";
        read(0);
        if(stream.At!=tokens) throw "Unused MSU flag stream objects";
    }
};
