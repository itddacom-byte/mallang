// 에뮬레이터에서 보안 규칙 + 서버 함수를 실제 앱처럼 호출해 보는 종합 테스트
// 실행: cd tests && npm test   (Java 25 이상 필요)
import { initializeApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, createUserWithEmailAndPassword } from 'firebase/auth';
import {
  getFirestore, connectFirestoreEmulator, doc, setDoc, getDoc, updateDoc, addDoc, collection, serverTimestamp, deleteField,
} from 'firebase/firestore';
import { getFunctions, connectFunctionsEmulator, httpsCallable } from 'firebase/functions';
import { getStorage, connectStorageEmulator, ref, uploadBytes, getBytes } from 'firebase/storage';
import { createRequire } from 'node:module';
import { query, where, getDocs } from 'firebase/firestore';
import assert from 'node:assert/strict';

process.env.GCLOUD_PROJECT = 'demo-mallang';
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
const require = createRequire(new URL('../functions/package.json', import.meta.url));
const { expireDue } = require('./lib/requests.js'); // 예약 함수 본체를 직접 실행
const admin = require('firebase-admin/firestore');
const adb = admin.getFirestore();
const adminAuth = require('firebase-admin/auth').getAuth();
const { createHash } = await import('node:crypto');
const digest = (p) => createHash('sha256').update(p).digest('hex');
async function verifyPhone(u, phone) {
  await adminAuth.updateUser(u.uid, { phoneNumber: phone });
  await u.auth.currentUser.getIdToken(true);
  return u.call('registerPhone', {});
}
const blockOf = async (a, b) => (await adb.doc(`private/${a.uid}/blocks/${b.uid}`).get());

