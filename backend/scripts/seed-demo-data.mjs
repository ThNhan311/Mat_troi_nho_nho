// Manual presentation data, created through existing APIs. Never a Flyway migration.
import assert from 'node:assert/strict';
import {randomBytes, randomUUID} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {readFile, writeFile, mkdir, rename, realpath, lstat, unlink} from 'node:fs/promises';
import {resolve, dirname, sep} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {verifyAccountResource} from './rehearsal-resource.mjs';

const API = 'http://127.0.0.1:18086/api/v1';
const MAIL = 'http://127.0.0.1:11036/take';
const HOUR = 3600000, DAY = 24 * HOUR;
const baseVersions = [1,2,3,4,5,6,8,9,10,11,12,13];
const profileMigration = Object.freeze({version:15,
  path:'database/profile-rehearsal/V15__transactional_trainer_details_and_kiosk_requests.sql',
  sha256:'5e29edbe3ede8c96ae4acbbad7cd1f845e16938cd1817f2b0df1867b5e3426a8'});
// Explicit forward compatibility only: never accept every SQL file found on disk.
export function approvedHistory(candidate) {
  assert.equal(candidate.legacyV7Included,false);assert.equal(candidate.v14Included,false);
  assert.equal(candidate.compatibilityCallbackIncluded,false);
  const extension=candidate.additionalMigrations??[];
  if(candidate.versions.length===baseVersions.length){
    assert.deepEqual(candidate.versions,baseVersions);assert.equal(extension.length,0);
  }else{
    assert.deepEqual(candidate.versions,[...baseVersions,15]);assert.equal(extension.length,1);
    for(const [field,value] of Object.entries(profileMigration))assert.equal(extension[0][field],value);
  }
  return candidate.versions.join(',');
}
const uuid = value => assert.match(value, /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i);
export const EXPECTED = Object.freeze({pts: 20, members: 50, plans: 3, memberships: 50,
  slots: 120, confirmedBookings: 30, cancelledBookings: 10,
  renewalPayments: 9, paidPeriods: 55});
export const DEFAULT_POLICY = Object.freeze({maxAdvanceDays: 14, minNoticeHours: 2,
  cancelDeadlineHours: 4, maxFutureBookings: 5});

// Distinct natural names across roles; fixture identity stays in email, UUID and private ledger.
const trainerNames = [
  'Nguyễn Quốc Hùng', 'Trần Đức Anh', 'Lê Minh Quân', 'Phạm Tuấn Phong', 'Hoàng Gia Huy',
  'Vũ Thành Đạt', 'Đặng Hải Đăng', 'Bùi Anh Tuấn', 'Đỗ Trung Kiên', 'Hồ Đức Duy',
  'Phan Nhật Minh', 'Võ Hoàng Long', 'Ngô Hữu Phước', 'Dương Mạnh Hùng', 'Lý Quang Vinh',
  'Mai Quốc Bảo', 'Đinh Tiến Dũng', 'Cao Minh Khang', 'Lâm Tuấn Anh', 'Tạ Đức Thành',
];
const memberNames = [
  'Nguyễn Lan Anh', 'Trần Ngọc Mai', 'Lê Hải Nam', 'Phạm Thu Hà', 'Hoàng Minh Châu',
  'Vũ Bảo Ngọc', 'Đặng Gia Linh', 'Bùi Khánh Hòa', 'Đỗ Phương Anh', 'Hồ Đức Khải',
  'Phan Mỹ Linh', 'Võ Thành Công', 'Ngô Quỳnh Anh', 'Dương Nhật Hào', 'Lý Thanh Trúc',
  'Mai Ngọc Hân', 'Đinh Quang Huy', 'Cao Bảo Trâm', 'Lâm Minh Tâm', 'Tạ Hải Yến',
  'Nguyễn Anh Khoa', 'Trần Thanh Lam', 'Lê Quốc Việt', 'Phạm Hồng Nhung', 'Hoàng Đức Lâm',
  'Vũ Tú Anh', 'Đặng Minh Hiếu', 'Bùi Ngọc Diệp', 'Đỗ Khánh Linh', 'Hồ Gia Phúc',
  'Phan Thanh Tùng', 'Võ Minh Thư', 'Ngô Hải Anh', 'Dương Hoài An', 'Lý Đức Thịnh',
  'Mai Phương Linh', 'Đinh Nhật Tân', 'Cao Ngọc Ánh', 'Lâm Gia Khánh', 'Tạ Thanh Hằng',
  'Nguyễn Trung Hiếu', 'Trần Bảo An', 'Lê Ngọc Dung', 'Phạm Quốc Cường', 'Hoàng Mai Chi',
  'Vũ Anh Dũng', 'Đặng Hồng Anh', 'Bùi Đức Trí', 'Đỗ Minh Ngọc', 'Hồ Quang Tú',
];

