// Runtime projection of compact directory rows and the unchanged native Fallen
// list. Queries never decode dossiers, write history or persist search state.
::DynamicCharacterDossier.ArchiveSearch <- {
    QueryLimit=120,scopes=["all","fallen","former"],sorts=["recent","name","kills","battles","service","level"],
    text=function(value,key,fallback="") {return typeof value=="table" && key in value && typeof value[key]=="string" ? value[key] : fallback;},
    number=function(value,key) {return typeof value=="table" && key in value && typeof value[key]=="integer" && value[key]>=0 ? value[key] : null;},
    nativeDay=function(value) {
        local raw=this.number(value,"Time");
        // Native obituary Time is the zero-based world day. Dossier departure
        // days and UI labels use the displayed day; do not change the fingerprint.
        return raw!=null && raw<=2147483646 ? raw+1 : null;
    },
    queryText=function(value) {
        if(typeof value!="string" || value.len()>this.QueryLimit)return null;
        local start=0,end=value.len();while(start<end && value[start]==32)start++;while(end>start && value[end-1]==32)end--;
        local result=value.slice(start,end);
        // Reuse strict UTF-8 paragraph validation, with an empty query allowed.
        if(result.len()>0 && !::DynamicCharacterDossier.Records.validText(result))return null;
        return result;
    },
    service=function(a,uid) {
        local state=a.PageState,key=uid.tostring();
        return "ServiceDays" in state && typeof state.ServiceDays=="table" && key in state.ServiceDays
            && typeof state.ServiceDays[key]=="integer" && state.ServiceDays[key]>=0 ? state.ServiceDays[key] : null;
    },
    row=function(summary,kind,service=null) {
        return {Kind=kind,UID=summary.UID,NativeIndex=null,HasDossier=true,Name=this.text(summary,"Name"),Title=this.text(summary,"Title"),
            Day=this.number(summary,"Day"),Reason=this.text(summary,"Reason"),Kills=this.number(summary,"Kills"),Battles=this.number(summary,"Battles"),
            Level=this.number(summary,"Level"),ServiceDays=service,ServiceSource="dossier"};
    },
    rows=function(former,memorial,nativeRows) {
        local D=::DynamicCharacterDossier,P=D.ArchivePages,result=[],seen={};
        if(!P.isPaged(former) || !P.isPaged(memorial) || typeof nativeRows!="array")throw "Archive search requires ready directory owners";
        foreach(index,native in nativeRows) {
            local uid=D.MemorialArchive.rowUID(memorial,index,native),item=null;
            if(uid!=null && uid.tostring() in memorial.PageState.Index) {
                item=this.row(memorial.PageState.Index[uid.tostring()].Summary,"fallen",this.service(memorial,uid));seen[uid.tostring()] <- true;
            } else item={Kind="fallen",UID=null,NativeIndex=index,HasDossier=false,Name=this.text(native,"Name"),Title="",
                Day=this.nativeDay(native),Reason=this.text(native,"KilledBy"),Kills=this.number(native,"Kills"),Battles=this.number(native,"Battles"),
                Level=null,ServiceDays=this.number(native,"TimeWithCompany"),ServiceSource="native_obituary"};
            item.NativeIndex=index;result.push(item);
        }
        // Unlinked dossiers remain searchable. Never guess a native binding or
        // merge brothers because their names happen to match.
        foreach(uid in memorial.PageState.Order)if(!(uid.tostring() in seen))
            result.push(this.row(memorial.PageState.Index[uid.tostring()].Summary,"fallen",this.service(memorial,uid)));
        foreach(uid in former.PageState.Order)result.push(this.row(former.PageState.Index[uid.tostring()].Summary,"former",this.service(former,uid)));
        return result;
    },
    compareValue=function(a,b,descending=false) {
        if(a==null)return b==null ? 0 : 1;if(b==null)return -1;
        local order=a<b ? -1 : a>b ? 1 : 0;return descending ? -order : order;
    },
    utf8=function(code) {
        if(code<0x80)return format("%c",code);
        if(code<0x800)return format("%c%c",0xc0|(code>>6),0x80|(code&0x3f));
        if(code<0x10000)return format("%c%c%c",0xe0|(code>>12),0x80|((code>>6)&0x3f),0x80|(code&0x3f));
        return format("%c%c%c%c",0xf0|(code>>18),0x80|((code>>12)&0x3f),0x80|((code>>6)&0x3f),0x80|(code&0x3f));
    },
    caseFold=function(text) {
        local result="";
        for(local i=0;i<text.len();) {
            local start=i, lead=text[i++]&0xff;
            if(lead<0x80) {
                result+=lead>=65 && lead<=90 ? format("%c",lead+32) : text.slice(start,i);
                continue;
            }
            local count=lead>=0xc2 && lead<=0xdf ? 1 : lead>=0xe0 && lead<=0xef ? 2 : lead>=0xf0 && lead<=0xf4 ? 3 : 0;
            local code=lead & (0x7f>>(count+1)), valid=count>0 && i+count<=text.len();
            for(local offset=0;valid && offset<count;offset++) {
                local next=text[i+offset]&0xff;
                if((next&0xc0)!=0x80)valid=false;
                else code=(code<<6)|(next&0x3f);
            }
            if(!valid || count==2 && (code<0x800 || code>=0xd800 && code<=0xdfff) ||
                count==3 && (code<0x10000 || code>0x10ffff)) {
                result+=text.slice(start,i);
                continue;
            }
            i+=count;
            if(code in this.FoldExceptions) {
                foreach(mapped in this.FoldExceptions[code])result+=this.utf8(mapped);
                continue;
            }
            local folded=code;
            foreach(range in this.FoldRanges) {
                if(code<range[0])break;
                if(code<=range[1] && (code-range[0])%range[2]==0) { folded+=range[3];break; }
            }
            result+=folded==code ? text.slice(start,i) : this.utf8(folded);
        }
        return result;
    },
    page=function(former,memorial,nativeRows,query,scope,sort,offset=0,limit=50) {
        local normalized=this.queryText(query);
        if(normalized==null || this.scopes.find(scope)==null || this.sorts.find(sort)==null
            || typeof offset!="integer" || offset<0 || typeof limit!="integer" || limit<1 || limit>50)throw "Invalid archive search request";
        local needle=this.caseFold(normalized),matches=[],nameKeys={};
        foreach(item in this.rows(former,memorial,nativeRows)) {
            if(scope!="all" && item.Kind!=scope)continue;
            local name=item.Name+" "+item.Title;
            if(needle.len()>0 && this.caseFold(name+" "+item.Reason).find(needle)==null)continue;
            if(sort=="name")nameKeys[item]<-this.caseFold(name);
            matches.push(item);
        }
        local self=this;
        matches.sort(function(a,b) {
            local field=sort=="recent" ? "Day" : sort=="service" ? "ServiceDays" : sort=="level" ? "Level" : sort=="kills" ? "Kills" : "Battles";
            local compared=sort=="name" ? self.compareValue(nameKeys[a],nameKeys[b]) : self.compareValue(a[field],b[field],true);
            if(compared!=0)return compared;compared=self.compareValue(a.Kind,b.Kind);if(compared!=0)return compared;
            // Stable dossier UID; legacy rows keep their exact native index.
            compared=self.compareValue(a.UID,b.UID);if(compared!=0)return compared;return self.compareValue(a.NativeIndex,b.NativeIndex);
        });
        local total=matches.len(),rows=[];for(local i=offset;i<total && rows.len()<limit;i++)rows.push(matches[i]);
        return {Query=normalized,Scope=scope,Sort=sort,Offset=offset,Limit=limit,Total=total,Rows=rows};
    }
};

