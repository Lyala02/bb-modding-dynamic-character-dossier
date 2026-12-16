// Frozen rc.2 packing path, using the actual installed MSU emulator. Compare
// bytes/types/chunk boundaries so optimized writers keep codec/save version 1.
::archiveReferencePack <- function(value) {
    local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);
    ::MSU.Serialization.serialize(value,out);
    local chunks=[],chunk="",tokens=0;
    foreach(element in out.getData().getDataArray()) {
        local type=::MSU.Serialization.DataType.getKeyForValue(element.getType()),data=element.getData();
        local payload=data==null ? "" : type=="Bool" ? (data ? "1" : "0") : type=="F32" ? format("%.9g",data) : data.tostring();
        local token=type+":"+payload.len()+":"+payload;
        if(chunk.len()+token.len()>16384) {chunks.push(chunk);chunk="";}
        chunk+=token;tokens++;
    }
    if(chunk.len()>0)chunks.push(chunk);
    return {Codec=1,Tokens=tokens,Chunks=chunks};
};
