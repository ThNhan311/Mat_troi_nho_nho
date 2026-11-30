import {verifyPr10Resource} from './rehearsal-resource.mjs';
// Exact UUID/hash cleanup only, after the guarded runner has verified resource authority.
import {readFile,writeFile} from 'node:fs/promises';import {resolve} from 'node:path';import {execFileSync} from 'node:child_process';import assert from 'node:assert/strict';import {createHash} from 'node:crypto';
const [dir,expected,action]=process.argv.slice(2);assert(['seal','cleanup'].includes(action));assert(process.env.PGPASSWORD);assert.match(expected,/^[a-f0-9]{64}$/);
const r=JSON.parse(await readFile(resolve(dir,'pr10-resource.json'),'utf8'));assert.equal(r.containerId,expected);assert.equal(r.task,'pr10-20261130');assert.match(r.scope,/^[a-f0-9]{12}$/);assert.deepEqual(r.databases,[`fitcenter_pr10_${r.scope}_empty_test`,`fitcenter_pr10_${r.scope}_history_test`]);
const docker=(...a)=>execFileSync('docker',['--context','desktop-linux',...a],{encoding:'utf8',stdio:['pipe','pipe','pipe']}).trim();
assert.equal(JSON.parse(docker('context','inspect','desktop-linux'))[0].Endpoints.docker.Host,'npipe:////./pipe/dockerDesktopLinuxEngine');
const i=JSON.parse(docker('inspect',expected))[0];verifyPr10Resource(r,i);
const ident=s=>{assert.match(s,/^[a-z_][a-z0-9_]*$/);return '"'+s+'"';};
function sql(db,query){assert(r.databases.includes(db));return execFileSync('docker',['--context','desktop-linux','exec','-i','-e','PGPASSWORD',expected,'psql','-X','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-U','fitcenter_pr10_app','-d',db],{input:query,encoding:'utf8',stdio:['pipe','pipe','pipe']}).trim();}
const ledgerFile=resolve(dir,'cleanup-uuid-ledger.private.json');
if(action==='seal'){
 let ledger={format:1,scope:r.scope,containerId:expected,scopes:[]};
 let schemas=[];try{schemas=(await readFile(resolve(dir,'migration-schemas.private.txt'),'utf8')).trim().split(/\r?\n/);for(let s of schemas)assert.match(s,/^pr10_[a-f0-9]{32}$/);}catch(e){if(e.code!=='ENOENT')throw e;}
 for(const db of r.databases){
  assert.equal(sql(db,'SELECT current_user'),'fitcenter_pr10_app');
  for(const schema of ['public',...(db.endsWith('_empty_test')?[...new Set(schemas)]:[])]){
   const tables=JSON.parse(sql(db,`SELECT coalesce(json_agg(x),'[]') FROM (SELECT t.tablename,(SELECT a.attname FROM pg_index ix JOIN pg_attribute a ON a.attrelid=ix.indrelid AND a.attnum=ANY(ix.indkey) WHERE ix.indrelid=(quote_ident(t.schemaname)||'.'||quote_ident(t.tablename))::regclass AND ix.indisprimary LIMIT 1) pk FROM pg_tables t WHERE schemaname='${schema}' AND tablename<>'flyway_schema_history' ORDER BY tablename)x`));
   let scope={db,schema,tables:[],before:0};
   for(const t of tables){assert(t.pk);const table=ident(schema)+'.'+ident(t.tablename),pk=ident(t.pk);
    const rows=JSON.parse(sql(db,`SELECT coalesce(json_agg(x),'[]') FROM (SELECT ${pk} id,md5(to_jsonb(t)::text) hash FROM ${table} t ORDER BY ${pk})x`));for(const row of rows){assert.match(row.id,/^[a-f0-9-]{36}$/i);assert.match(row.hash,/^[a-f0-9]{32}$/);}
    scope.tables.push({...t,rows});scope.before+=rows.length;
   }
   ledger.scopes.push(scope);
  }
 }
 await writeFile(ledgerFile,JSON.stringify(ledger,null,2),{flag:'wx'});const sha=createHash('sha256').update(await readFile(ledgerFile)).digest('hex');await writeFile(resolve(dir,'cleanup-ledger.sha256'),sha,{flag:'wx'});
 console.log(JSON.stringify({sealed:true,scopes:ledger.scopes.length,rows:ledger.scopes.reduce((n,s)=>n+s.before,0)}));
}else{
 const bytes=await readFile(ledgerFile),sha=(await readFile(resolve(dir,'cleanup-ledger.sha256'),'utf8')).trim();assert.equal(createHash('sha256').update(bytes).digest('hex'),sha);const ledger=JSON.parse(bytes);assert.equal(ledger.scope,r.scope);assert.equal(ledger.containerId,expected);let removed=0;
 for(const scope of ledger.scopes){
  const {db,schema}=scope;const todo=scope.tables.filter(t=>t.rows.length);const dependencies=JSON.parse(sql(db,`SELECT coalesce(json_agg(x),'[]') FROM (SELECT c.conrelid::regclass::text child,c.confrelid::regclass::text parent FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE c.contype='f' AND n.nspname='${schema}')x`));
  const name=x=>x.replaceAll('"','').split('.').at(-1);const ordered=[];
  while(todo.length){const n=todo.findIndex(t=>!dependencies.some(d=>name(d.parent)===t.tablename&&name(d.child)!==t.tablename&&todo.some(c=>c.tablename===name(d.child))));assert(n>=0,'Nonempty FK cycle: explicit review required');ordered.push(todo.splice(n,1)[0]);}
  let query="BEGIN; SET LOCAL lock_timeout='5s'; SET LOCAL statement_timeout='30s';\n";
  for(const t of ordered){const table=ident(schema)+'.'+ident(t.tablename),pk=ident(t.pk);for(const row of t.rows){query+=`DO $$ BEGIN IF EXISTS(SELECT 1 FROM ${table} t WHERE ${pk}='${row.id}'::uuid AND md5(to_jsonb(t)::text)<>'${row.hash}') THEN RAISE EXCEPTION 'Fixture changed after sealing'; END IF; END $$;\nDELETE FROM ${table} t WHERE ${pk}='${row.id}'::uuid AND md5(to_jsonb(t)::text)='${row.hash}';\n`;}}
  query+='COMMIT;';sql(db,query);
  for(const t of ordered){let ids=t.rows.map(x=>"'"+x.id+"'::uuid").join(',');assert.equal(sql(db,`SELECT count(*) FROM ${ident(schema)}.${ident(t.tablename)} WHERE ${ident(t.pk)} IN (${ids})`),'0');removed+=t.rows.length;}
 }
 console.log(JSON.stringify({cleanedExactLedger:true,registeredRows:removed,volumeRetained:true}));
}
