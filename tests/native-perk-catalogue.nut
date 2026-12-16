// Execute the installed native tree, retaining its real IDs, rows and images.
// Label stand-ins avoid copying the game's prose into a public fixture.
local labels={};labels.setdelegate({_get=function(key){return key;}});
::Const <- {Strings={PerkName=labels,PerkDescription=labels}};
dofile(vargv[0]);
function quoted(value){local out="\"";foreach(ch in value){if(ch==34 || ch==92)out+="\\";out+=ch.tochar();}return out+"\"";}
print("[");
foreach(index,row in ::Const.Perks.Perks){if(index>0)print(",");print("[");
    foreach(i,perk in row){if(i>0)print(",");print("{");local first=true;
        foreach(key in ["ID","Name","Tooltip","Icon","IconDisabled","Row","Unlocks"]){if(!first)print(",");first=false;
            print(quoted(key)+":"+(typeof perk[key]=="string" ? quoted(perk[key]):perk[key].tostring()));}
        print("}");}
    print("]");}
print("]\n");
