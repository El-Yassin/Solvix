// NV63: a sent asset can never be emptied into a «closed room» record; a closed-room record never receives an asset;
// a record stuck that way on a phone is restored from the last server copy before syncing.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:1280,height:900},permissions:['geolocation'],geolocation:{latitude:26.33,longitude:43.97}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.accept());
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U);await p.waitForSelector('#employee-id');await p.fill('#employee-id','22912');await p.click('button[type=submit]');await p.waitForSelector('#screen-data');
 await p.click('#homeStart');await p.waitForSelector('#q');await p.fill('#q','الضياء');await p.waitForSelector('#res li');await p.click('#res li >> nth=0');
 await p.setInputFiles('#school-image',B+'/a.png');await p.click('#next');await p.waitForSelector('#floor-select');
 const room=async en=>{await p.selectOption('#floor-select','الأرضي');await p.selectOption('#room-number','1');const v=await p.$eval('#room-name',(s,en)=>[...s.options].find(o=>o.dataset.nameEn===en).value,en);await p.selectOption('#room-name',v)};
 await room('Closed room');await p.click('#submit-btn');await p.waitForSelector('#screen-success');
 const R=await p.evaluate(()=>{const c=curColl();return {id:c.id,sent:!!c.submitted_at,type:c.type_id}});ok(R.sent&&!R.type,'closed room saved as a finished record without an asset');
 // 2) the asset form never fills the closed-room record
 await p.evaluate(()=>location.hash='#asset');await p.waitForSelector('#floor-select');
 const n=await p.evaluate(id=>{const c=curColl();return {id:c.id,sent:!!c.submitted_at,closed:(S.collections.find(x=>x.id===id)||{}).type_id||null}},R.id);
 ok(n.id!==R.id&&!n.sent&&n.closed===null,'«جرد أصل» after a closed room opens a NEW record and asks for its room');
 // 1) an asset already sent in a closed room (made by the old bug) keeps its data when its location is saved again
 await p.evaluate(id=>{const c=S.collections.find(x=>x.id===id),T=S.types.find(t=>t.code)||S.types[0];Object.assign(c,{category_id:T.cat,type_id:T.id,quantity:1,condition_id:S.conditions[0].id});save('collections');setSess({coll:id});location.hash='#location'},R.id);
 await p.waitForSelector('#submit-btn');await p.click('#submit-btn');await p.waitForTimeout(600);
 ok(await p.evaluate(id=>!!S.collections.find(x=>x.id===id).type_id,R.id),'saving the location of a sent asset never empties it (no closed-room reset)');
 // 3) a record already stuck on a phone is restored from the last server copy before the sync
 const fixed=await p.evaluate(id=>{const c=S.collections.find(x=>x.id===id),server=JSON.stringify({id,type_id:c.type_id,category_id:c.category_id,submitted_at:c.submitted_at,quantity:1});
   Object.assign(c,{type_id:null,category_id:null,quantity:0});const on=Cloud.on,snap=Cloud.snap,touch=Cloud.touch;Cloud.on=true;Cloud.snap={collections:{[id]:server}};Cloud.touch=()=>{};
   let n;try{n=fix63()}finally{Cloud.on=on;Cloud.snap=snap;Cloud.touch=touch}return {n,type:!!c.type_id,q:c.quantity}},R.id);
 ok(fixed.n===1&&fixed.type&&fixed.q===1,'a stuck record is restored from the last server copy (the upload can continue)');
 ok(await p.evaluate(()=>fix63()===0),'nothing to restore without the cloud');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close()})().catch(e=>{console.error(e);process.exit(1)});