export function dataset(scope) {
  assert.match(scope, /^[a-f0-9]{8}$/);
  const people = (role, names) => names.map((name, i) => ({
    role, index: i + 1,
    email: `${role === 'PT' ? 'pt' : 'member'}${String(i + 1).padStart(2, '0')}.${scope}@example.invalid`,
    fullName: name,
  }));
  return {scope, pts: people('PT', trainerNames), members: people('MEMBER', memberNames), plans: [
    {name: 'Khởi động 30 ngày', durationDays: 30, price: 300000},
    {name: 'Đồng hành 90 ngày', durationDays: 90, price: 750000},
    {name: 'Bền bỉ 180 ngày', durationDays: 180, price: 1200000},
  ]};
}

// Same 90-minute windows for different PTs are legal. Three days, morning + afternoon.
export function slotTimes(policy, now = Date.now()) {
  for (const field of ['maxAdvanceDays', 'minNoticeHours', 'cancelDeadlineHours', 'maxFutureBookings']) {
    assert(Number.isSafeInteger(policy[field]) && policy[field] >= 0, 'Invalid booking policy');
  }
  assert(policy.maxFutureBookings >= 1, 'Policy must allow a future booking');
  let morning = Math.floor((now + 7 * HOUR) / DAY) * DAY - 7 * HOUR + 9 * HOUR;
  const earliest = now + (Math.max(24, policy.minNoticeHours, policy.cancelDeadlineHours) + 2) * HOUR;
  while (morning < earliest) morning += DAY;
  const times = Array.from({length: 6}, (_, i) => {
    const start = morning + Math.floor(i / 2) * DAY + (i % 2) * 7 * HOUR;
    return {startAt: new Date(start).toISOString(), endAt: new Date(start + 90 * 60000).toISOString()};
  });
  // Leave an hour for setup. Every initial plan covers at least 30 inclusive business dates.
  assert(Date.parse(times[5].endAt) + HOUR <= now + Math.min(policy.maxAdvanceDays, 28) * DAY,
    'Existing policy cannot fit three demo days; configure it explicitly before seeding');
  return times;
}