// Unicode 16.0.0 default case folding, compressed as start/end/step/offset.
// Generated from Python str.casefold(). Sparse and multi-code-point rows remain explicit.
::DynamicCharacterDossier.ArchiveSearch.FoldRanges <- [
    [0xc0,0xd6,1,32],
    [0xd8,0xde,1,32],
    [0x100,0x12e,2,1],
    [0x132,0x136,2,1],
    [0x139,0x147,2,1],
    [0x14a,0x176,2,1],
    [0x179,0x17d,2,1],
    [0x1a0,0x1a4,2,1],
    [0x1cb,0x1db,2,1],
    [0x1de,0x1ee,2,1],
    [0x1f8,0x21e,2,1],
    [0x222,0x232,2,1],
    [0x246,0x24e,2,1],
    [0x388,0x38a,1,37],
    [0x391,0x3a1,1,32],
    [0x3a3,0x3ab,1,32],
    [0x3d8,0x3ee,2,1],
    [0x3fd,0x3ff,1,-130],
    [0x400,0x40f,1,80],
    [0x410,0x42f,1,32],
    [0x460,0x480,2,1],
    [0x48a,0x4be,2,1],
    [0x4c1,0x4cd,2,1],
    [0x4d0,0x52e,2,1],
    [0x531,0x556,1,48],
    [0x10a0,0x10c5,1,7264],
    [0x13f8,0x13fd,1,-8],
    [0x1c90,0x1cba,1,-3008],
    [0x1cbd,0x1cbf,1,-3008],
    [0x1e00,0x1e94,2,1],
    [0x1ea0,0x1efe,2,1],
    [0x1f08,0x1f0f,1,-8],
    [0x1f18,0x1f1d,1,-8],
    [0x1f28,0x1f2f,1,-8],
    [0x1f38,0x1f3f,1,-8],
    [0x1f48,0x1f4d,1,-8],
    [0x1f59,0x1f5f,2,-8],
    [0x1f68,0x1f6f,1,-8],
    [0x1fc8,0x1fcb,1,-86],
    [0x2160,0x216f,1,16],
    [0x24b6,0x24cf,1,26],
    [0x2c00,0x2c2f,1,48],
    [0x2c67,0x2c6b,2,1],
    [0x2c80,0x2ce2,2,1],
    [0xa640,0xa66c,2,1],
    [0xa680,0xa69a,2,1],
    [0xa722,0xa72e,2,1],
    [0xa732,0xa76e,2,1],
    [0xa77e,0xa786,2,1],
    [0xa796,0xa7a8,2,1],
    [0xa7b4,0xa7c2,2,1],
    [0xa7d6,0xa7da,2,1],
    [0xab70,0xabbf,1,-38864],
    [0xff21,0xff3a,1,32],
    [0x10400,0x10427,1,40],
    [0x104b0,0x104d3,1,40],
    [0x10570,0x1057a,1,39],
    [0x1057c,0x1058a,1,39],
    [0x1058c,0x10592,1,39],
    [0x10c80,0x10cb2,1,64],
    [0x10d50,0x10d65,1,32],
    [0x118a0,0x118bf,1,32],
    [0x16e40,0x16e5f,1,32],
    [0x1e900,0x1e921,1,34],
];
::DynamicCharacterDossier.ArchiveSearch.FoldExceptions <- {
    [0xb5]=[0x3bc],
    [0xdf]=[0x73,0x73],
    [0x130]=[0x69,0x307],
    [0x149]=[0x2bc,0x6e],
    [0x178]=[0xff],
    [0x17f]=[0x73],
    [0x181]=[0x253],
    [0x182]=[0x183],
    [0x184]=[0x185],
    [0x186]=[0x254],
    [0x187]=[0x188],
    [0x189]=[0x256],
    [0x18a]=[0x257],
    [0x18b]=[0x18c],
    [0x18e]=[0x1dd],
    [0x18f]=[0x259],
    [0x190]=[0x25b],
    [0x191]=[0x192],
    [0x193]=[0x260],
    [0x194]=[0x263],
    [0x196]=[0x269],
    [0x197]=[0x268],
    [0x198]=[0x199],
    [0x19c]=[0x26f],
    [0x19d]=[0x272],
    [0x19f]=[0x275],
    [0x1a6]=[0x280],
    [0x1a7]=[0x1a8],
    [0x1a9]=[0x283],
    [0x1ac]=[0x1ad],
    [0x1ae]=[0x288],
    [0x1af]=[0x1b0],
    [0x1b1]=[0x28a],
    [0x1b2]=[0x28b],
    [0x1b3]=[0x1b4],
    [0x1b5]=[0x1b6],
    [0x1b7]=[0x292],
    [0x1b8]=[0x1b9],
    [0x1bc]=[0x1bd],
    [0x1c4]=[0x1c6],
    [0x1c5]=[0x1c6],
    [0x1c7]=[0x1c9],
    [0x1c8]=[0x1c9],
    [0x1ca]=[0x1cc],
    [0x1f0]=[0x6a,0x30c],
    [0x1f1]=[0x1f3],
    [0x1f2]=[0x1f3],
    [0x1f4]=[0x1f5],
    [0x1f6]=[0x195],
    [0x1f7]=[0x1bf],
    [0x220]=[0x19e],
    [0x23a]=[0x2c65],
    [0x23b]=[0x23c],
    [0x23d]=[0x19a],
    [0x23e]=[0x2c66],
    [0x241]=[0x242],
    [0x243]=[0x180],
    [0x244]=[0x289],
    [0x245]=[0x28c],
    [0x345]=[0x3b9],
    [0x370]=[0x371],
    [0x372]=[0x373],
    [0x376]=[0x377],
    [0x37f]=[0x3f3],
    [0x386]=[0x3ac],
    [0x38c]=[0x3cc],
    [0x38e]=[0x3cd],
    [0x38f]=[0x3ce],
    [0x390]=[0x3b9,0x308,0x301],
    [0x3b0]=[0x3c5,0x308,0x301],
    [0x3c2]=[0x3c3],
    [0x3cf]=[0x3d7],
    [0x3d0]=[0x3b2],
    [0x3d1]=[0x3b8],
    [0x3d5]=[0x3c6],
    [0x3d6]=[0x3c0],
    [0x3f0]=[0x3ba],
    [0x3f1]=[0x3c1],
    [0x3f4]=[0x3b8],
    [0x3f5]=[0x3b5],
    [0x3f7]=[0x3f8],
    [0x3f9]=[0x3f2],
    [0x3fa]=[0x3fb],
    [0x4c0]=[0x4cf],
    [0x587]=[0x565,0x582],
    [0x10c7]=[0x2d27],
    [0x10cd]=[0x2d2d],
    [0x1c80]=[0x432],
    [0x1c81]=[0x434],
    [0x1c82]=[0x43e],
    [0x1c83]=[0x441],
    [0x1c84]=[0x442],
    [0x1c85]=[0x442],
    [0x1c86]=[0x44a],
    [0x1c87]=[0x463],
    [0x1c88]=[0xa64b],
    [0x1c89]=[0x1c8a],
    [0x1e96]=[0x68,0x331],
    [0x1e97]=[0x74,0x308],
    [0x1e98]=[0x77,0x30a],
    [0x1e99]=[0x79,0x30a],
    [0x1e9a]=[0x61,0x2be],
    [0x1e9b]=[0x1e61],
    [0x1e9e]=[0x73,0x73],
    [0x1f50]=[0x3c5,0x313],
    [0x1f52]=[0x3c5,0x313,0x300],
    [0x1f54]=[0x3c5,0x313,0x301],
    [0x1f56]=[0x3c5,0x313,0x342],
    [0x1f80]=[0x1f00,0x3b9],
    [0x1f81]=[0x1f01,0x3b9],
    [0x1f82]=[0x1f02,0x3b9],
    [0x1f83]=[0x1f03,0x3b9],
    [0x1f84]=[0x1f04,0x3b9],
    [0x1f85]=[0x1f05,0x3b9],
    [0x1f86]=[0x1f06,0x3b9],
    [0x1f87]=[0x1f07,0x3b9],
    [0x1f88]=[0x1f00,0x3b9],
    [0x1f89]=[0x1f01,0x3b9],
    [0x1f8a]=[0x1f02,0x3b9],
    [0x1f8b]=[0x1f03,0x3b9],
    [0x1f8c]=[0x1f04,0x3b9],
    [0x1f8d]=[0x1f05,0x3b9],
    [0x1f8e]=[0x1f06,0x3b9],
    [0x1f8f]=[0x1f07,0x3b9],
    [0x1f90]=[0x1f20,0x3b9],
    [0x1f91]=[0x1f21,0x3b9],
    [0x1f92]=[0x1f22,0x3b9],
    [0x1f93]=[0x1f23,0x3b9],
    [0x1f94]=[0x1f24,0x3b9],
    [0x1f95]=[0x1f25,0x3b9],
    [0x1f96]=[0x1f26,0x3b9],
    [0x1f97]=[0x1f27,0x3b9],
    [0x1f98]=[0x1f20,0x3b9],
    [0x1f99]=[0x1f21,0x3b9],
    [0x1f9a]=[0x1f22,0x3b9],
    [0x1f9b]=[0x1f23,0x3b9],
    [0x1f9c]=[0x1f24,0x3b9],
    [0x1f9d]=[0x1f25,0x3b9],
    [0x1f9e]=[0x1f26,0x3b9],
    [0x1f9f]=[0x1f27,0x3b9],
    [0x1fa0]=[0x1f60,0x3b9],
    [0x1fa1]=[0x1f61,0x3b9],
    [0x1fa2]=[0x1f62,0x3b9],
    [0x1fa3]=[0x1f63,0x3b9],
    [0x1fa4]=[0x1f64,0x3b9],
    [0x1fa5]=[0x1f65,0x3b9],
    [0x1fa6]=[0x1f66,0x3b9],
    [0x1fa7]=[0x1f67,0x3b9],
    [0x1fa8]=[0x1f60,0x3b9],
    [0x1fa9]=[0x1f61,0x3b9],
    [0x1faa]=[0x1f62,0x3b9],
    [0x1fab]=[0x1f63,0x3b9],
    [0x1fac]=[0x1f64,0x3b9],
    [0x1fad]=[0x1f65,0x3b9],
    [0x1fae]=[0x1f66,0x3b9],
    [0x1faf]=[0x1f67,0x3b9],
    [0x1fb2]=[0x1f70,0x3b9],
    [0x1fb3]=[0x3b1,0x3b9],
    [0x1fb4]=[0x3ac,0x3b9],
    [0x1fb6]=[0x3b1,0x342],
    [0x1fb7]=[0x3b1,0x342,0x3b9],
    [0x1fb8]=[0x1fb0],
    [0x1fb9]=[0x1fb1],
    [0x1fba]=[0x1f70],
    [0x1fbb]=[0x1f71],
    [0x1fbc]=[0x3b1,0x3b9],
    [0x1fbe]=[0x3b9],
    [0x1fc2]=[0x1f74,0x3b9],
    [0x1fc3]=[0x3b7,0x3b9],
    [0x1fc4]=[0x3ae,0x3b9],
    [0x1fc6]=[0x3b7,0x342],
    [0x1fc7]=[0x3b7,0x342,0x3b9],
    [0x1fcc]=[0x3b7,0x3b9],
    [0x1fd2]=[0x3b9,0x308,0x300],
    [0x1fd3]=[0x3b9,0x308,0x301],
    [0x1fd6]=[0x3b9,0x342],
    [0x1fd7]=[0x3b9,0x308,0x342],
    [0x1fd8]=[0x1fd0],
    [0x1fd9]=[0x1fd1],
    [0x1fda]=[0x1f76],
    [0x1fdb]=[0x1f77],
    [0x1fe2]=[0x3c5,0x308,0x300],
    [0x1fe3]=[0x3c5,0x308,0x301],
    [0x1fe4]=[0x3c1,0x313],
    [0x1fe6]=[0x3c5,0x342],
    [0x1fe7]=[0x3c5,0x308,0x342],
    [0x1fe8]=[0x1fe0],
    [0x1fe9]=[0x1fe1],
    [0x1fea]=[0x1f7a],
    [0x1feb]=[0x1f7b],
    [0x1fec]=[0x1fe5],
    [0x1ff2]=[0x1f7c,0x3b9],
    [0x1ff3]=[0x3c9,0x3b9],
    [0x1ff4]=[0x3ce,0x3b9],
    [0x1ff6]=[0x3c9,0x342],
    [0x1ff7]=[0x3c9,0x342,0x3b9],
    [0x1ff8]=[0x1f78],
    [0x1ff9]=[0x1f79],
    [0x1ffa]=[0x1f7c],
    [0x1ffb]=[0x1f7d],
    [0x1ffc]=[0x3c9,0x3b9],
    [0x2126]=[0x3c9],
    [0x212a]=[0x6b],
    [0x212b]=[0xe5],
    [0x2132]=[0x214e],
    [0x2183]=[0x2184],
    [0x2c60]=[0x2c61],
    [0x2c62]=[0x26b],
    [0x2c63]=[0x1d7d],
    [0x2c64]=[0x27d],
    [0x2c6d]=[0x251],
    [0x2c6e]=[0x271],
    [0x2c6f]=[0x250],
    [0x2c70]=[0x252],
    [0x2c72]=[0x2c73],
    [0x2c75]=[0x2c76],
    [0x2c7e]=[0x23f],
    [0x2c7f]=[0x240],
    [0x2ceb]=[0x2cec],
    [0x2ced]=[0x2cee],
    [0x2cf2]=[0x2cf3],
    [0xa779]=[0xa77a],
    [0xa77b]=[0xa77c],
    [0xa77d]=[0x1d79],
    [0xa78b]=[0xa78c],
    [0xa78d]=[0x265],
    [0xa790]=[0xa791],
    [0xa792]=[0xa793],
    [0xa7aa]=[0x266],
    [0xa7ab]=[0x25c],
    [0xa7ac]=[0x261],
    [0xa7ad]=[0x26c],
    [0xa7ae]=[0x26a],
    [0xa7b0]=[0x29e],
    [0xa7b1]=[0x287],
    [0xa7b2]=[0x29d],
    [0xa7b3]=[0xab53],
    [0xa7c4]=[0xa794],
    [0xa7c5]=[0x282],
    [0xa7c6]=[0x1d8e],
    [0xa7c7]=[0xa7c8],
    [0xa7c9]=[0xa7ca],
    [0xa7cb]=[0x264],
    [0xa7cc]=[0xa7cd],
    [0xa7d0]=[0xa7d1],
    [0xa7dc]=[0x19b],
    [0xa7f5]=[0xa7f6],
    [0xfb00]=[0x66,0x66],
    [0xfb01]=[0x66,0x69],
    [0xfb02]=[0x66,0x6c],
    [0xfb03]=[0x66,0x66,0x69],
    [0xfb04]=[0x66,0x66,0x6c],
    [0xfb05]=[0x73,0x74],
    [0xfb06]=[0x73,0x74],
    [0xfb13]=[0x574,0x576],
    [0xfb14]=[0x574,0x565],
    [0xfb15]=[0x574,0x56b],
    [0xfb16]=[0x57e,0x576],
    [0xfb17]=[0x574,0x56d],
    [0x10594]=[0x105bb],
    [0x10595]=[0x105bc],
};
