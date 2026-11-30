// Exercises PR12's exported seed against the repaired real APIs; never touches the operator demo.
import {readFile,writeFile} from 'node:fs/promises';import {resolve} from 'node:path';import {pathToFileURL} from 'node:url';import {randomBytes,createHash} from 'node:crypto';import {execFileSync} from 'node:child_process';import assert from 'node:assert/strict';
import {verifyPr10Resource} from '../backend/scripts/rehearsal-resource.mjs';
const [dir,seedFile,pinnedSha]=process.argv.slice(2);assert.match(pinnedSha,/^[a-f0-9]{64}$/);assert.equal(createHash('sha256').update(await readFile(seedFile)).digest('hex'),pinnedSha);
const resource=JSON.parse(await readFile(resolve(dir,'pr10-resource.json'),'utf8'));
const docker=(...a)=>execFileSync('docker',['--context','desktop-linux',...a],{encoding:'utf8'}).trim();
assert.equal(JSON.parse(docker('context','inspect','desktop-linux'))[0].Endpoints.docker.Host,'npipe:////./pipe/dockerDesktopLinuxEngine');verifyPr10Resource(resource,JSON.parse(docker('inspect',resource.containerId))[0]);assert(process.env.PGPASSWORD);
const db=resource.databases[0],sql=q=>docker('exec','-e','PGPASSWORD',resource.containerId,'psql','-X','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-U','fitcenter_pr10_app','-d',db,'-c',q);
assert.equal(sql('SELECT current_user'),'fitcenter_pr10_app');
const {seed,properties}=await import(pathToFileURL(seedFile).href),f=properties(await readFile(resolve(dir,'demo-fixture.properties'),'utf8'));
assert.equal(f.historyDatabase,db);const key=(await readFile(resolve(dir,'mail-control.key'),'utf8')).trim();
const ledger=resolve(dir,'pr12-compat-state.private.json'),passwordFile=resolve(dir,'pr12-compat-password.private.json');let state,password;
try{state=JSON.parse(await readFile(ledger,'utf8'));password=JSON.parse(await readFile(passwordFile,'utf8')).password;}catch(e){if(e.code!=='ENOENT')throw e;state={format:1,run:resource.scope,scope:randomBytes(4).toString('hex'),status:'NEW',actors:[],plans:[],slots:[],bookings:[],renewals:[],renewalKeys:[],steps:[]};password=randomBytes(24).toString('base64url');await writeFile(ledger,JSON.stringify(state),{flag:'wx'});await writeFile(passwordFile,JSON.stringify({password}),{flag:'wx'});}
assert.equal(state.run,resource.scope);let requests=0;
const api=async(method,path,token,body,expected=200,headers={})=>{requests++;const r=await fetch('http://127.0.0.1:18096/api/v1'+path,{method,headers:{...headers,...(token?{Authorization:'Bearer '+token}:{}),...(body!==undefined?{'Content-Type':'application/json'}:{})},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(20000)});assert.equal(r.status,expected,method+' '+path+' unexpected HTTP status');return r.json();};
const takeOtp=async email=>{const r=await fetch('http://127.0.0.1:11046/take',{method:'POST',headers:{'Content-Type':'application/json','X-Test-Mail-Key':key},body:JSON.stringify({email}),signal:AbortSignal.timeout(10000)});assert.equal(r.status,200);return(await r.json()).otp;};
const save=()=>writeFile(ledger,JSON.stringify(state,null,2));
const before=sql("SELECT md5(string_agg(to_jsonb(t)::text,'' ORDER BY id)) FROM booking_policy t");
const counts=await seed({api,takeOtp,state,password,admin:{userId:f['admin.userId'],email:f['admin.email'],password:f['admin.password'],role:'ADMIN'},save});
assert.equal(before,sql("SELECT md5(string_agg(to_jsonb(t)::text,'' ORDER BY id)) FROM booking_policy t"));
const beforeReplay=sql("SELECT (SELECT count(*) FROM payment_transactions)||'|'||(SELECT count(*) FROM bookings)||'|'||(SELECT count(*) FROM membership_paid_periods)");
await seed({api,takeOtp,state,password,admin:{userId:f['admin.userId'],email:f['admin.email'],password:f['admin.password'],role:'ADMIN'},save});
assert.equal(beforeReplay,sql("SELECT (SELECT count(*) FROM payment_transactions)||'|'||(SELECT count(*) FROM bookings)||'|'||(SELECT count(*) FROM membership_paid_periods)"));
const result={status:state.status,sourceSha256:pinnedSha,counts,requests,completeReplayReadOnly:true,existingPolicyPreserved:true,identity:'SYNTHETIC_ONLY',scope:resource.scope};
await writeFile(resolve(dir,'pr12-compat-results.private.json'),JSON.stringify(result,null,2));console.log(JSON.stringify(result));
