/* SAFRA order transport: local demo or explicitly configured Supabase backend. */
(function(g){
"use strict";
const config=g.SAFRA_CONFIG||{};
const catalog=[{"id":"photo-1528207776546-365bb710ee93","ru":"Панкейки с ягодами","kk":"Жидекті панкейк","price":2190},{"id":"photo-1525351484163-7529414344d8","ru":"Тост с авокадо","kk":"Авокадо қосылған тост","price":2490},{"id":"photo-1568901346375-23c9450c58cd","ru":"Бургер SAFRA","kk":"SAFRA бургері","price":3290},{"id":"photo-1574071318508-1cdbab80d002","ru":"Пицца Маргарита","kk":"Маргарита пиццасы","price":3890},{"id":"photo-1473093295043-cdd812d0e601","ru":"Паста с томатами","kk":"Қызанақ қосылған паста","price":2990},{"id":"photo-1512621776951-a57141f2eefd","ru":"Зелёный салат","kk":"Жасыл салат","price":2090},{"id":"photo-1540420773420-3366772f4999","ru":"Салат с авокадо","kk":"Авокадо салаты","price":2590},{"id":"photo-1533134242443-d4fd215305ad","ru":"Чизкейк","kk":"Чизкейк","price":1790},{"id":"photo-1578985545062-69928b1d9587","ru":"Шоколадный десерт","kk":"Шоколадты десерт","price":1890},{"id":"photo-1534778101976-62847782c213","ru":"Капучино","kk":"Капучино","price":1190},{"id":"photo-1513558161293-cdaf765edfdc","ru":"Домашний лимонад","kk":"Үй лимонады","price":1390}];
const byId=new Map(catalog.map(d=>[d.id,d]));
const lan=config.mode==="lan"&&!/\.github\.io$/i.test(g.location.hostname);
const live=(config.mode==="live"||lan)&&!/\.github\.io$/i.test(g.location.hostname);
const configured=lan||live&&/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(config.supabaseUrl||"")&&!!config.publishableKey;
const mode=live?"live":"demo";
const key="safra-kitchen-demo-v4";
const uuid=()=>{if(typeof g.crypto.randomUUID==="function")return g.crypto.randomUUID();const b=g.crypto.getRandomValues(new Uint8Array(16));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;const h=Array.from(b,x=>x.toString(16).padStart(2,"0")).join("");return h.slice(0,8)+"-"+h.slice(8,12)+"-"+h.slice(12,16)+"-"+h.slice(16,20)+"-"+h.slice(20);};
const validId=s=>typeof s==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);
const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const money=n=>Number(n).toLocaleString("ru-RU")+" ₸";
const states=["new","cooking","ready","served","cancelled"];
const nextStates={new:["cooking","cancelled"],cooking:["ready","cancelled"],ready:["served","cancelled"],served:[],cancelled:[]};
function normalize(items){
 if(!Array.isArray(items)||items.length<1||items.length>catalog.length)throw Error("Invalid items");
 const seen=new Set();let count=0;
 const rows=items.map(x=>{const d=byId.get(x.id);if(!d||seen.has(x.id)||!Number.isInteger(x.qty)||x.qty<1||x.qty>20)throw Error("Invalid item");seen.add(x.id);count+=x.qty;return {id:d.id,ru:d.ru,kk:d.kk,qty:x.qty,price:d.price};});
 if(count>20)throw Error("Maximum 20 portions");
 return rows.sort((a,b)=>a.id.localeCompare(b.id));
}
function demoRead(){try{const rows=JSON.parse(g.localStorage.getItem(key)||"[]");return Array.isArray(rows)?rows:[]}catch(e){return []}}
function demoWrite(rows){g.localStorage.setItem(key,JSON.stringify(rows));}
function ref(id){return String(id).slice(0,8).toUpperCase()}
function publicOrder(o){return {id:o.id,table_no:o.table_no,items:o.items,total:o.total,status:o.status,payment_status:o.payment_status,created_at:o.created_at}}
let staffToken="",staffRole="";
const cloud=live&&!lan;
async function request(path,body,token="",method="POST"){
 if(!configured)throw Error("Backend not configured");
 const controller=new AbortController();const timeout=setTimeout(()=>controller.abort(),12000);
 try{const headers={"Content-Type":"application/json"};if(!lan)headers.apikey=config.publishableKey;if(token)headers.Authorization="Bearer "+token;else if(!lan&&config.publishableKey.split(".").length===3)headers.Authorization="Bearer "+config.publishableKey;
 const res=await fetch((lan?"":config.supabaseUrl)+path,{method,headers,signal:controller.signal,...(method==="GET"?{}:{body:JSON.stringify(body)})});
 if(!res.ok)throw Error("HTTP "+res.status);return await res.json();}finally{clearTimeout(timeout)}
}
const rpc=(name,body,token)=>request("/rest/v1/rpc/"+name,body,token);
async function submit({id,table,token,items,expectedTotal}){
 if(cloud){if(!validId(id)||!validId(token)||!Number.isInteger(table)||table<1||table>100||!Number.isInteger(expectedTotal)||expectedTotal<1||!Array.isArray(items)||items.length<1||items.length>20)throw Error("Invalid order");return rpc("safra_submit_order_v6",{p_id:id,p_table:table,p_token:token,p_items:items,p_expected_total:expectedTotal});}
 const rows=normalize(items);
 if(!validId(id)||!Number.isInteger(table)||table<1||table>100)throw Error("Invalid table or order");
 if(live){if(!validId(token))throw Error("Invalid table token");return rpc("safra_submit_order",{p_id:id,p_table:table,p_token:token,p_items:rows.map(({id,qty})=>({id,qty}))});}
 const orders=demoRead();const previous=orders.find(o=>o.id===id);
 if(previous){if(previous.table_no!==table||JSON.stringify(previous.items)!==JSON.stringify(rows))throw Error("Conflicting order");return publicOrder(previous);}
 const order={id,table_no:table,items:rows,total:rows.reduce((n,x)=>n+x.price*x.qty,0),status:"new",payment_status:"unpaid",created_at:new Date().toISOString()};
 demoWrite([order,...orders].slice(0,100));return publicOrder(order);
}
async function status(id){if(!validId(id))throw Error("Invalid order");if(live)return rpc("safra_order_status",{p_id:id});const o=demoRead().find(x=>x.id===id);return o?publicOrder(o):null;}
async function login(email,password){if(!live)return true;const x=await request("/auth/v1/token?grant_type=password",{email,password});staffToken=x.access_token||"";if(!staffToken)throw Error("Sign in failed");try{staffRole=cloud?await rpc("safra_my_role",{},staffToken):"owner";if(!["owner","kitchen","cashier"].includes(staffRole))throw Error("Staff role required");await list();return true}catch(e){staffToken="";staffRole="";throw e}}
function logout(){const t=staffToken;staffToken="";staffRole="";if(lan&&t)rpc("safra_logout",{},t).catch(()=>{});}
async function list(){if(!live)return demoRead();if(!staffToken)throw Error("Sign in required");return rpc("safra_staff_orders",{},staffToken)}
async function transition(id,next){if(!validId(id)||!states.includes(next))throw Error("Invalid status");if(live){if(!staffToken)throw Error("Sign in required");return rpc("safra_staff_update",{p_id:id,p_status:next,p_paid:false,p_reference:null},staffToken);}
 const all=demoRead(),o=all.find(x=>x.id===id);if(!o||!nextStates[o.status]?.includes(next)||next==="cancelled"&&o.payment_status==="paid")throw Error("Invalid transition");o.status=next;demoWrite(all);return publicOrder(o);}
async function markPaid(id,reference){if(!validId(id)||typeof reference!=="string"||!reference.trim())throw Error("Reference required");if(live){if(!staffToken)throw Error("Sign in required");return rpc("safra_staff_update",{p_id:id,p_status:null,p_paid:true,p_reference:reference.trim()},staffToken);}
 const all=demoRead(),o=all.find(x=>x.id===id);if(!o||!["cooking","ready","served"].includes(o.status)||o.payment_status==="paid")throw Error("Not eligible");o.payment_status="paid";demoWrite(all);return publicOrder(o);}
async function demoPay(id){if(lan)return rpc("safra_test_payment",{p_id:id});if(live)throw Error("Demo only");return markPaid(id,"DEMO");}
function resetDemo(){if(live)throw Error("Demo only");demoWrite([]);}
function paymentUrl(){if(!configured||lan)return "";try{const u=new URL(config.kaspiPayUrl);return u.protocol==="https:"&&!u.username&&!u.password&&!u.port&&(u.hostname==="kaspi.kz"||u.hostname.endsWith(".kaspi.kz"))?u.href:""}catch(e){return ""}}
const ownerRpc=(name,body={})=>{if(!cloud||staffRole!=="owner"||!staffToken)throw Error("Owner login required");return rpc(name,body,staffToken);};
async function loadMenu(){if(!cloud)throw Error("Cloud mode required");return rpc("safra_public_menu",{});}
g.SAFRA={mode,lan,cloud,loadMenu,role:()=>staffRole,ownerMenu:()=>ownerRpc("safra_owner_menu"),saveMenu:item=>ownerRpc("safra_owner_save_menu",{p_item:item}),ownerTables:()=>ownerRpc("safra_owner_tables"),saveTable:(table,active,rotate=false)=>ownerRpc("safra_owner_save_table",{p_table:table,p_active:active,p_rotate:rotate}),testPayments:lan||!live,configured,catalog,uuid,validId,esc,money,ref,normalize,submit,status,login,logout,list,transition,markPaid,demoPay,resetDemo,paymentUrl,nextStates};
})(window);
