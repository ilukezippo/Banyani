import { readFileSync } from 'node:fs';
import { test, before, after, beforeEach } from 'node:test';
import {
  initializeTestEnvironment, assertFails, assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, deleteField, arrayUnion, arrayRemove,
  collection, query, where, getDocs,
} from 'firebase/firestore';

let env;
const H = 'houses/h1';
const users = {
  owner: ['u1', 'owner@x.com'],
  editor: ['u2', 'ed@x.com'],
  viewer: ['u3', 'view@x.com'],
  stranger: ['u4', 'str@x.com'],
  ahmad: ['u5', 'ahmad@gmail.com'],
};
const db = (who, verified = true) => env.authenticatedContext(users[who][0], { email: users[who][1], email_verified: verified }).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'banyani-test',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});
after(async () => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, H), {
      name: 'بيتي', ownerUid: 'u1',
      members: { u1: 'owner', u2: 'editor', u3: 'viewer' },
      memberEmails: { u1: 'owner@x.com', u2: 'ed@x.com', u3: 'view@x.com' },
      memberUids: ['u1', 'u2', 'u3'],
    });
    await setDoc(doc(f, `${H}/txns/t1`), { type: 'payment', amountFils: 5 });
    await setDoc(doc(f, `${H}/audit/a1`), { uid: 'u1', summary: 's' });
    await setDoc(doc(f, 'invites/h1_ahmad@gmail.com'), {
      houseId: 'h1', houseName: 'بيتي', email: 'ahmad@gmail.com', role: 'viewer', invitedBy: 'u1', status: 'pending',
    });
  });
});

const txn = { type: 'payment', amountFils: 7, accountId: 'a', createdBy: 'u2', updatedBy: 'u2' };

