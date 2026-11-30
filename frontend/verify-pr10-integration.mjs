// Real HTTP + PostgreSQL + original Web UI smoke, owned PR10 test target only.
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {resolve,sep} from 'node:path';import {pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';import {randomUUID,randomBytes} from 'node:crypto';import assert from 'node:assert/strict';
const dir=resolve(process.argv[2]||''),repo=resolve(import.meta.dirname,'..');
assert(dir.startsWith(resolve(process.env.LOCALAPPDATA,'Temp')+sep));assert(process.env.PGPASSWORD);
const resource=JSON.parse(await readFile(resolve(dir,'pr10-resource.json'),'utf8'));
const docker=(...a)=>execFileSync('docker',['--context','desktop-linux',...a],{encoding:'utf8'}).trim();
assert.equal(JSON.parse(docker('context','inspect','desktop-linux'))[0].Endpoints.docker.Host,'npipe:////./pipe/dockerDesktopLinuxEngine');
const instance=JSON.parse(docker('inspect',resource.containerId))[0];
assert.equal(instance.Id,resource.containerId);assert.equal(instance.Image,resource.image);
assert.equal(instance.Name,'/'+resource.container);assert.equal(instance.Config.Labels['fitcenter.scope'],resource.scope);assert.equal(instance.Config.Labels['fitcenter.task'],'pr10-20261130');
assert.deepEqual(instance.HostConfig.PortBindings['5432/tcp'],[{HostIp:'127.0.0.1',HostPort:'15451'}]);
assert.equal(instance.Mounts.find(x=>x.Destination==='/var/lib/postgresql/data').Name,resource.volume);assert(instance.State.Running);
const database=`fitcenter_pr10_${resource.scope}_empty_test`;assert(resource.databases.includes(database));
function sql(q){return docker('exec','-e','PGPASSWORD',instance.Id,'psql','-X','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-U','fitcenter_pr10_app','-d',database,'-c',q);}
assert.equal(sql("SELECT current_user||'|'||(SELECT string_agg(version,',' ORDER BY installed_rank) FROM flyway_schema_history WHERE success)"),'fitcenter_pr10_app|1,2,3,4,5,6,8,9,10,11,12,13,15');
const f=Object.fromEntries((await readFile(resolve(dir,'demo-fixture.properties'),'utf8')).split(/\r?\n/).filter(s=>!s.startsWith('#')&&s.includes('=')).map(s=>{let i=s.indexOf('=');return[s.slice(0,i),s.slice(i+1).replace(/\\([:=!# ])/g,'$1')];}));
const key=(await readFile(resolve(dir,'mail-control.key'),'utf8')).trim();
const stateFile=resolve(dir,'pr10-ui-registry.private.json');let state;try{state=JSON.parse(await readFile(stateFile,'utf8'));}catch(e){if(e.code!=='ENOENT')throw e;state={scope:resource.scope,steps:{},actors:{}};await writeFile(stateFile,JSON.stringify(state),{flag:'wx'});}
assert.equal(state.scope,resource.scope);const save=()=>writeFile(stateFile,JSON.stringify(state,null,2));
const result={at:new Date().toISOString(),head:execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim(),ui:[],http:[],db:[],status:'RUNNING'};
const resultFile=resolve(dir,'pr10-ui-results.private.json');const check=(group,condition,label)=>{assert(condition,label);result[group].push(label);};
async function step(name,run){let old=state.steps[name];if(old){assert.equal(old.status,'ACKNOWLEDGED','Uncertain write; reconcile exact private intent before retry');return old.value;}state.steps[name]={status:'INTENT'};await save();let value=await run();state.steps[name]={status:'ACKNOWLEDGED',value};await save();return value;}
async function api(method,path,token,body,expected=200,extra={}){const r=await fetch('http://127.0.0.1:18096/api/v1'+path,{method,headers:{...extra,...(token?{Authorization:'Bearer '+token}:{}),...(body!==undefined?{'Content-Type':'application/json'}:{})},body:body!==undefined?JSON.stringify(body):undefined,signal:AbortSignal.timeout(20000)});check('http',r.status===expected,method+' '+path+' '+expected);return r.status===204?null:r.json();}
const admin={email:f['admin.email'],password:f['admin.password'],role:'ADMIN'};
const login=async a=>{let d=await api('POST','/auth/login',null,{email:a.email,password:a.password});assert.equal(d.role,a.role);return d.accessToken;};
const {chromium}=await import(pathToFileURL(resolve(process.argv[3])).href);const browser=await chromium.launch({headless:true,executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe'});
const context=await browser.newContext({viewport:{width:1024,height:900},timezoneId:'America/Los_Angeles'});let page=await context.newPage();page.setDefaultTimeout(12000);
const delay=()=>new Promise(r=>setTimeout(r,350));
async function enable(){let e=page.getByRole('button',{name:'Enable accessibility'});if(await e.count())await e.evaluate(x=>x.click());await delay();}
async function click(name){let e=page.getByRole('button',{name,exact:typeof name==='string'});await e.first().evaluate(x=>x.click());await delay();}
async function fill(label,value){let e=page.getByRole('textbox',{name:label,exact:true});await e.click({force:true});await delay();await page.keyboard.press('Control+A');await page.keyboard.insertText(value);assert.equal(await e.inputValue(),value,'Focused form input [redacted]');}
const wait=(method,path)=>page.waitForResponse(r=>r.request().method()===method&&new URL(r.url()).pathname.endsWith(path));
async function uiLogin(kind,a){await page.goto('http://localhost:'+({ad:3012,member:3010,pt:3011}[kind])+'/');await page.getByRole('button',{name:'Enable accessibility'}).waitFor({state:'attached'});await enable();await fill('Email',a.email);await fill('Mật khẩu',a.password);let w=wait('POST','/auth/login');await click('ĐĂNG NHẬP');let r=await w;check('ui',r.status()===200,kind+' original Login → Home');await delay();}
async function shot(name){const folder=resolve(repo,'docs/backend-handover/evidence/pr10-remediation');await mkdir(folder,{recursive:true});await page.screenshot({path:resolve(folder,name+'.png')});}
async function create(role,label){return step('create-'+role,async()=>{let email='review-ui-'+randomUUID()+'@example.invalid';state.actors[role]={email,password:randomBytes(24).toString('base64url'),role};await save();let a=await api('POST','/admin/'+(role==='PT'?'personal-trainers':'members'),adminToken,{email,fullName:label,phone:'0901234567',gender:'MALE'},201);assert.equal(a.status,'DISABLED');Object.assign(state.actors[role],a);await save();return a;});}
async function activate(role){let a=state.actors[role];await step('activate-'+role,async()=>{let prefix='/auth/'+role.toLowerCase()+'-activation';await api('POST',prefix+'/request-otp',null,{email:a.email},202);let r=await fetch('http://127.0.0.1:11046/take',{method:'POST',headers:{'Content-Type':'application/json','X-Test-Mail-Key':key},body:JSON.stringify({email:a.email})});assert.equal(r.status,200);let otp=(await r.json()).otp;let v=await api('POST',prefix+'/verify-otp',null,{email:a.email,otp});let done=await api('POST',prefix+'/password',null,{verificationToken:v.verificationToken,password:a.password});assert.equal(done.status,'ACTIVE');return {status:done.status};});return login(a);}
let adminToken;
try{
 adminToken=await login(admin);await uiLogin('ad',admin);await click(/^Gói tập/);
 const plan=await step('ui-plan',async()=>{await click('Thêm gói');await fill('Tên gói tập','Synthetic reviewed plan');await fill('Giá (VND)','123456.78');await fill('Thời hạn','30');let w=wait('POST','/admin/membership-plans');await click('Lưu');let r=await w;assert.equal(r.status(),201);return r.json();});
 check('ui',plan.durationDays===30&&plan.price===123456.78,'Admin original plan form →201 DTO');await delay();await shot('admin-plan-created');
 await create('MEMBER','Synthetic Review Member');await create('PT','Synthetic Review PT');
 const member=state.actors.MEMBER,pt=state.actors.PT;
 const initial=await step('initial',()=>api('POST','/admin/members/'+member.profileId+'/activate-membership',adminToken,{planId:plan.id,amountCollected:plan.price,receiptRef:'PR10-'+randomUUID()},201,{'Idempotency-Key':randomUUID()}));
 if(!state.steps['activate-MEMBER'])check('db',sql(`SELECT status FROM users WHERE id='${member.userId}'`)==='DISABLED','M03 does not activate account');
 await step('policy',()=>api('PUT','/admin/booking-policy',adminToken,{maxAdvanceDays:14,minNoticeHours:2,cancelDeadlineHours:4,maxFutureBookings:5}));
 let memberToken=await activate('MEMBER'),ptToken=await activate('PT');
 await uiLogin('ad',admin);await click(/^Hội viên & PT/);await click('Huấn luyện viên');await delay();check('ui',(await page.locator('body').ariaSnapshot()).includes('Synthetic Review PT'),'Admin original account list reads real PT');await step('ui-contact-edit',async()=>{await click('Sửa');await fill('Họ và tên','Synthetic Review PT Updated');await fill('Số điện thoại','0912345678');let w=wait('PATCH','/admin/accounts/'+pt.userId);await click('Lưu');assert.equal((await w).status(),204);return {profileId:pt.profileId};});
 check('db',sql(`SELECT p.full_name||'|'||d.phone FROM personal_trainers p JOIN trainer_details d ON d.pt_id=p.id WHERE p.id='${pt.profileId}'`)==='Synthetic Review PT Updated|0912345678','Admin original edit commits profile plus contact in DB');await shot('admin-real-accounts');
 await uiLogin('member',member);let w=wait('GET','/memberships/me');await page.getByRole('tab',{name:'Gói hội viên',exact:true}).evaluate(x=>x.click());let memberships=await(await w).json();check('ui',memberships.some(m=>m.id===initial.membership.id),'Member original Membership reads same UUID');await delay();await shot('member-membership');
 const start=new Date(Date.now()+2*86400000);start.setUTCHours(7,0,0,0);const end=new Date(start.getTime()+90*60000);
 const slot=await step('slot',()=>api('POST','/pt/availability',ptToken,{startAt:start.toISOString(),endAt:end.toISOString()},201));
 const booking=await step('booking',()=>api('POST','/bookings',memberToken,{ptId:pt.profileId,slotId:slot.id},201));assert.equal(booking.status,'CONFIRMED');
 const range='?'+new URLSearchParams({from:new Date(Date.now()-86400000).toISOString(),to:new Date(Date.now()+14*86400000).toISOString()});
 assert((await api('GET','/bookings/me'+range,memberToken)).some(b=>b.id===booking.id));assert((await api('GET','/pt/bookings'+range,ptToken)).some(b=>b.id===booking.id));
 check('db',sql(`SELECT b.status||'|'||s.status FROM bookings b JOIN availability_slots s ON s.id=b.slot_id WHERE b.id='${booking.id}'`)===(!state.steps.cancel?'CONFIRMED|BOOKED':state.steps.rebook?'CANCELLED|BOOKED':'CANCELLED|AVAILABLE'),'Booking and slot agree with acknowledged lifecycle UUIDs in PostgreSQL');
 await uiLogin('pt',pt);await shot('pt-original-home');
 await step('cancel',()=>api('POST','/bookings/'+booking.id+'/cancel',memberToken,{}));assert.equal(sql(`SELECT status FROM availability_slots WHERE id='${slot.id}'`),state.steps.rebook?'BOOKED':'AVAILABLE');
 const rebook=await step('rebook',()=>api('POST','/bookings',memberToken,{ptId:pt.profileId,slotId:slot.id},201));assert.notEqual(booking.id,rebook.id);
 await api('POST','/bookings/'+booking.id+'/cancel',memberToken,{},409);assert.equal(sql(`SELECT status FROM bookings WHERE id='${rebook.id}'`),'CONFIRMED');
 const renewal=await step('renewal',()=>api('POST','/memberships/'+initial.membership.id+'/renewals',memberToken,{planId:plan.id},201,{'Idempotency-Key':randomUUID()}));
 state.settlementEvent??={eventId:randomUUID(),providerRef:renewal.providerRef,amount:Number(renewal.amount),currency:renewal.currency,status:'SUCCESS'};await save();const event=state.settlementEvent;
 const settled=await step('settle',()=>api('POST','/admin/payment-simulator/transactions/'+renewal.id+'/results',adminToken,event));assert.equal(settled.status,'SUCCESS');
 const before=sql(`SELECT count(*) FROM membership_paid_periods WHERE membership_id='${initial.membership.id}'`);
 await api('POST','/admin/payment-simulator/transactions/'+renewal.id+'/results',adminToken,event); // changed event ID is a controlled duplicate result, never a new payment
 assert.equal(sql(`SELECT count(*) FROM membership_paid_periods WHERE membership_id='${initial.membership.id}'`),before);
 await uiLogin('member',member);w=wait('GET','/memberships/me');await page.getByRole('tab',{name:'Gói hội viên',exact:true}).evaluate(x=>x.click());memberships=await(await w).json();check('ui',memberships.some(m=>m.id===initial.membership.id),'Reload/login preserves Membership');await delay();await shot('member-after-renewal');
 check('db',before==='2','Initial and exactly one renewal paid period');
 await uiLogin('ad',admin);await click(/^Duyệt thanh toán/);await delay();await shot('admin-simulator-history');
 result.status='PASS';
}catch(error){result.status='FAIL';result.failure={name:error.name,message:String(error.message).replaceAll(admin.email,'[synthetic-email]').replaceAll(admin.password,'[redacted]')};await writeFile(resolve(dir,'ui-last-dom.private.txt'),await page.locator('body').ariaSnapshot().catch(()=>''));throw new Error(result.failure.message);}
finally{await writeFile(resultFile,JSON.stringify(result,null,2));await browser.close();}
console.log(JSON.stringify({status:result.status,ui:result.ui.length,http:result.http.length,db:result.db.length}));