const results = [];
async function t(name, fn) {
  try { await fn(); results.push(['ok', name]); } catch (e) { results.push(['FAIL', name, e.message, e.code ?? '', JSON.stringify(e.details ?? '')]); }
}
const denied = async (p) => { await assert.rejects(p); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function until(fn, ms = 15000) {
  const end = Date.now() + ms;
  for (;;) { const v = await fn(); if (v) return v; if (Date.now() > end) throw new Error('timeout'); await sleep(300); }
}

let n = 0;
async function newUser(gender, lookingFor, nick) {
  const app = initializeApp({ projectId: 'demo-mallang', apiKey: 'demo', storageBucket: 'demo-mallang.appspot.com' }, `u${n++}`);
  const auth = getAuth(app); connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  const db = getFirestore(app); connectFirestoreEmulator(db, '127.0.0.1', 8080);
  const fns = getFunctions(app, 'asia-northeast3'); connectFunctionsEmulator(fns, '127.0.0.1', 5001);
  const st = getStorage(app); connectStorageEmulator(st, '127.0.0.1', 9199);
  const cred = await createUserWithEmailAndPassword(auth, `${nick}@test.dev`, 'password123');
  const uid = cred.user.uid;
  const profile = {
    nick, age: 27, gender, lookingFor, area: '서울', job: '회사원', intro: '반가워요 잘 부탁드려요 :)',
    question: '요즘 빠진 취미는?', photos: [`photos/${uid}/1.jpg`], tags: ['책'], updatedAt: serverTimestamp(),
  };
  await setDoc(doc(db, 'users', uid), profile);
  await until(async () => (await adb.doc(`private/${uid}`).get()).get('welcomed'));
  const call = (name, data) => httpsCallable(fns, name)(data).then((r) => r.data);
  return { uid, db, st, call, profile, auth };
}
const hearts = async (u) => (await adb.doc(`private/${u.uid}`).get()).get('hearts');

const A = await newUser('m', 'f', 'aaa');
const B = await newUser('f', 'm', 'bbb');
const C = await newUser('m', 'f', 'ccc');
const D = await newUser('m', 'f', 'ddd');

await t('가입하면 하트 9개와 활성 상태', async () => {
  assert.equal(await hearts(A), 9);
  assert.equal((await adb.doc(`users/${A.uid}`).get()).get('active'), true);
});
await t('본인이 인증 배지를 달 수 없음', () => denied(updateDoc(doc(A.db, 'users', A.uid), { verified: true })));
await t('본인이 응답률을 바꿀 수 없음', () => denied(updateDoc(doc(A.db, 'users', A.uid), { responseRate: 50 })));
await t('본인이 하트를 바꿀 수 없음', () => denied(setDoc(doc(A.db, 'private', A.uid), { hearts: 999 }, { merge: true })));
await t('만 19세 미만 프로필 거부', () => denied(updateDoc(doc(A.db, 'users', A.uid), { age: 18 })));
await t('남의 프로필 수정 불가', () => denied(updateDoc(doc(A.db, 'users', B.uid), { nick: 'x' })));
await t('푸시 토큰과 약관 동의 저장', () => setDoc(doc(A.db, 'private', A.uid), { fcmTokens: ['t1'], consents: { terms: true } }, { merge: true }));
await t('관심사 6개 이상 거부', () => denied(updateDoc(doc(A.db, 'users', A.uid), { tags: ['a', 'b', 'c', 'd', 'e', 'f'] })));
await t('위치 저장 (약 1km 단위)', async () => {
  await setDoc(doc(A.db, 'private', A.uid), { consents: { location: true }, loc: { lat: 37.57, lng: 126.98 } }, { merge: true });
  await setDoc(doc(B.db, 'private', B.uid), { consents: { location: true }, loc: { lat: 37.55, lng: 127.0 } }, { merge: true });
});
await t('이상한 위치 값 거부', () => denied(setDoc(doc(A.db, 'private', A.uid), { loc: { lat: 200, lng: 0 } }, { merge: true })));
await t('남의 위치를 직접 읽을 수 없음', () => denied(getDoc(doc(A.db, 'private', B.uid))));
await t('거리: 둘 다 켠 사람만, 대략적인 km 로', async () => {
  const r = await A.call('distances', { uids: [B.uid, D.uid] });
  assert.equal(r.km[B.uid], 3);
  assert.equal(r.km[D.uid], undefined);
  assert.equal(JSON.stringify(r).includes('lat'), false);
});
await t('위치를 끄면 거리가 사라짐', async () => {
  await setDoc(doc(B.db, 'private', B.uid), { consents: { location: false }, loc: deleteField() }, { merge: true });
  const r = await A.call('distances', { uids: [B.uid] });
  assert.equal(r.km[B.uid], undefined);
});
await t('대화방을 앱이 직접 만들 수 없음', () => denied(setDoc(doc(A.db, 'matches', 'x_y'), { users: [A.uid, B.uid] })));

await t('한마디가 5자 미만이면 신청 거부', () => denied(A.call('sendRequest', { to: B.uid, answer: '안녕' })));
await t('대화 신청: 하트 3개 차감', async () => {
  await A.call('sendRequest', { to: B.uid, answer: '요즘은 러닝에 빠졌어요!' });
  assert.equal(await hearts(A), 6);
});
const AB = [A.uid, B.uid].sort().join('_');
await t('같은 상대에게 중복 신청 불가', () => denied(A.call('sendRequest', { to: B.uid, answer: '한 번 더 신청해요' })));
await t('수락 전에는 메시지 불가', () => denied(addDoc(collection(A.db, 'matches', AB, 'messages'), { sender: A.uid, text: 'hi', sentAt: serverTimestamp() })));
await t('신청한 사람이 스스로 수락 불가', () => denied(A.call('respondRequest', { matchId: AB, accept: true })));
await t('제3자가 대화방을 읽을 수 없음', () => denied(getDoc(doc(C.db, 'matches', AB))));
await t('받은 사람이 수락', async () => {
  await B.call('respondRequest', { matchId: AB, accept: true });
  assert.equal((await adb.doc(`matches/${AB}`).get()).get('status'), 'active');
});
await t('수락 후 메시지 전송, 미리보기 갱신', async () => {
  await addDoc(collection(A.db, 'matches', AB, 'messages'), { sender: A.uid, text: '반가워요', sentAt: serverTimestamp() });
  await until(async () => (await adb.doc(`matches/${AB}`).get()).get('lastText') === '반가워요');
});
await t('남의 이름으로 메시지 불가', () => denied(addDoc(collection(A.db, 'matches', AB, 'messages'), { sender: B.uid, text: 'x', sentAt: serverTimestamp() })));
await t('제3자는 메시지 불가', () => denied(addDoc(collection(C.db, 'matches', AB, 'messages'), { sender: C.uid, text: 'x', sentAt: serverTimestamp() })));
await t('응답한 사람의 응답률 100%', async () => assert.equal((await adb.doc(`users/${B.uid}`).get()).get('responseRate'), 100));

const CB = [C.uid, B.uid].sort().join('_');
await t('거절하면 신청자에게 하트 환불', async () => {
  await C.call('sendRequest', { to: B.uid, answer: '저도 러닝 좋아해요' });
  assert.equal(await hearts(C), 6);
  await B.call('respondRequest', { matchId: CB, accept: false });
  assert.equal(await hearts(C), 9);
  assert.equal((await adb.doc(`matches/${CB}`).get()).get('status'), 'declined');
});

const DB = [D.uid, B.uid].sort().join('_');
await t('48시간 지나면 만료되고 환불, 응답률 하락', async () => {
  await D.call('sendRequest', { to: B.uid, answer: '주말에 뭐 하세요?' });
  assert.equal(await hearts(D), 6);
  await adb.doc(`matches/${DB}`).update({ expiresAt: admin.Timestamp.fromMillis(Date.now() - 1000) });
  await expireDue();
  assert.equal((await adb.doc(`matches/${DB}`).get()).get('status'), 'expired');
  assert.equal(await hearts(D), 9);
  assert.equal((await adb.doc(`users/${B.uid}`).get()).get('responseRate'), 67); // 3건 중 2건 응답
});
await t('만료된 신청은 수락 불가', () => denied(B.call('respondRequest', { matchId: DB, accept: true })));

await t('하루 5회 한도', async () => {
  await adb.doc(`private/${A.uid}`).update({ hearts: 100 });
  const others = [];
  for (let i = 0; i < 5; i++) others.push(await newUser('f', 'm', `f${i}`));
  for (let i = 0; i < 4; i++) await A.call('sendRequest', { to: others[i].uid, answer: '안녕하세요 반가워요' });
  await denied(A.call('sendRequest', { to: others[4].uid, answer: '안녕하세요 반가워요' }));
});
await t('하트가 부족하면 신청 불가', async () => {
  await adb.doc(`private/${D.uid}`).update({ hearts: 2 });
  const e = await newUser('f', 'm', 'eee');
  await denied(D.call('sendRequest', { to: e.uid, answer: '안녕하세요 반가워요' }));
});

// 관심 표시 + "나에게 관심 있는 사람 보기" 구독
await t('관심 표시: 숫자는 보이지만 구독 전엔 누구인지 안 보임', async () => {
  await C.call('markInterest', { target: B.uid });
  await D.call('markInterest', { target: B.uid });
  await D.call('markInterest', { target: B.uid }); // 두 번 눌러도 한 번
  const r = await B.call('interestedInMe', {});
  assert.equal(r.count, 2);
  assert.equal(r.plus, false);
  assert.deepEqual(r.uids, []);
});
await t('자기 자신에게 관심 표시 불가', () => denied(A.call('markInterest', { target: A.uid })));
await t('관심 기록은 앱에서 직접 읽거나 쓸 수 없음', async () => {
  await denied(getDoc(doc(B.db, 'interests', B.uid, 'from', C.uid)));
  await denied(setDoc(doc(A.db, 'interests', B.uid, 'from', A.uid), { by: A.uid, at: serverTimestamp() }));
});
await t('구독 상태를 스스로 켤 수 없음', () => denied(updateDoc(doc(B.db, 'private', B.uid), { plus: { until: new Date(Date.now() + 864e5) } })));
await t('알 수 없는 구독 상품은 거절', () => denied(B.call('verifySubscription', { platform: 'android', productId: 'hearts_15', token: 'x' })));
await t('구독 중이면 누가 관심을 보였는지 보임', async () => {
  await adb.doc(`private/${B.uid}`).set({ plus: { productId: 'plus_monthly', until: admin.Timestamp.fromMillis(Date.now() + 864e5) } }, { merge: true });
  const r = await B.call('interestedInMe', {});
  assert.equal(r.plus, true);
  assert.deepEqual(new Set(r.uids), new Set([C.uid, D.uid]));
});
await t('구독이 끝나면 다시 숨김', async () => {
  await adb.doc(`private/${B.uid}`).set({ plus: { until: admin.Timestamp.fromMillis(Date.now() - 1000) } }, { merge: true });
  const r = await B.call('interestedInMe', {});
  assert.equal(r.plus, false);
  assert.deepEqual(r.uids, []);
  assert.equal(r.count, 2);
});

// 아는 사람 피하기
await t('전화번호 인증 전에는 연락처를 올릴 수 없음', () => denied(A.call('setAvoidContacts', { hashes: [digest('+821000000000')] })));
await t('토큰에 번호가 없으면 번호 등록 불가', () => denied(A.call('registerPhone', {})));
await t('연락처에 있는 회원과 서로 숨김', async () => {
  await verifyPhone(A, '+821011110001');
  await verifyPhone(B, '+821011110002');
  const r = await A.call('setAvoidContacts', { hashes: [digest('+821011110002'), digest('+821099999999')] });
  assert.equal(r.count, 2);
  assert.equal(r.hidden, undefined); // 회원 수는 알려 주지 않음
  assert.equal((await blockOf(A, B)).get('reason'), 'contact');
  assert.equal((await blockOf(B, A)).get('reason'), 'contact');
  await denied(A.call('sendRequest', { to: B.uid, answer: '안녕하세요 반가워요' }));
  await denied(B.call('markInterest', { target: A.uid }));
});
await t('연락처 목록과 번호 색인은 앱에서 읽거나 쓸 수 없음', async () => {
  await denied(getDoc(doc(A.db, 'private', A.uid, 'avoid', 'list')));
  await denied(updateDoc(doc(A.db, 'private', A.uid), { phone: { hash: 'x' } }));
  await denied(getDoc(doc(A.db, 'phoneIndex', 'x')));
});
await t('잘못된 연락처 값은 거절', () => denied(A.call('setAvoidContacts', { hashes: ['010-1234-5678'] })));
let E;
await t('나중에 가입한 사람도 번호 인증하면 숨김', async () => {
  E = await newUser('f', 'm', 'eee2');
  await A.call('setAvoidContacts', { hashes: [digest('+821011110002'), digest('+821011110003')] });
  assert.equal((await blockOf(A, E)).exists, false);
  const r = await verifyPhone(E, '+821011110003');
  assert.equal(r.hidden, undefined);
  assert.equal((await blockOf(A, E)).get('reason'), 'contact');
  assert.equal((await blockOf(E, A)).get('reason'), 'contact');
});
await t('기능을 끄면 다시 보임', async () => {
  const r = await A.call('setAvoidContacts', { hashes: [] });
  assert.equal(r.count, 0);
  assert.equal((await blockOf(A, B)).exists, false);
  assert.equal((await blockOf(B, A)).exists, false);
  assert.equal((await blockOf(A, E)).exists, false);
});

await t('접속 시각은 지금 시각으로만 저장', async () => {
  await updateDoc(doc(A.db, 'users', A.uid), { lastActive: serverTimestamp() });
  await denied(updateDoc(doc(A.db, 'users', A.uid), { lastActive: new Date(Date.now() + 864e5) }));
});

// 음성·영상 통화
let CALL;
await t('통화: 대화 중인 상대에게 걸고, 받는 사람에게 울림', async () => {
  const r = await A.call('startCall', { matchId: AB, video: true });
  CALL = r.callId;
  assert.ok(r.iceServers.length >= 1);
  const ring = await getDocs(query(collection(B.db, 'calls'), where('callee', '==', B.uid), where('status', '==', 'ringing')));
  assert.equal(ring.docs.length, 1);
});
await t('통화: 제3자는 통화를 볼 수 없음', () => denied(getDoc(doc(C.db, 'calls', CALL))));
await t('통화: 연결 신호는 자기 몫만', async () => {
  await updateDoc(doc(A.db, 'calls', CALL), { offer: { type: 'offer', sdp: 'v=0' } });
  await denied(updateDoc(doc(B.db, 'calls', CALL), { offer: { type: 'offer', sdp: 'x' } }));
  await denied(updateDoc(doc(A.db, 'calls', CALL), { status: 'active' }));
  await addDoc(collection(B.db, 'calls', CALL, 'candidates'), { from: B.uid, candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0 });
  await denied(addDoc(collection(B.db, 'calls', CALL, 'candidates'), { from: A.uid, candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0 }));
});
await t('통화: 거는 사람은 받기 불가, 받는 사람이 받고 끊으면 채팅에 기록', async () => {
  await denied(A.call('answerCall', { callId: CALL }));
  await B.call('answerCall', { callId: CALL });
  await updateDoc(doc(B.db, 'calls', CALL), { answer: { type: 'answer', sdp: 'v=0' } });
  await A.call('endCall', { callId: CALL });
  assert.equal((await adb.doc(`calls/${CALL}`).get()).get('status'), 'ended');
  await until(async () => String((await adb.doc(`matches/${AB}`).get()).get('lastText')).includes('영상 통화'));
});
await t('통화: 대화하지 않은 사이는 걸 수 없음', () => denied(C.call('startCall', { matchId: [B.uid, C.uid].sort().join('_'), video: false })));

await t('사진: 본인 업로드, 다른 사용자 열람', async () => {
  await uploadBytes(ref(A.st, `photos/${A.uid}/1.jpg`), new Uint8Array([1, 2, 3]), { contentType: 'image/jpeg' });
  await getBytes(ref(B.st, `photos/${A.uid}/1.jpg`));
});
await t('남의 사진 폴더에 업로드 불가', () => denied(uploadBytes(ref(B.st, `photos/${A.uid}/2.jpg`), new Uint8Array([1]), { contentType: 'image/jpeg' })));
await t('인증 셀카는 아무도 못 봄', async () => {
  await uploadBytes(ref(A.st, `selfies/${A.uid}/s.jpg`), new Uint8Array([1]), { contentType: 'image/jpeg' });
  await denied(getBytes(ref(B.st, `selfies/${A.uid}/s.jpg`)));
  await denied(getBytes(ref(A.st, `selfies/${A.uid}/s.jpg`)));
});
await t('셀카 인증을 스스로 승인할 수 없음', () => denied(setDoc(doc(A.db, 'verifications', A.uid), { status: 'approved', path: `selfies/${A.uid}/s.jpg`, requestedAt: serverTimestamp() })));
await t('운영자가 승인하면 인증 배지', async () => {
  await setDoc(doc(A.db, 'verifications', A.uid), { status: 'pending', path: `selfies/${A.uid}/s.jpg`, requestedAt: serverTimestamp() });
  await adb.doc(`verifications/${A.uid}`).update({ status: 'approved' });
  await until(async () => (await adb.doc(`users/${A.uid}`).get()).get('verified') === true);
});

await t('신고하면 바로 차단되고 대화 종료', async () => {
  await addDoc(collection(B.db, 'reports'), { reporter: B.uid, target: A.uid, reason: 'abuse', matchId: AB, createdAt: serverTimestamp() });
  await until(async () => (await adb.doc(`matches/${AB}`).get()).get('status') === 'blocked');
  await denied(addDoc(collection(A.db, 'matches', AB, 'messages'), { sender: A.uid, text: 'x', sentAt: serverTimestamp() }));
});
await t('차단한 사람에게는 신청 불가', async () => {
  await adb.doc(`matches/${AB}`).delete();
  await denied(A.call('sendRequest', { to: B.uid, answer: '다시 신청해요 ㅎㅎ' }));
});
await t('남의 이름으로 신고 불가', () => denied(addDoc(collection(C.db, 'reports'), { reporter: B.uid, target: A.uid, reason: 'abuse', createdAt: serverTimestamp() })));
await t('3명에게 신고되면 둘러보기에서 숨김', async () => {
  for (const u of [C, D]) await addDoc(collection(u.db, 'reports'), { reporter: u.uid, target: A.uid, reason: 'fake', createdAt: serverTimestamp() });
  await until(async () => (await adb.doc(`users/${A.uid}`).get()).get('active') === false);
});
await t('숨김 처리된 사람은 스스로 되돌릴 수 없음', () => denied(updateDoc(doc(A.db, 'users', A.uid), { active: true })));

await t('회원 탈퇴: 프로필·지갑·대화 삭제', async () => {
  await C.call('deleteAccount', {});
  assert.equal((await adb.doc(`users/${C.uid}`).get()).exists, false);
  assert.equal((await adb.doc(`private/${C.uid}`).get()).exists, false);
  assert.equal((await adb.doc(`matches/${CB}`).get()).exists, false);
  assert.equal((await adb.doc(`interests/${B.uid}/from/${C.uid}`).get()).exists, false);
  // 신고 기록을 1년 뒤에 지우려고 탈퇴 시각만 남김
  assert.equal((await adb.doc(`deletedUsers/${C.uid}`).get()).exists, true);
});

await t('탈퇴 기록은 앱에서 읽을 수 없음', async () => {
  await denied(getDoc(doc(B.db, 'deletedUsers', C.uid)));
});

for (const r of results) console.log(r.join(' | '));
const failed = results.filter((r) => r[0] === 'FAIL').length;
console.log(`\n${results.length - failed}/${results.length} 통과`);
process.exit(failed ? 1 : 0);
