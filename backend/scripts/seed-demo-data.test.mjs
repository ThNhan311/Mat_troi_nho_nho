import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {dataset, slotTimes, seed, httpClient, properties, DEFAULT_POLICY, EXPECTED, approvedHistory} from './seed-demo-data.mjs';

const NOW = Date.parse('2026-11-29T18:30:00Z');
const password = 'test-only-private-password';
function fixture({fault, policy = DEFAULT_POLICY} = {}) {
  const admin = {userId: randomUUID(), role: 'ADMIN', email: 'admin@example.invalid', password};
  const existing = {userId: randomUUID(), profileId: randomUUID(), email: 'outside@example.invalid', role: 'MEMBER', status: 'ACTIVE'};
  const accounts = [admin, existing], slots = [], bookings = [], memberships = [], periods = [], payments = [], plans = [];
  const grants = new Map(); let writes = 0, saves = 0;
  const state = {format: 1, run: '123456789abc', scope: 'aabbccdd', status: 'NEW', actors: [], plans: [], slots: [],
    bookings: [], renewals: [], renewalKeys: [], steps: []};
  const token = actor => `e30.${Buffer.from(JSON.stringify({sub: actor.userId, role: actor.role})).toString('base64url')}.test`;
  const actorFor = value => accounts.find(a => a.userId === JSON.parse(Buffer.from(value.split('.')[1], 'base64url')).sub);
  const api = async (method, path, auth, body, expected = 200, headers = {}) => {
    if (method === 'POST' && path === '/auth/login') {
      const actor = accounts.find(a => a.email === body.email);
      assert(actor && (actor === admin || actor.password === body.password) && (actor === admin || actor.status === 'ACTIVE'));
      return {role: actor.role, accessToken: token(actor)};
    }
    const actor = auth ? actorFor(auth) : null;
    if (method === 'GET') {
      if (path === '/admin/members') return structuredClone(accounts.filter(a => a.role === 'MEMBER'));
      if (path === '/admin/personal-trainers') return structuredClone(accounts.filter(a => a.role === 'PT'));
      if (path === '/admin/booking-policy') return {...policy};
      if (path === '/admin/payment-simulator/transactions') {assert.equal(actor, admin); return structuredClone(payments);}
      if (path.startsWith('/pt/slots?')) return structuredClone(slots.filter(s => s.ptId === actor.profileId));
      if (path.startsWith('/pt/bookings?')) return structuredClone(bookings.filter(b => b.ptId === actor.profileId));
      if (path.startsWith('/bookings/me?')) return structuredClone(bookings.filter(b => b.memberId === actor.profileId));
      if (path === '/memberships/me') return structuredClone(memberships.filter(m => m.memberId === actor.profileId));
      if (/^\/memberships\/[a-f0-9-]+\/periods$/.test(path)) return {periods: structuredClone(periods.filter(p => p.membershipId === path.split('/')[2]))};
      if (path === '/payments/me') return structuredClone(payments.filter(p => p.memberId === actor.profileId));
      throw new Error(`Unknown GET contract: ${path}`);
    }
    writes++;
    if (fault?.(method, path, writes)) throw new Error('Injected transport loss after write intent');
    if (path === '/admin/members' || path === '/admin/personal-trainers') {
      assert.equal(actor, admin); assert.equal(expected, 201);
      assert.deepEqual(Object.keys(body).sort(), ['email', 'fullName']);
      const account = {userId: randomUUID(), profileId: randomUUID(), role: path.endsWith('/members') ? 'MEMBER' : 'PT',
        ...body, status: 'DISABLED', activationPending: true}; accounts.push(account); return {...account};
    }
    if (/^\/auth\/(member|pt)-activation\/request-otp$/.test(path)) {
      assert.equal(expected, 202); assert(accounts.some(a => a.email === body.email && a.status === 'DISABLED')); return {};
    }
    if (/^\/auth\/(member|pt)-activation\/verify-otp$/.test(path)) {
      assert.equal(body.otp, '123456'); const grant = 'g'.repeat(43); grants.set(grant, body.email); return {verificationToken: grant};
    }
    if (/^\/auth\/(member|pt)-activation\/password$/.test(path)) {
      const a = accounts.find(a => a.email === grants.get(body.verificationToken)); assert(a);
      a.status = 'ACTIVE'; a.password = body.password; a.activationPending = false; grants.delete(body.verificationToken); return {status: 'ACTIVE'};
    }
    if (path === '/admin/membership-plans') {assert.equal(actor, admin); const plan = {...body, id: randomUUID()}; plans.push(plan); return {...plan};}
    if (/^\/admin\/members\/[a-f0-9-]+\/activate-membership$/.test(path)) {
      assert.equal(actor, admin); assert.match(headers['Idempotency-Key'], /^[a-f0-9-]{36}$/);
      const memberId = path.split('/')[3], plan = plans.find(p => p.id === body.planId); assert(plan);
      assert.equal(body.amountCollected, plan.price);
      const membership = {id: randomUUID(), memberId, status: 'ACTIVE'}, payment = {id: randomUUID(), status: 'SUCCESS'};
      memberships.push(membership); periods.push({id: randomUUID(), membershipId: membership.id, planId: plan.id, planName: plan.name, phase: 'CURRENT'});
      return {memberId, membership: {...membership}, payment};
    }
    if (path === '/pt/availability') {
      assert.equal(actor.role, 'PT'); assert.equal(Date.parse(body.endAt) - Date.parse(body.startAt), 90 * 60000);
      const slot = {id: randomUUID(), ptId: actor.profileId, ...body, status: 'AVAILABLE'}; slots.push(slot); return {...slot};
    }
    if (path === '/bookings') {
      assert.equal(actor.role, 'MEMBER'); const slot = slots.find(s => s.id === body.slotId && s.ptId === body.ptId); assert.equal(slot.status, 'AVAILABLE');
      slot.status = 'BOOKED'; const booking = {id: randomUUID(), memberId: actor.profileId, ptId: body.ptId, slotId: slot.id,
        startAt: slot.startAt, endAt: slot.endAt, status: 'CONFIRMED'}; bookings.push(booking); return {...booking};
    }
    if (/^\/bookings\/[a-f0-9-]+\/cancel$/.test(path)) {
      const booking = bookings.find(b => b.id === path.split('/')[2]); assert.equal(booking.memberId, actor.profileId);
      booking.status = 'CANCELLED'; slots.find(s => s.id === booking.slotId).status = 'AVAILABLE'; return {...booking};
    }
    if (/^\/memberships\/[a-f0-9-]+\/renewals$/.test(path)) {
      assert.equal(actor.role, 'MEMBER'); assert(headers['Idempotency-Key']);
      const membership = memberships.find(m => m.memberId === actor.profileId), plan = plans.find(p => p.id === body.planId);
      assert.equal(path.split('/')[2], membership.id);
      const quote = {id: randomUUID(), memberId: actor.profileId, membershipId: membership.id, providerRef: `sim:${randomUUID()}`,
        planId: plan.id, planName: plan.name, amount: String(plan.price), currency: 'VND', status: 'PENDING'}; payments.push(quote); return {...quote};
    }
    if (/^\/admin\/payment-simulator\/transactions\/[a-f0-9-]+\/results$/.test(path)) {
      assert.equal(actor, admin); const payment = payments.find(p => p.id === path.split('/')[4]);
      assert.equal(body.providerRef, payment.providerRef); assert.equal(body.amount, Number(payment.amount));
      assert.equal(body.currency, 'VND'); assert(body.eventId); payment.status = body.status;
      if (body.status === 'SUCCESS') periods.push({id: randomUUID(), membershipId: payment.membershipId, planId: payment.planId, planName: payment.planName, phase: 'NEXT'});
      return {...payment};
    }
    throw new Error(`Unknown mutation contract: ${method} ${path}`);
  };
  return {state, admin, accounts, existing, slots, bookings, payments, plans, memberships, periods,
    get writes() {return writes;}, get saves() {return saves;},
    options: {api, state, admin, password, takeOtp: async () => '123456', save: async () => {saves++;}, now: () => NOW}};
}

