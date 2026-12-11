// SAFRA network demo. Node >=18; no dependencies. Trusted LAN only; no real payments.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
const root=path.dirname(fileURLToPath(import.meta.url));
const api=fs.readFileSync(path.join(root,'order-system.js'),'utf8');
const catalog=JSON.parse(api.match(/const catalog=(\[[^\n]+\]);/)[1]);
const menu=new Map(catalog.map(d=>[d.id,d]));
const next={new:['cooking','cancelled'],cooking:['ready','cancelled'],ready:['served','cancelled'],served:[],cancelled:[]};
const uid=x=>typeof x==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(x);
const err=(code,msg)=>{throw Object.assign(new Error(msg),{code});};
const same=(a,b)=>typeof a==='string'&&typeof b==='string'&&Buffer.byteLength(a)===Buffer.byteLength(b)&&crypto.timingSafeEqual(Buffer.from(a),Buffer.from(b));
function rows(items){if(!Array.isArray(items)||!items.length||items.length>menu.size)err(400,'Invalid items');let count=0;const seen=new Set();const result=items.map(x=>{const d=menu.get(x?.id);if(!d||seen.has(x.id)||!Number.isInteger(x.qty)||x.qty<1||x.qty>20)err(400,'Invalid item');seen.add(x.id);count+=x.qty;return {...d,qty:x.qty};});if(count>20)err(400,'Maximum 20 portions');return result.sort((a,b)=>a.id.localeCompare(b.id));}
export function createServer(dir=path.join(root,'.safra-local')){
 fs.mkdirSync(dir,{recursive:true,mode:0o700});const file=path.join(dir,'state.json');
 let db=fs.existsSync(file)?JSON.parse(fs.readFileSync(file,'utf8')):{password:crypto.randomBytes(12).toString('base64url'),tables:Object.fromEntries(Array.from({length:10},(_,i)=>[i+1,crypto.randomUUID()])),orders:[]};
 const save=d=>{fs.writeFileSync(file+'.tmp',JSON.stringify(d),{mode:0o600});fs.renameSync(file+'.tmp',file);db=d;};save(db);
 const sessions=new Map(),limits=new Map();
 function limit(k,n){const now=Date.now();if(limits.size>10000){for(const [key,v] of limits)if(v.end<now)limits.delete(key);if(limits.size>10000)err(429,'Too many requests');}let v=limits.get(k);if(!v||v.end<now)v={n:0,end:now+60000};limits.set(k,v);if(++v.n>n)err(429,'Too many requests');}
 function staff(req){const t=(req.headers.authorization||'').replace(/^Bearer /,'');if(!sessions.has(t)||sessions.get(t)<Date.now()){sessions.delete(t);err(401,'Login required');}return t;}
 function get(id){if(!uid(id))err(400,'Invalid id');return db.orders.find(o=>o.id===id)||null;}
 function update(id,fn){const o=get(id);if(!o)err(404,'Not found');const result={...o};fn(result);save({...db,orders:db.orders.map(x=>x.id===id?result:x)});return result;}
 function json(res,code,value){res.writeHead(code,{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});res.end(JSON.stringify(value));}
 async function body(req){if(!/^application\/json(?:;|$)/i.test(req.headers['content-type']||''))err(415,'JSON required');let s='';for await(const c of req){s+=c;if(Buffer.byteLength(s)>16384)err(413,'Too large');}let b;try{b=JSON.parse(s)}catch{err(400,'Invalid JSON')}if(!b||typeof b!=='object'||Array.isArray(b))err(400,'Invalid body');return b;}
 const server=http.createServer(async(req,res)=>{try{
 const u=new URL(req.url,'http://localhost'),ip=req.socket.remoteAddress||'unknown';
 if(req.method==='GET'){
  if(u.pathname==='/safra-config.js'){res.writeHead(200,{'Content-Type':'application/javascript; charset=utf-8','Cache-Control':'no-store'});return res.end('window.SAFRA_CONFIG={mode:"lan",kaspiPayUrl:""};');}
  const allow={'/':'index.html','/index.html':'index.html','/kitchen.html':'kitchen.html','/order-system.js':'order-system.js'};
  if(!Object.hasOwn(allow,u.pathname))err(404,'Not found');const name=allow[u.pathname],content=fs.readFileSync(path.join(root,name));res.writeHead(200,{'Content-Type':name.endsWith('.js')?'application/javascript; charset=utf-8':'text/html; charset=utf-8','Cache-Control':'no-store','Referrer-Policy':'no-referrer','X-Content-Type-Options':'nosniff'});return res.end(content);
 }
 if(req.method!=='POST')err(405,'Method not allowed');if(req.headers.origin&&req.headers.origin!=='http://'+req.headers.host)err(403,'Origin denied');limit('ip:'+ip,240);
 const b=await body(req);
 if(u.pathname==='/auth/v1/token'){limit('login:'+ip,8);if(b.email!=='staff@safra.local'||!same(b.password,db.password))err(401,'Invalid login');for(const [k,v] of sessions)if(v<Date.now())sessions.delete(k);const token=crypto.randomBytes(32).toString('base64url');sessions.set(token,Date.now()+28800000);return json(res,200,{access_token:token});}
 if(!u.pathname.startsWith('/rest/v1/rpc/'))err(404,'Unknown endpoint');let value;
 switch(u.pathname.split('/').pop()){
 case 'safra_submit_order':{
  const {p_id:id,p_table:table,p_token:token,p_items:items}=b;if(!uid(id)||!Number.isInteger(table)||!Object.hasOwn(db.tables,table)||!same(token,db.tables[table]))err(403,'Invalid table');
  const r=rows(items),old=get(id);if(old){if(old.table_no!==table||JSON.stringify(old.items)!==JSON.stringify(r))err(409,'Conflicting order');value=old;break;}
  limit('table:'+table,8);if(db.orders.length>=2000||db.orders.filter(o=>o.table_no===table&&!['served','cancelled'].includes(o.status)).length>=10)err(429,'Order limit');
  value={id,table_no:table,items:r,total:r.reduce((n,x)=>n+x.price*x.qty,0),status:'new',payment_status:'unpaid',created_at:new Date().toISOString()};save({...db,orders:[value,...db.orders]});break;}
 case 'safra_order_status':value=get(b.p_id);break;
 case 'safra_staff_orders':staff(req);value=db.orders;break;
 case 'safra_staff_update':staff(req);if(b.p_paid)err(400,'Real payments disabled');value=update(b.p_id,o=>{if(!next[o.status]?.includes(b.p_status)||(b.p_status==='cancelled'&&o.payment_status==='paid'))err(409,'Invalid transition');o.status=b.p_status;});break;
 case 'safra_test_payment':value=update(b.p_id,o=>{if(!['cooking','ready','served'].includes(o.status))err(409,'Not accepted');o.payment_status='paid';});break;
 case 'safra_logout':sessions.delete(staff(req));value={ok:true};break;
 default:err(404,'Unknown endpoint');
 }return json(res,200,value);
 }catch(e){if(!e.code||typeof e.code!=='number')console.error(e.message);if(!res.headersSent)json(res,typeof e.code==='number'?e.code:500,{error:typeof e.code==='number'?e.message:'Internal error'});else res.end();}});
 server.requestTimeout=15000;server.headersTimeout=10000;
 return {server,credentials:()=>({email:'staff@safra.local',password:db.password,tables:{...db.tables}})};
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const port=Number(process.env.PORT||8080),{server,credentials}=createServer();
 server.listen(port,'0.0.0.0',()=>{const c=credentials();console.log('\nSAFRA NETWORK DEMO — TEST PAYMENTS ONLY\nTrusted private Wi-Fi only. Never expose this server to the internet.\nKitchen: http://localhost:'+port+'/kitchen.html\nLogin: '+c.email+'\nPassword: '+c.password+'\n');for(const a of Object.values(os.networkInterfaces()).flat().filter(x=>x&&x.family==='IPv4'&&!x.internal)){console.log('Kitchen: http://'+a.address+':'+port+'/kitchen.html');console.log('Guest / table 5: http://'+a.address+':'+port+'/?table=5&token='+c.tables[5]);}console.log('\nKeep this window open. Ctrl+C to stop.');});
}
