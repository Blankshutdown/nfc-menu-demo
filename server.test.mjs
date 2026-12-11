import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {randomUUID} from 'node:crypto';
import {createServer} from './server.mjs';
test('network order lifecycle, auth, server pricing, persistence',async()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'safra-test-'));let app=createServer(dir);
 const start=async()=>{await new Promise(r=>app.server.listen(0,'127.0.0.1',r));return 'http://127.0.0.1:'+app.server.address().port;};
 const close=async()=>{app.server.closeAllConnections?.();await new Promise(r=>app.server.close(r));};
 let base=await start();
 try{
 const rpc=async(name,body,token)=>{const r=await fetch(base+'/rest/v1/rpc/'+name,{method:'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(body)});return {code:r.status,data:await r.json()};};
 const c=app.credentials(),id=randomUUID(),input={p_id:id,p_table:5,p_token:c.tables[5],p_items:[{id:'photo-1568901346375-23c9450c58cd',qty:2,price:1},{id:'photo-1534778101976-62847782c213',qty:1}]};
 assert.equal((await fetch(base+'/')).status,200);assert.equal((await fetch(base+'/.safra-local/state.json')).status,404);
 assert.match(await(await fetch(base+'/safra-config.js')).text(),/mode:"lan"/);
 assert.equal((await rpc('safra_submit_order',{...input,p_token:randomUUID()})).code,403);
 assert.equal((await rpc('safra_staff_orders',{})).code,401);
 assert.equal((await rpc('safra_submit_order',input)).data.total,7770);
 assert.equal((await rpc('safra_submit_order',input)).data.id,id);
 assert.equal((await rpc('safra_test_payment',{p_id:id})).code,409);
 const login=await fetch(base+'/auth/v1/token?grant_type=password',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email:c.email,password:c.password})});
 const token=(await login.json()).access_token;assert.ok(token);
 assert.equal((await rpc('safra_staff_orders',{},token)).data.length,1);
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_status:'ready'},token)).code,409);
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_status:'cooking'},token)).data.status,'cooking');
 assert.equal((await rpc('safra_order_status',{p_id:id})).data.status,'cooking');
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_paid:true},token)).code,400);
 assert.equal((await rpc('safra_test_payment',{p_id:id})).data.payment_status,'paid');
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_status:'cancelled'},token)).code,409);
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_status:'ready'},token)).data.status,'ready');
 assert.equal((await rpc('safra_staff_update',{p_id:id,p_status:'served'},token)).data.status,'served');
 await close();app=createServer(dir);base=await start();
 assert.equal((await rpc('safra_order_status',{p_id:id})).data.payment_status,'paid');
 assert.equal((await rpc('safra_staff_orders',{},token)).code,401);
 }finally{await close();fs.rmSync(dir,{recursive:true,force:true});}
});