test('dataset contains exactly 20 PT and 50 distinct synthetic Member emails and natural display names', () => {
  const spec = dataset('aabbccdd'), people = [...spec.pts, ...spec.members];
  assert.equal(spec.pts.length, 20); assert.equal(spec.members.length, 50);
  assert.equal(new Set(people.map(p => p.email)).size, 70);
  assert(people.every(p => p.email.endsWith('@example.invalid') && p.fullName.trim().length > 0 && !/demo|\[|\]/iu.test(p.fullName)));
  assert.throws(() => dataset('unsafe/value'));
});

test('natural names are unique across both roles without DEMO prefixes and exclude the rejected name', () => {
  const spec = dataset('aabbccdd');
  const people = [...spec.pts, ...spec.members];
  const names = people.map(p => p.fullName.replace(/^\[DEMO (?:PT|HV) \d+\] /u, '').normalize('NFC').toLocaleLowerCase('vi'));
  assert.equal(new Set(names).size, 70);
  assert(names.every(name => !name.includes('thảo vy')));
  const second = dataset('eeff0011');
  assert.deepEqual([...second.pts, ...second.members].map(p => p.fullName), people.map(p => p.fullName));
  assert(people.every((p, i) => p.email !== [...second.pts, ...second.members][i].email));
});

test('plan display names have no fixture labels or scope while prices and durations stay unchanged', () => {
  const plans = dataset('aabbccdd').plans;
  assert.deepEqual(plans.map(p => p.name), ['Khởi động 30 ngày', 'Đồng hành 90 ngày', 'Bền bỉ 180 ngày']);
  assert(plans.every(p => !/demo|\[|\]|aabbccdd/iu.test(p.name)));
  assert.deepEqual(plans, dataset('eeff0011').plans);
  assert.deepEqual(plans.map(p => [p.durationDays, p.price]), [[30, 300000], [90, 750000], [180, 1200000]]);
});

