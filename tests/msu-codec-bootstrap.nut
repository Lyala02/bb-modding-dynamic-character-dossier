// Actual installed MSU codec classes; only their host environment is supplied.
::MSU <- {Class={},System={},SystemID={Serialization=1},Exception={},Mod={Debug={isEnabled=function(k){return false;}},Serialization={isSavedVersionAtLeast=function(v,m){return true;}}},isBBObject=function(v){return typeof v=="table" && "getClassName" in v;}};
foreach(name in ["InvalidValue","InvalidType"]) ::MSU.Exception[name] <- function(v=null){return "Invalid MSU value: "+v;};
::MSU.requireOneFromTypes <- function(types,value){if(types.find(typeof value)==null) throw "Unexpected type "+typeof value;};
foreach(pair in [["Array","array"],["Table","table"],["Int","integer"],["String","string"],["Bool","bool"]]) {
    local type=pair[1];::MSU["require"+pair[0]] <- function(v){if(typeof v!=type)throw "Expected "+type;};
}
::MSU.requireInstanceOf <- function(c,v){if(!(v instanceof c))throw "Unexpected class";};
::MSU.Class.System <- class {constructor(id){}};
local reference="C:/path/to/reference/dossier/msu/msu/";
dofile(reference+"classes/enum.nut");dofile(reference+"utils/serialization.nut");
foreach(file in ["metadata_emulator","serialization_types/abstract_data","serialization_types/primitive_data","serialization_types/array_data","serialization_types/table_data","serialization_types/serialization_data","serde_emulator","serialization_emulator","deserialization_emulator","flag_serde_emulator","flag_serialization_emulator","flag_deserialization_emulator","serialization_system"])
    dofile(reference+"systems/serialization/"+file+".nut");
::MSU.System.Serialization <- ::MSU.Class.SerializationSystem();
local meta=::MSU.Class.MetaDataEmulator();
::MSU.System.Serialization.SerializationMetaData=meta;
::MSU.System.Serialization.DeserializationMetaData=meta;
::CodecTestMod <- {getID=function(){return "mod_dynamic_character_dossier";}};
::CodecTestSerialization <- {
    flagSerialize=function(id,value,flags){::MSU.System.Serialization.flagSerialize(::CodecTestMod,id,value,flags);},
    flagDeserialize=function(id,fallback,object,flags){return ::MSU.System.Serialization.flagDeserialize(::CodecTestMod,id,fallback,object,flags);}
};