test('nonmember_cannot_read', async () => {
  await assertFails(getDoc(doc(db('stranger'), `${H}/txns/t1`)));
  await assertFails(getDoc(doc(db('stranger'), H)));
});
test('member_can_read', async () => {
  await assertSucceeds(getDoc(doc(db('viewer'), `${H}/txns/t1`)));
  await assertSucceeds(getDoc(doc(db('viewer'), H)));
});
test('my_houses_query_allowed', async () => {
  await assertSucceeds(getDocs(query(collection(db('viewer'), 'houses'), where('memberUids', 'array-contains', 'u3'))));
});
test('viewer_cannot_write_txn', async () => {
  await assertFails(setDoc(doc(db('viewer'), `${H}/txns/t2`), txn));
  await assertFails(deleteDoc(doc(db('viewer'), `${H}/txns/t1`)));
});
test('editor_can_write_txn', async () => {
  await assertSucceeds(setDoc(doc(db('editor'), `${H}/txns/t2`), txn));
  await assertSucceeds(deleteDoc(doc(db('editor'), `${H}/txns/t1`)));
});
test('editor_cannot_change_members', async () => {
  await assertFails(updateDoc(doc(db('editor'), H), { 'members.u3': 'editor' }));
  await assertFails(updateDoc(doc(db('editor'), H), { name: 'x' }));
});
test('owner_can_change_role_and_remove', async () => {
  await assertSucceeds(updateDoc(doc(db('owner'), H), { 'members.u3': 'editor' }));
  await assertSucceeds(updateDoc(doc(db('owner'), H), {
    'members.u2': deleteField(), 'memberEmails.u2': deleteField(), memberUids: arrayRemove('u2'),
  }));
});
test('owner_cannot_change_ownerUid', async () => {
  await assertFails(updateDoc(doc(db('owner'), H), { ownerUid: 'u2' }));
});
test('member_can_leave', async () => {
  await assertSucceeds(updateDoc(doc(db('viewer'), H), {
    'members.u3': deleteField(), 'memberEmails.u3': deleteField(), memberUids: arrayRemove('u3'),
  }));
});
test('viewer_cannot_remove_others', async () => {
  await assertFails(updateDoc(doc(db('viewer'), H), {
    'members.u2': deleteField(), 'memberEmails.u2': deleteField(), memberUids: arrayRemove('u2'),
  }));
});
test('audit_create_by_writer_with_own_uid', async () => {
  await assertSucceeds(setDoc(doc(db('editor'), `${H}/audit/a2`), { uid: 'u2', summary: 'x' }));
  await assertFails(setDoc(doc(db('editor'), `${H}/audit/a3`), { uid: 'u1', summary: 'x' }));
  await assertFails(setDoc(doc(db('viewer'), `${H}/audit/a4`), { uid: 'u3', summary: 'x' }));
});
test('audit_not_updatable', async () => {
  await assertFails(updateDoc(doc(db('owner'), `${H}/audit/a1`), { summary: 'changed' }));
  await assertFails(deleteDoc(doc(db('editor'), `${H}/audit/a1`)));
});
test('owner_can_delete_house_and_audit', async () => {
  await assertSucceeds(deleteDoc(doc(db('owner'), `${H}/audit/a1`)));
  await assertSucceeds(deleteDoc(doc(db('owner'), H)));
});
test('create_house_owner_only_member', async () => {
  const f = db('stranger');
  await assertSucceeds(setDoc(doc(f, 'houses/h2'), {
    name: 'x', ownerUid: 'u4', members: { u4: 'owner' }, memberEmails: { u4: 'str@x.com' }, memberUids: ['u4'],
  }));
  await assertFails(setDoc(doc(f, 'houses/h3'), {
    name: 'x', ownerUid: 'u4', members: { u4: 'owner', u1: 'editor' }, memberEmails: {}, memberUids: ['u4', 'u1'],
  }));
});
const join = (f, role) => {
  const b = writeBatch(f);
  b.update(doc(f, H), {
    'members.u5': role, 'memberEmails.u5': 'ahmad@gmail.com', memberUids: arrayUnion('u5'),
  });
  b.update(doc(f, 'invites/h1_ahmad@gmail.com'), { status: 'accepted' });
  return b.commit();
};
test('invitee_can_join_with_invited_role_only', async () => {
  await assertSucceeds(join(db('ahmad'), 'viewer'));
});
test('invitee_cannot_escalate_role', async () => {
  await assertFails(join(db('ahmad'), 'editor'));
  await assertFails(join(db('ahmad'), 'owner'));
});
test('stranger_cannot_join_without_invite', async () => {
  const f = db('stranger');
  await assertFails(updateDoc(doc(f, H), {
    'members.u4': 'viewer', 'memberEmails.u4': 'str@x.com', memberUids: arrayUnion('u4'),
  }));
});
test('invites_owner_creates_invitee_reads', async () => {
  const inv = { houseId: 'h1', houseName: 'بيتي', email: 'new@x.com', role: 'editor', invitedBy: 'u1', status: 'pending' };
  await assertSucceeds(setDoc(doc(db('owner'), 'invites/h1_new@x.com'), inv));
  await assertFails(setDoc(doc(db('editor'), 'invites/h1_new2@x.com'), { ...inv, email: 'new2@x.com' }));
  await assertSucceeds(getDoc(doc(db('ahmad'), 'invites/h1_ahmad@gmail.com')));
  await assertFails(getDoc(doc(db('stranger'), 'invites/h1_ahmad@gmail.com')));
  await assertSucceeds(getDocs(query(collection(db('ahmad'), 'invites'),
    where('email', '==', 'ahmad@gmail.com'))));
});
test('invitee_can_decline_but_not_change_role', async () => {
  await assertFails(updateDoc(doc(db('ahmad'), 'invites/h1_ahmad@gmail.com'), { role: 'editor' }));
  await assertSucceeds(updateDoc(doc(db('ahmad'), 'invites/h1_ahmad@gmail.com'), { status: 'declined' }));
});
test('owner_remove_must_sync_memberUids', async () => {
  await assertFails(updateDoc(doc(db('owner'), H), { 'members.u2': deleteField(), 'memberEmails.u2': deleteField() }));
});
test('removed_member_cannot_read', async () => {
  await updateDoc(doc(db('owner'), H), {
    'members.u2': deleteField(), 'memberEmails.u2': deleteField(), memberUids: arrayRemove('u2'),
  });
  await assertFails(getDoc(doc(db('editor'), H)));
  await assertFails(getDoc(doc(db('editor'), `${H}/txns/t1`)));
});
test('owner_can_list_house_invites', async () => {
  await assertSucceeds(getDocs(query(collection(db('owner'), 'invites'), where('houseId', '==', 'h1'))));
  await assertFails(getDocs(query(collection(db('editor'), 'invites'), where('houseId', '==', 'h1'))));
});

test('unverified_email_cannot_see_or_take_invite', async () => {
  await assertFails(getDoc(doc(db('ahmad', false), 'invites/h1_ahmad@gmail.com')));
  await assertFails(join(db('ahmad', false), 'viewer'));
  await assertFails(updateDoc(doc(db('ahmad', false), 'invites/h1_ahmad@gmail.com'), { status: 'declined' }));
});
test('txn_stamps_must_be_the_writer', async () => {
  await assertFails(setDoc(doc(db('editor'), `${H}/txns/t3`), { ...txn, updatedBy: 'u1' }));
  await assertFails(setDoc(doc(db('editor'), `${H}/txns/t4`), { ...txn, createdBy: 'u1' }));
  await assertSucceeds(setDoc(doc(db('owner'), `${H}/txns/t5`), { ...txn, createdBy: 'u1', updatedBy: 'u1' }));
  // editing someone else's txn keeps their createdBy, stamps yourself as editor
  await assertSucceeds(setDoc(doc(db('editor'), `${H}/txns/t5`), { ...txn, createdBy: 'u1', updatedBy: 'u2' }));
  await assertFails(setDoc(doc(db('editor'), `${H}/txns/t5`), { ...txn, createdBy: 'u2', updatedBy: 'u2' }));
});
test('invite_email_must_be_lowercase', async () => {
  const inv = { houseId: 'h1', houseName: 'x', email: 'Mixed@X.com', role: 'editor', invitedBy: 'u1', status: 'pending' };
  await assertFails(setDoc(doc(db('owner'), 'invites/h1_Mixed@X.com'), inv));
});
