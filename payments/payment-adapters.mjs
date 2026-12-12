// Server-only development adapter. Deliberately SANDBOX only, no production host.
// Caller must load order and payment attempt from trusted database, never request body.
const TOKEN="https://test-epay-oauth.epayment.kz/oauth2/token";
const API="https://test-epay-api.epayment.kz";
export const HALYK_SANDBOX_SCRIPT="https://test-epay.epayment.kz/payform/payment-api.js";
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const invoice=/^\d{6,15}$/;
const scope="webapi usermanagement email_send verification statement statistics payment";
function order(o){if(!o||!uuid.test(o.id)||!Number.isSafeInteger(o.total)||o.total<1||o.total>20000000||!["cooking","ready","served"].includes(o.status)||o.payment_status!=="unpaid")throw Error("Order not eligible for payment");return o}
function attempt(o,a){order(o);if(!a||a.orderId!==o.id||!invoice.test(a.invoiceId)||a.amount!==o.total||a.currency!=="KZT"||a.environment!=="sandbox")throw Error("Invalid payment attempt");return a}
function https(s){const u=new URL(s);if(u.protocol!=="https:"||u.username||u.password||u.port)throw Error("Invalid HTTPS URL");return u}
export function kaspiPaymentInstruction(o,merchantLink){
 order(o);const u=https(merchantLink);
 if(!(u.hostname==="kaspi.kz"||u.hostname.endsWith(".kaspi.kz")))throw Error("Not a Kaspi domain");
 return {provider:"kaspi",url:u.href,amount:o.total,currency:"KZT",reference:o.id.slice(0,8).toUpperCase(),confirmation:"manual_bank_reconciliation"};
}
export function validateManualReceipt(o,receipt){
 order(o);if(!receipt||receipt.amount!==o.total||receipt.currency!=="KZT"||typeof receipt.bankReference!=="string"||receipt.bankReference.trim().length<1||receipt.bankReference.length>120||receipt.staffVerified!==true)throw Error("Receipt not reconciled");
 // This validates the cashier's input; it does NOT verify the bank transaction.
 return {amount:o.total,reference:receipt.bankReference.trim(),confirmation:"staff_attestation_only"};
}
export function halykSandbox({clientId,clientSecret,terminal,callbackUrl,returnUrl,fetcher=fetch}){
 if(!clientId||!clientSecret||!uuid.test(terminal))throw Error("Sandbox credentials required");
 const callback=https(callbackUrl).href,back=https(returnUrl).href;
 async function json(url,opts){const r=await fetcher(url,{...opts,redirect:"error",signal:AbortSignal.timeout(12000)});if(!r.ok)throw Error("Bank request failed: "+r.status);return r.json()}
 async function token(extra={}){
   const body=new FormData();for(const [k,v] of Object.entries({grant_type:"client_credentials",scope,client_id:clientId,client_secret:clientSecret,terminal,...extra}))body.set(k,String(v));
   const result=await json(TOKEN,{method:"POST",body});if(typeof result.access_token!=="string"||!result.access_token)throw Error("Missing bank token");return result;
 }
 return {
  async prepare(o,a,language="rus"){
   attempt(o,a);if(typeof a.secretHash!=="string"||a.secretHash.length<32)throw Error("Missing random attempt secret");
   const auth=await token({invoiceID:a.invoiceId,secret_hash:a.secretHash,amount:a.amount,currency:"KZT",postLink:callback,failurePostLink:callback});
   return {environment:"sandbox",paymentObject:{invoiceId:a.invoiceId,backLink:back,failureBackLink:back,autoBackLink:true,postLink:callback,failurePostLink:callback,language:language==="kaz"?"kaz":"rus",description:"SAFRA TEST "+o.id.slice(0,8),terminal,amount:a.amount,currency:"KZT",auth}};
  },
  async check(o,a){
   attempt(o,a);const auth=await token();
   const x=await json(API+"/check-status/payment/transaction/"+a.invoiceId,{method:"GET",headers:{Authorization:"Bearer "+auth.access_token}});
   const t=x.transaction;
   if(String(x.resultCode)!=="100"||!t)return {environment:"sandbox",verified:false};
   const verified=t.statusName==="CHARGE"&&t.invoiceID===a.invoiceId&&t.terminalID===terminal&&t.currency==="KZT"&&typeof t.amount==="number"&&t.amount===a.amount&&typeof t.id==="string"&&uuid.test(t.id);
   // Never mark a real order paid from this adapter.
   return {environment:"sandbox",verified,transactionId:verified?t.id:null};
  }
 };
}