test('schedule crosses month/year and leap day with Vietnam 09:00/16:00 and legal notice/cancel boundaries', () => {
  for (const instant of ['2026-12-31T20:00:00Z', '2028-02-28T18:00:00Z', '2026-11-29T00:00:00Z']) {
    const now = Date.parse(instant), policy = {...DEFAULT_POLICY, minNoticeHours: 48, cancelDeadlineHours: 60};
    const times = slotTimes(policy, now); assert.equal(times.length, 6);
    assert(Date.parse(times[0].startAt) >= now + 62 * 3600000);
    for (let i = 0; i < times.length; i++) {
      assert.equal(Date.parse(times[i].endAt) - Date.parse(times[i].startAt), 5400000);
      assert.equal(new Date(Date.parse(times[i].startAt) + 7 * 3600000).getUTCHours(), i % 2 ? 16 : 9);
      if (i) assert(Date.parse(times[i].startAt) >= Date.parse(times[i - 1].endAt));
    }
  }
});

test('incompatible policy stops before any write instead of overwriting it', async () => {
  const f = fixture({policy: {...DEFAULT_POLICY, maxAdvanceDays: 1}});
  await assert.rejects(seed(f.options), /cannot fit/); assert.equal(f.writes, 0); assert.equal(f.state.status, 'NEW');
});

test('full orchestration creates real-shaped account/membership/slot/booking/payment flows; outsiders preserved', async () => {
  const f = fixture(), before = structuredClone(f.existing);
  assert.deepEqual(await seed(f.options), EXPECTED);
  assert.equal(f.state.status, 'COMPLETE'); assert.deepEqual(f.existing, before);
  assert.equal(f.accounts.length, 72); assert.equal(f.slots.filter(s => s.status === 'AVAILABLE').length, 90);
  assert.deepEqual(f.state.renewals.map(p => p.status), ['SUCCESS', 'SUCCESS', 'SUCCESS', 'SUCCESS', 'SUCCESS', 'PENDING', 'PENDING', 'FAILED', 'CANCELLED']);
  const persisted = JSON.stringify(f.state);
  for (const secret of [password, '123456', 'g'.repeat(43), 'accessToken', 'refreshToken']) assert(!persisted.includes(JSON.stringify(secret)));
  assert(f.state.steps.every(s => s.status === 'ACKNOWLEDGED')); assert(f.saves > f.writes);
});

