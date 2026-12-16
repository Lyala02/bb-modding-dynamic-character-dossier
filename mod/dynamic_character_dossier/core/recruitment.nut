// Plain historical context. A profession's biography is never hiring evidence.
::DynamicCharacterDossier.Recruitment <- {
    Keys=["Kind","SettlementID","Settlement","Region","Terrain","X","Y","Event","Title","Text","Owner"],
    function unknown(){return {Kind="unknown",SettlementID=0,Settlement="",Region="",Terrain="",X=0,Y=0,Event="",Title="",Text="",Owner=""};},
    function plainText(value,limit){
        if(typeof value!="string" || value.len()>limit)throw "Invalid recruitment text";
        for(local i=0;i<value.len();i++) {
            local c=value[i] & 0xff;
            local point=c,extra=0,minimum=0;
            if(c>=0xc2 && c<=0xdf){point=c & 0x1f;extra=1;minimum=0x80;}
            else if(c>=0xe0 && c<=0xef){point=c & 0x0f;extra=2;minimum=0x800;}
            else if(c>=0xf0 && c<=0xf4){point=c & 0x07;extra=3;minimum=0x10000;}
            else if(c>=0x80)throw "Recruitment text needs one plain paragraph";
            if(i+extra>=value.len())throw "Recruitment text needs one plain paragraph";
            for(local j=0;j<extra;j++) {
                local next=value[++i] & 0xff;
                if(next<0x80 || next>0xbf)throw "Recruitment text needs one plain paragraph";
                point=(point << 6) | (next & 0x3f);
            }
            if(point<minimum || point>0x10ffff || (point>=0xd800 && point<=0xdfff)
                || point<32 || (point>=0x7f && point<=0x9f) || point==0x2028 || point==0x2029)
                throw "Recruitment text needs one plain paragraph";
        }
        return value;
    },
    function validate(row){
        if(row==null)return null;
        if(typeof row!="table" || row.getdelegate()!=null || row.len()!=this.Keys.len())throw "Invalid recruitment context";
        foreach(key in this.Keys)if(!(key in row))throw "Missing recruitment field: "+key;
        if(["unknown","settlement","event","starting_company"].find(row.Kind)==null)throw "Invalid recruitment kind";
        foreach(key in ["SettlementID","X","Y"])if(typeof row[key]!="integer" || row[key]<0 || row[key]>2147483647)throw "Invalid recruitment coordinate/identity";
        foreach(key in ["Settlement","Region","Terrain","Event","Title","Text","Owner"]){
            local limit=key=="Text" ? 256:(["Event","Owner"].find(key)!=null ? 64:80);
            this.plainText(row[key],limit);
        }
        if(row.Kind=="settlement" && (row.SettlementID==0 || row.Settlement.len()==0))throw "Settlement recruitment requires a source town";
        if(row.Kind=="event" && (row.Event.len()==0 || row.Title.len()==0))throw "Event recruitment requires its story";
        return row;
    },
    function location(row){
        this.validate(row);if(row==null)return "Location not recorded";
        if(row.Kind=="settlement")return row.Settlement;
        if(row.Region.len()>0)return row.Region;
        return row.Terrain.len()>0 ? row.Terrain:"Location not recorded";
    },
    function describe(row){
        this.validate(row);if(row==null)return "Recruitment circumstances were not recorded.";
        local text=row.Kind=="settlement" ? "Hired at "+row.Settlement+"."
            : row.Kind=="event" ? "Joined during "+row.Title+(row.Region.len()>0 ? " in "+row.Region:"")+"."
            : row.Kind=="starting_company" ? "A founding member of the company."
            : row.Region.len()>0 ? "Joined in "+row.Region+".":"Joined the company; the circumstances were not recorded.";
        return text+(row.Text.len()>0 ? " "+row.Text:"");
    },
    function same(a,b){this.validate(a);this.validate(b);if(a==null || b==null)return a==b;
        foreach(key in this.Keys)if(a[key]!=b[key])return false;return true;}
};
