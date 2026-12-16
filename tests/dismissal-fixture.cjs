// Native dismissal callback and owned-popup fixture. No gameplay/geometry simulation.
const fs=require('fs'),path=require('path'),assert=require('assert');
function create() {
const h=require('./ui-fixture.cjs').create({dismissal:true});
const {$,context:ctx,probe,fixture,screen,document,pending,vm,root,vanilla,timers}=h;
function request(method){let index=-1;for(let i=pending.length-1;i>=0;i--)if(pending[i].method===method){index=i;break;}assert(index!==-1,'expected '+method);return pending.splice(index,1)[0];}
function has(method){return pending.some(call=>call.method===method);}
function flushTimers(){while(timers.length)timers.shift()();}
function source(file){return fs.readFileSync(path.join(vanilla,file),'utf8');}
const nativeHeader=source('screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.js');
const start=nativeHeader.indexOf('self.mPayDismissalWage = false;'),endText='self.mCurrentPopupDialog.addPopupDialogContent(self.createDismissDialogContent(self.mCurrentPopupDialog));',end=nativeHeader.indexOf(endText,start);
assert(start!==-1&&end!==-1,'native Dismiss callback boundary');
vm.runInContext('window.nativeDismissClick=function(self){return function(){'+nativeHeader.slice(start,end+endText.length)+'};};',ctx);
function dismissal(defer=false){
  const f=fixture(),ds=new ctx.CharacterScreenDatasource();ds.mSQHandle='dismiss-handle';ds.mBrothersList=[f.brother];ds.mSelectedBrotherIndex=0;
  const native=ctx.CharacterScreenIdentifier.Entity.Character;
  f.brother[native.Key]={[native.Name]:'Hermann',dailyMoneyCost:10,daysWithCompany:42};
  const header={mDataSource:ds,mContainer:$('<div/>').appendTo($(screen)),mDismissButton:$('<div/>').appendTo($(screen)),mCurrentPopupDialog:null,
    createDismissDialogContent:ctx.CharacterScreenLeftPanelHeaderModule.prototype.createDismissDialogContent};
  ctx.window.nativeDismissClick(header)();if(!defer)flushTimers();
  const draft=ds.mDCDDismissDraft;return {f,ds,header,draft,input:draft.input,popup:header.mCurrentPopupDialog};
}
function type(f,text){f.input.val(text).trigger('input');}
function clickOK(f){f.popup.findPopupDialogOkButton().trigger('click');}
return {...h,ctx,dismissal,type,clickOK,request,has,flushTimers,source};
}
module.exports={create};