test('a completed second run only reads and logs in; it creates no duplicate data', async () => {
  const f = fixture(); await seed(f.options); const before = f.writes;
  assert.deepEqual(await seed(f.options), EXPECTED); assert.equal(f.writes, before);
});

test('uncertain write persists intent and refuses automatic replay after interruption', async () => {
  const f = fixture({fault: (method, path) => path === '/pt/availability'});
  await assert.rejects(seed(f.options), /transport loss/);
  assert.equal(f.state.status, 'RUNNING'); assert.equal(f.state.steps.at(-1).status, 'INTENT');
  const before = f.writes; await assert.rejects(seed(f.options), /Partial seed/); assert.equal(f.writes, before);
});

test('email collision fails before plan/account writes', async () => {
  const f = fixture(); f.existing.email = dataset(f.state.scope).members[0].email;
  await assert.rejects(seed(f.options), /collision/); assert.equal(f.writes, 0);
});

test('readback detects database changes instead of calling a stale complete ledger successful', async () => {
  const f = fixture(); await seed(f.options); f.bookings[0].status = 'CANCELLED';
  await assert.rejects(seed(f.options), /booking readback mismatch/);
});

test('readback catches stale fixture labels in paid-period snapshots', async () => {
  const f = fixture(); await seed(f.options);
  f.periods[0].planName = '[DEMO] ' + f.periods[0].planName;
  await assert.rejects(seed(f.options), /plan-name readback mismatch/);
});

test('HTTP errors redact server bodies and requests do not follow redirects', async () => {
  const api = httpClient(async (url, request) => {
    assert(url.startsWith('http://127.0.0.1:18086/api/v1/')); assert.equal(request.redirect, 'error');
    return {status: 403, json: () => {throw new Error('secret-response-body');}};
  });
  await assert.rejects(api('POST', '/auth/login', null, {password}), error =>
    error.message.includes('HTTP 403') && !error.message.includes(password) && !error.message.includes('secret-response-body'));
});

test('reads Java properties fixture without publishing password', () => {
  assert.deepEqual(properties('# private\nadmin.email=admin@example.invalid\nadmin.password=a\\=b\\:c\nseeded=true\n'),
    {'admin.email': 'admin@example.invalid', 'admin.password': 'a=b:c', seeded: 'true'});
});

const migrationCandidate={legacyV7Included:false,v14Included:false,compatibilityCallbackIncluded:false,
 versions:[1,2,3,4,5,6,8,9,10,11,12,13]};
test('history guard accepts published twelve or exact additive V15 only',()=>{
 assert.equal(approvedHistory(migrationCandidate),'1,2,3,4,5,6,8,9,10,11,12,13');
 const next={...migrationCandidate,versions:[...migrationCandidate.versions,15],additionalMigrations:[{
  version:15,path:'database/profile-rehearsal/V15__transactional_trainer_details_and_kiosk_requests.sql',
  sha256:'5e29edbe3ede8c96ae4acbbad7cd1f845e16938cd1817f2b0df1867b5e3426a8'}]};
 assert.equal(approvedHistory(next),'1,2,3,4,5,6,8,9,10,11,12,13,15');
});
test('history guard refuses destructive, unknown, duplicate or unpinned extensions',()=>{
 for(const candidate of [
  {...migrationCandidate,versions:[...migrationCandidate.versions,14]},
  {...migrationCandidate,legacyV7Included:true},
  {...migrationCandidate,additionalMigrations:[{version:15}]},
  {...migrationCandidate,versions:[...migrationCandidate.versions,15],additionalMigrations:[{version:15,path:'wrong',sha256:'0'.repeat(64)}]}
 ])assert.throws(()=>approvedHistory(candidate));
});
