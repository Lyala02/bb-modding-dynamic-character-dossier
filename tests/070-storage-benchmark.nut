local root=vargv[0];::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/extensions","core/narrative","integration/archive_codec","integration/compact_codec"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,N=D.Narrative,E=D.Extensions;
E.provider("benchmark",true);E.Frozen=true;
local data=D.Store.newData(1,1,1,0,0,false),text="",name="";
for(local i=0;i<256;i++)text+="x";for(local i=0;i<80;i++)name+="n";
local started=clock();
for(local i=0;i<64;i++) {
    local people=[];for(local j=0;j<8;j++)people.push({UID=j+1,Role="participant",Name=name});
    N.record("benchmark",data,{Event="benchmark:event_"+i,Choice="benchmark:accepted",Instance="benchmark:one_story",Title="Benchmark",Text=text,Participants=people,Item="benchmark_sword"},i+1);
}
local elapsed=clock()-started,packet=D.CompactCodec.pack(data),bytes=0;
foreach(chunk in packet.Chunks)bytes+=chunk.len();
local restored=D.CompactCodec.unpack(packet);D.Store.restore(restored,1);
if(restored.StoryData.Outcomes.len()!=64 || restored.StoryData.Outcomes[63].Outcome.Participants.len()!=8)throw "Narrative storage roundtrip failed";
print("PASS storage070 outcomes=64 participants_per_outcome=8 bytes="+bytes+" tokens="+packet.Tokens+" recording_seconds="+elapsed+"\n");