export function properties(text) {
  return Object.fromEntries(text.split(/\r?\n/).filter(line => line.includes('=') && !line.startsWith('#'))
    .map(line => {const i = line.indexOf('='); return [line.slice(0, i), line.slice(i + 1).replace(/\\([:=!# ])/g, '$1')];}));
}

export class SeedHttpError extends Error {
  constructor(method, path, status, expected) {
    super(`${method} ${path}: HTTP ${status}, expected ${expected}`);
  }
}

export function httpClient(fetcher = fetch) {
  return async (method, path, token, body, expected = 200, extra = {}) => {
    const response = await fetcher(API + path, {method, redirect: 'error',
      headers: {...extra, ...(token ? {Authorization: `Bearer ${token}`} : {}),
        ...(body !== undefined ? {'Content-Type': 'application/json'} : {})},
      body: body === undefined ? undefined : JSON.stringify(body), signal: AbortSignal.timeout(20000)});
    // Never expose response bodies, OTPs, passwords or JWTs in an exception/log.
    if (response.status !== expected) throw new SeedHttpError(method, path, response.status, expected);
    return response.json();
  };
}

export async function seed({api, takeOtp, state, password, admin, save, now = Date.now, progress = () => {}}) {
  const login = async actor => {
    const response = await api('POST', '/auth/login', null, {email: actor.email, password: actor.password ?? password});
    assert(response.role === actor.role && typeof response.accessToken === 'string', 'Login role/token mismatch');
    const claims = JSON.parse(Buffer.from(response.accessToken.split('.')[1], 'base64url').toString('utf8'));
    assert(claims.sub === actor.userId, 'API does not match the selected fixture identity');
    return response.accessToken;
  };
  let adminToken = await login(admin), adminLoginAt = now();
  const adminAuth = async () => {
    if (now() - adminLoginAt > 5 * 60000) {adminToken = await login(admin); adminLoginAt = now();}
    return adminToken;
  };
  const step = async (label, action) => {
    assert(!state.steps.some(s => s.label === label), 'Write already attempted; reconcile private intent first');
    const entry = {label, status: 'INTENT', at: new Date(now()).toISOString()};
    state.steps.push(entry); await save();
    const result = await action();
    entry.status = 'ACKNOWLEDGED'; await save();
    return result;
  };
  if (state.status === 'COMPLETE') return verify({api, state, password, login, adminToken});
  assert(state.status === 'NEW', 'Partial seed: do not replay writes; inspect exact emails/UUIDs in private state');
  const spec = dataset(state.scope);
  // No write before all email collisions and the existing effective policy are checked.
  const [members, pts] = await Promise.all([
    api('GET', '/admin/members', adminToken), api('GET', '/admin/personal-trainers', adminToken),
  ]);
  const emails = new Set([...members, ...pts].map(a => a.email.toLowerCase()));
  assert([...spec.pts, ...spec.members].every(a => !emails.has(a.email)), 'Demo email collision; nothing was created');
  // Deliberately require an existing policy: the seed never silently overwrites global configuration.
  const policy = await api('GET', '/admin/booking-policy', adminToken);
  await api('GET', '/admin/payment-simulator/transactions', adminToken);
  const times = slotTimes(policy, now());
  state.policy = policy; state.times = times; state.status = 'RUNNING'; await save();
  for (let i = 0; i < spec.plans.length; i++) {
    const plan = await step(`plan:${i}`, () => api('POST', '/admin/membership-plans', adminToken, spec.plans[i], 201));
    uuid(plan.id); state.plans.push(plan); await save();
  }
  for (const person of [...spec.pts, ...spec.members]) {
    const label = `${person.role}:${person.index}`;
    const account = await step(`account:${label}`, () => adminAuth().then(token => api('POST',
      `/admin/${person.role === 'PT' ? 'personal-trainers' : 'members'}`, token,
      {email: person.email, fullName: person.fullName}, 201)));
    uuid(account.userId); uuid(account.profileId);
    assert(account.role === person.role && account.email === person.email && account.status === 'DISABLED' &&
      account.activationPending === true && account.userId !== account.profileId, 'Unexpected created account identity/state');
    const actor = {...person, userId: account.userId, profileId: account.profileId, status: 'DISABLED'};
    state.actors.push(actor); await save();
    const prefix = `/auth/${person.role.toLowerCase()}-activation`;
    await step(`otp:${label}`, () => api('POST', prefix + '/request-otp', null, {email: actor.email}, 202));
    const otp = await takeOtp(actor.email);
    assert.match(otp, /^[0-9]{6}$/);
    const grant = await step(`verify:${label}`, () => api('POST', prefix + '/verify-otp', null, {email: actor.email, otp}));
    assert(typeof grant.verificationToken === 'string' && grant.verificationToken.length === 43, 'Invalid activation grant');
    const done = await step(`password:${label}`, () => api('POST', prefix + '/password', null,
      {verificationToken: grant.verificationToken, password}));
    assert(done.status === 'ACTIVE', 'Account did not activate'); actor.status = 'ACTIVE'; await save();
    // Prove that this account can actually log in; tokens are never persisted.
    await login(actor);
    if (actor.role === 'MEMBER') {
      const plan = state.plans[(actor.index - 1) % 3];
      actor.activationKey = randomUUID(); actor.receiptRef = `DEMO-${state.scope}-${String(actor.index).padStart(2, '0')}`;
      await save();
      actor.activation = await step(`membership:${label}`, () => adminAuth().then(token => api('POST',
        `/admin/members/${actor.profileId}/activate-membership`, token,
        {planId: plan.id, amountCollected: plan.price, receiptRef: actor.receiptRef, note: 'Dữ liệu tổng hợp phục vụ bảo vệ FitCenter'},
        201, {'Idempotency-Key': actor.activationKey})));
      assert(actor.activation.memberId === actor.profileId && actor.activation.membership.status === 'ACTIVE' &&
        actor.activation.payment.status === 'SUCCESS', 'Membership activation mismatch'); await save();
    }
    progress(`Activated ${state.actors.length}/70 synthetic accounts`);
  }
  const trainers = state.actors.filter(a => a.role === 'PT'), gymMembers = state.actors.filter(a => a.role === 'MEMBER');
  for (const pt of trainers) {
    const token = await login(pt);
    for (let i = 0; i < times.length; i++) {
      const slot = await step(`slot:${pt.index}:${i}`, () => api('POST', '/pt/availability', token, times[i], 201));
      uuid(slot.id); assert(slot.status === 'AVAILABLE', 'New slot is not available');
      state.slots.push({...slot, ownerProfileId: pt.profileId, sequence: i}); await save();
    }
  }
  for (let i = 0; i < 40; i++) {
    const member = gymMembers[i], pt = trainers[i < 30 ? i % 20 : i - 30];
    const sequence = i < 30 ? Math.floor(i / 20) : 2;
    const slot = state.slots.find(s => s.ownerProfileId === pt.profileId && s.sequence === sequence);
    const token = await login(member);
    let booking = await step(`booking:${member.index}`, () => api('POST', '/bookings', token,
      {ptId: pt.profileId, slotId: slot.id}, 201));
    assert(booking.memberId === member.profileId && booking.ptId === pt.profileId &&
      booking.slotId === slot.id && booking.status === 'CONFIRMED', 'Booking identity/state mismatch');
    state.bookings.push(booking); await save();
    if (i >= 30) {
      const cancelled = await step(`cancel:${member.index}`, () => api('POST', `/bookings/${booking.id}/cancel`, token, {}));
      assert(cancelled.id === booking.id && cancelled.status === 'CANCELLED', 'Cancellation mismatch');
      Object.assign(booking, cancelled); await save();
    }
  }
  for (let i = 0; i < 9; i++) {
    const member = gymMembers[i], plan = state.plans[(i + 1) % 3], token = await login(member);
    const key = randomUUID(); state.renewalKeys.push({memberId: member.profileId, key}); await save();
    const quote = await step(`renewal:${member.index}`, () => api('POST', `/memberships/${member.activation.membership.id}/renewals`, token,
      {planId: plan.id}, 201, {'Idempotency-Key': key}));
    assert(quote.status === 'PENDING', 'Renewal must start pending');
    state.renewals.push(quote); await save();
    const outcome = i < 5 ? 'SUCCESS' : i < 7 ? 'PENDING' : i === 7 ? 'FAILED' : 'CANCELLED';
    if (outcome !== 'PENDING') {
      const result = await step(`result:${member.index}`, () => adminAuth().then(adminToken => api('POST',
        `/admin/payment-simulator/transactions/${quote.id}/results`, adminToken,
        {eventId: randomUUID(), providerRef: quote.providerRef, amount: Number(quote.amount), currency: quote.currency, status: outcome})));
      assert(result.id === quote.id && result.status === outcome, 'Simulator result mismatch');
      Object.assign(quote, result); await save();
    }
  }
  const counts = await verify({api, state, password, login, adminToken: await adminAuth()});
  state.status = 'COMPLETE'; state.verifiedAt = new Date(now()).toISOString(); state.counts = counts; await save();
  return counts;
}

export async function verify({api, state, login, adminToken}) {
  const [members, pts] = await Promise.all([api('GET', '/admin/members', adminToken), api('GET', '/admin/personal-trainers', adminToken)]);
  assert(state.actors.length === 70 && state.plans.length === 3 && state.slots.length === 120 && state.bookings.length === 40 && state.renewals.length === 9,
    'Incomplete private seed ledger');
  const from = new Date(Date.parse(state.times[0].startAt) - DAY).toISOString();
  const to = new Date(Date.parse(state.times[5].endAt) + DAY).toISOString();
  const range = '?' + new URLSearchParams({from, to});
  let paidPeriods = 0;
  for (const actor of state.actors) {
    const account = (actor.role === 'PT' ? pts : members).find(a => a.userId === actor.userId);
    assert(account && account.profileId === actor.profileId && account.email === actor.email && account.fullName === actor.fullName && account.status === 'ACTIVE', 'Readback account mismatch');
    const token = await login(actor);
    if (actor.role === 'PT') {
      const slots = await api('GET', '/pt/slots' + range, token);
      for (const slot of state.slots.filter(s => s.ownerProfileId === actor.profileId)) {
        const row = slots.find(s => s.id === slot.id);
        const booked = state.bookings.some(b => b.slotId === slot.id && b.status === 'CONFIRMED');
        assert(row && Date.parse(row.startAt) === Date.parse(slot.startAt) && row.status === (booked ? 'BOOKED' : 'AVAILABLE'), 'Slot readback mismatch');
      }
      const bookings = await api('GET', '/pt/bookings' + range, token);
      for (const booking of state.bookings.filter(b => b.ptId === actor.profileId))
        assert(bookings.some(b => b.id === booking.id && b.memberId === booking.memberId && b.status === booking.status), 'PT booking readback mismatch');
    } else {
      const memberships = await api('GET', '/memberships/me', token);
      assert(memberships.some(m => m.id === actor.activation.membership.id && m.status === 'ACTIVE'), 'Membership readback mismatch');
      const coverage = await api('GET', `/memberships/${actor.activation.membership.id}/periods`, token);
      assert(coverage.periods.every(period => state.plans.some(plan => plan.id === period.planId && plan.name === period.planName)), 'Paid period plan-name readback mismatch');
      assert(coverage.periods.length === (actor.index <= 5 ? 2 : 1) && coverage.periods.some(p => p.phase === 'CURRENT') &&
        (actor.index > 5 || coverage.periods.some(p => p.phase === 'NEXT')), 'Paid coverage readback mismatch');
      paidPeriods += coverage.periods.length;
      const bookings = await api('GET', '/bookings/me' + range, token);
      for (const booking of state.bookings.filter(b => b.memberId === actor.profileId))
        assert(bookings.some(b => b.id === booking.id && b.ptId === booking.ptId && b.status === booking.status), 'Member booking readback mismatch');
      if (actor.index <= 9) {
        const payments = await api('GET', '/payments/me', token), quote = state.renewals[actor.index - 1];
        assert(payments.some(p => p.id === quote.id && p.status === quote.status && p.planName === quote.planName), 'Payment readback mismatch');
      }
    }
  }
  const counts = {pts: state.actors.filter(a => a.role === 'PT').length, members: state.actors.filter(a => a.role === 'MEMBER').length,
    plans: state.plans.length, memberships: state.actors.filter(a => a.activation).length, slots: state.slots.length,
    confirmedBookings: state.bookings.filter(b => b.status === 'CONFIRMED').length,
    cancelledBookings: state.bookings.filter(b => b.status === 'CANCELLED').length, renewalPayments: state.renewals.length, paidPeriods};
  assert.deepEqual(counts, EXPECTED, 'Seed counts differ from the requested demo dataset');
  return counts;
}

async function privateDirectory(path) {
  assert(path, 'Private demo directory required');
  const full = await realpath(resolve(path)), root = await realpath(resolve(process.env.LOCALAPPDATA, 'Temp'));
  assert(full.toLowerCase().startsWith((root + sep).toLowerCase()), 'Use a private directory under LOCALAPPDATA/Temp');
  for (let current = full; ; current = dirname(current)) {
    try {await lstat(resolve(current, '.git')); throw new Error('Private state must be outside Git');}
    catch (error) {if (error.code !== 'ENOENT') throw error;}
    const info = await lstat(current); assert(!info.isSymbolicLink(), 'Private directory must not be redirected');
    if (dirname(current) === current) break;
  }
  return full;
}

async function guard(dir, expectedContainerId) {
  const versions=approvedHistory(JSON.parse(await readFile(new URL('../../database/core-demo-candidate.json',import.meta.url),'utf8')));
  assert(process.env.PGPASSWORD, 'Use Seed-DemoData.ps1 to load the selected private resource credential');
  const resource = JSON.parse(await readFile(resolve(dir, 'account-resource.json'), 'utf8'));
  const run = JSON.parse(await readFile(resolve(dir, 'current-run.json'), 'utf8'));
  assert.match(expectedContainerId ?? '', /^[a-f0-9]{64}$/); assert.equal(resource.containerId, expectedContainerId);
  const docker = (...args) => execFileSync('docker', ['--context', 'desktop-linux', ...args], {encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe']}).trim();
  assert.equal(JSON.parse(docker('context', 'inspect', 'desktop-linux'))[0].Endpoints.docker.Host, 'npipe:////./pipe/dockerDesktopLinuxEngine');
  verifyAccountResource(resource, JSON.parse(docker('inspect', resource.container))[0]);
  assert.match(run.nonce, /^[a-f0-9]{12}$/); assert.equal(run.history, `fitcenter_account_${run.nonce}_history_test`);
  assert(resource.runs.some(r => r.nonce === run.nonce && r.history === run.history), 'Run authority mismatch');
  const sql = query => docker('exec', '-e', 'PGPASSWORD', expectedContainerId, 'psql', '-X', '-A', '-t', '-v', 'ON_ERROR_STOP=1',
    '-h', '127.0.0.1', '-U', 'fitcenter_account_app', '-d', run.history, '-c', query);
  assert.equal(sql("SELECT current_database()||'|'||current_user||'|'||(rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)::text||'|'||(SELECT string_agg(version,',' ORDER BY installed_rank) FROM flyway_schema_history WHERE success) FROM pg_roles WHERE rolname=current_user"),
    `${run.history}|fitcenter_account_app|false|${versions}`);
  const fixture = properties(await readFile(resolve(dir, 'demo-fixture.properties'), 'utf8'));
  assert.equal(fixture.historyDatabase, run.history); assert.equal(fixture.seeded, 'true'); uuid(fixture['admin.userId']);
  const rows = JSON.parse(sql(`SELECT coalesce(json_agg(x),'[]') FROM (SELECT id,email,role,status FROM users WHERE id='${fixture['admin.userId']}'::uuid)x`));
  assert(rows.length === 1 && rows[0].email === fixture['admin.email'] && rows[0].role === 'ADMIN' && rows[0].status === 'ACTIVE', 'Admin authority mismatch');
  return {fixture, run};
}

export async function main(args = process.argv.slice(2)) {
  assert(args.length === 2, 'Usage: node seed-demo-data.mjs PRIVATE_DEMO_DIRECTORY FULL_CONTAINER_ID');
  const dir = await privateDirectory(args[0]);
  const {fixture, run} = await guard(dir, args[1]);
  const key = (await readFile(resolve(dir, 'mail-control.key'), 'utf8')).trim(); assert.match(key, /^[a-f0-9]{64}$/);
  const probe = await fetch(MAIL, {method: 'POST', redirect: 'error', headers: {'Content-Type': 'application/json', 'X-Test-Mail-Key': key},
    body: JSON.stringify({email: `seed-probe-${randomUUID()}@example.invalid`}), signal: AbortSignal.timeout(10000)});
  assert.equal(probe.status, 404, 'Authenticated loopback mail sink must be ready before any account is created');
  const folder = resolve(dir, 'presentation-data'); await mkdir(folder, {recursive: true});
  const lock = resolve(folder, 'seed.lock'); await writeFile(lock, 'Private seed in progress; do not delete without reconciling state.', {flag: 'wx'});
  try {
    const stateFile = resolve(folder, 'seed-state.private.json'), credentialFile = resolve(folder, 'password.private.json');
    let state, password;
    try {state = JSON.parse(await readFile(stateFile, 'utf8')); password = JSON.parse(await readFile(credentialFile, 'utf8')).password;}
    catch (error) {
      if (error.code !== 'ENOENT') throw error;
      // CreateNew prevents a missing credential file from replacing an existing ledger.
      password = randomBytes(12).toString('base64url');
      state = {format: 1, run: run.nonce, scope: randomBytes(4).toString('hex'), status: 'NEW',
        actors: [], plans: [], slots: [], bookings: [], renewals: [], renewalKeys: [], steps: []};
      await writeFile(stateFile, JSON.stringify(state, null, 2), {flag: 'wx'});
      await writeFile(credentialFile, JSON.stringify({password}), {flag: 'wx'});
    }
    assert.equal(state.run, run.nonce);
    const save = async () => {const next = stateFile + '.next'; await writeFile(next, JSON.stringify(state, null, 2)); await rename(next, stateFile);};
    const api = httpClient();
    const takeOtp = async email => {
      const response = await fetch(MAIL, {method: 'POST', redirect: 'error', headers: {'Content-Type': 'application/json', 'X-Test-Mail-Key': key},
        body: JSON.stringify({email}), signal: AbortSignal.timeout(10000)});
      assert(response.status === 200, 'Loopback test mail did not deliver an activation code'); return (await response.json()).otp;
    };
    const counts = await seed({api, takeOtp, state, password,
      admin: {email: fixture['admin.email'], password: fixture['admin.password'], userId: fixture['admin.userId'], role: 'ADMIN'},
      save, progress: message => console.log(message)});
    const handoff = ['FitCenter presentation data — SYNTHETIC, local demo only',
      `Scope: ${state.scope}`, `First session: ${state.times[0].startAt} (display in Asia/Ho_Chi_Minh)`,
      `Shared demo password: ${password}`, '',
      'Member 01: confirmed booking + CURRENT/NEXT; Member 31: cancelled booking; Member 41: no booking.',
      'Renewals: members 01–05 SUCCESS; 06–07 PENDING; 08 FAILED; 09 CANCELLED.', '',
      ...state.actors.map(a => `${a.role}\t${String(a.index).padStart(2, '0')}\t${a.fullName}\t${a.email}`), ''].join('\n');
    await writeFile(resolve(folder, 'accounts.private.txt'), handoff);
    console.log(JSON.stringify({status: state.status, counts, handoff: resolve(folder, 'accounts.private.txt')}));
  } finally {await unlink(lock);}
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch(error => {
    if (error instanceof SeedHttpError) console.error(error.message);
    console.error('Demo seed stopped. Inspect private state and service health; no writes are automatically replayed. No credentials are printed.'); process.exitCode = 1;
  });
}
