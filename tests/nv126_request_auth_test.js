// Regression: distinct authenticated/anonymous clients (the older UI mock shared localStorage).
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const source=fs.readFileSync(__dirname+'/../src/parts/nv125.js','utf8');
const files=fs.readFileSync(__dirname+'/../src/parts/nv126.js','utf8');
const calls=[];
const provider='https://provider.supabase.co';
let project=provider,allow=true;
const client=role=>({rpc:async(fn,args)=>{
  calls.push({role,fn,args});
  if(role==='authenticated'&&!allow)return {error:{message:'only the platform owner'}};
  return {data:role,error:null};
}});
const ctx=vm.createContext({
  SOLVIX_CFG:{url:provider},
  Cloud:{cfg:()=>({url:project}),sb:async()=>client('authenticated')},
  ct76Client:async()=>client('anon')
});
const start=source.indexOf('async function pc125Rpc(');
const end=source.indexOf('\n}',source.indexOf('async function rq125Rpc('))+2;
vm.runInContext(source.slice(start,end),ctx);
(async()=>{
  for(const fn of ['nv_price_public','nv_price_quote','nv_request_new','nv_request_view','nv_request_page','nv_request_update','nv_request_upload','nv_request_file_del']){
    assert.equal(await ctx.pc125Rpc(fn,{}),'anon');
  }
  for(const fn of ['nv_requests_list','nv_request_set','nv_request_file_get']){
    assert.equal(await ctx.rq125Rpc(fn,{test:1}),'authenticated');
    assert.equal(calls.at(-1).args.test,1);
  }
  assert.match(source,/rq125Rpc\('nv_requests_list'/);
  assert.match(source,/rq125Rpc\('nv_request_set'/);
  assert.match(files,/rq125Rpc\('nv_request_file_get'/);
  allow=false;
  await assert.rejects(ctx.rq125Rpc('nv_requests_list',{}),/only the platform owner/);
  project='https://customer.supabase.co';
  const count=calls.length;
  await assert.rejects(ctx.rq125Rpc('nv_requests_list',{}),/المشروع الرئيسي/);
  assert.equal(calls.length,count);
  assert.equal(await ctx.pc125Rpc('nv_price_public',{}),'anon');
  console.log('PASS: public RPCs stay anonymous; admin list, edit and download use authenticated provider; server denial and tenant mismatch preserved.');
})().catch(e=>{console.error(e);process.exitCode=1});
