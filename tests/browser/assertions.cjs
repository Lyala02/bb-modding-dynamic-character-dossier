'use strict';
// Each suite counts executed assertions rather than estimated totals.
module.exports=function(){
 let count=0;
 const native=require('assert');
 const assert=new Proxy(native,{
  apply(target,thisArg,args){count++;return Reflect.apply(target,thisArg,args);},
  get(target,key){const value=Reflect.get(target,key);return typeof value==='function'?function(...args){count++;return Reflect.apply(value,target,args);}:value;}
 });
 return {assert,count:()=>count};
};
