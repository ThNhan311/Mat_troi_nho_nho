// Rehearsal-only, no SQL execution. Published SQL and unknown shared histories stay untouched.
import {readFile} from 'node:fs/promises';import {execFileSync} from 'node:child_process';import {createHash} from 'node:crypto';import {dirname,resolve} from 'node:path';import {fileURLToPath} from 'node:url';import assert from 'node:assert/strict';
const repo=resolve(dirname(fileURLToPath(import.meta.url)),'../..'),m=JSON.parse(await readFile(resolve(repo,'database/enrollment-integration-candidate.json'),'utf8'));
assert.deepEqual(m.candidate,[1,2,3,4,5,6,8,9,10,11,12,13]);assert.equal(m.releaseReady,false);assert.equal(execFileSync('git',['rev-parse','origin/feature/database-schema'],{cwd:repo,encoding:'utf8'}).trim(),m.databaseCommit,'Database ref changed; review before rehearsal');
const extension=JSON.parse(await readFile(resolve(repo,'database/core-demo-candidate.json'),'utf8')).additionalMigrations??[];
assert(extension.every(e=>e.version===15&&e.path==='database/profile-rehearsal/V15__transactional_trainer_details_and_kiosk_requests.sql'));
const files=execFileSync('git',['ls-files','--cached','--others','--exclude-standard','database'],{cwd:repo,encoding:'utf8'}).trim().split(/\r?\n/).filter(p=>/\/V\d+__.*\.sql$/.test(p));assert.deepEqual(files.sort(),[...m.entries,...extension].map(e=>e.path).sort());
for(const e of [...m.entries,...extension])assert.equal(createHash('sha256').update(await readFile(resolve(repo,e.path))).digest('hex'),e.sha256,e.path);
console.log('Frozen V1-V6,V8-V13 verified; explicit profile extension '+(extension.length?'V15':'none')+'; V7 quarantined, releaseReady=false');
