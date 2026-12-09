import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/models.dart';
import 'house_repo.dart';

const defaultCategories = ['كهرباء', 'صحي', 'تشطيب', 'أخرى'];
const houseSubcollections = [
  'accounts',
  'txns',
  'companies',
  'contracts',
  'categories',
  'audit'
];

String inviteId(String houseId, String email) => '${houseId}_${normEmail(email)}';

class HousesRepo {
  final FirebaseFirestore db;
  final Actor actor;
  HousesRepo(this.db, this.actor);

  CollectionReference<Map<String, dynamic>> get _houses =>
      db.collection('houses');

  Map<String, dynamic> _houseMap(House h) =>
      {...h.toMap(), 'memberUids': h.members.keys.toList()};

  Stream<List<House>> watchMyHouses() => _houses
      .where('memberUids', arrayContains: actor.uid)
      .snapshots()
      .map((q) => q.docs.map((d) => House.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => a.name.compareTo(b.name)));

  Future<String> createHouse(String name) async {
    final id = newId();
    final h = House(
        id: id,
        name: name.trim(),
        ownerUid: actor.uid,
        members: {actor.uid: Role.owner},
        memberEmails: {actor.uid: normEmail(actor.email)});
    // House doc first so rules see membership for the seeded children.
    await _houses.doc(id).set(_houseMap(h));
    final b = db.batch();
    for (final c in defaultCategories) {
      final cid = newId();
      b.set(_houses.doc(id).collection('categories').doc(cid),
          Category(id: cid, name: c).toMap());
    }
    await b.commit();
    return id;
  }

  Future<void> rename(String houseId, String name) =>
      _houses.doc(houseId).update({'name': name.trim()});

  Future<void> setRole(String houseId, String uid, Role role) async {
    if (role == Role.owner) throw StateError('single-owner');
    final h = await _get(houseId);
    if (uid == h.ownerUid) throw StateError('cannot-change-owner');
    await _houses.doc(houseId).update({'members.$uid': role.name});
  }

  Future<void> removeMember(String houseId, String uid) async {
    final h = await _get(houseId);
    if (uid == h.ownerUid) throw StateError('cannot-remove-owner');
    await _houses.doc(houseId).update({
      'members.$uid': FieldValue.delete(),
      'memberEmails.$uid': FieldValue.delete(),
      'memberUids': FieldValue.arrayRemove([uid]),
    });
  }

  /// A non-owner member leaving the house.
  Future<void> leave(String houseId) => removeMember(houseId, actor.uid);

  /// Owner only. Deletes children in batches, then the house, then invites.
  Future<void> deleteHouse(String houseId) async {
    for (final sub in houseSubcollections) {
      while (true) {
        final q = await _houses.doc(houseId).collection(sub).limit(400).get();
        if (q.docs.isEmpty) break;
        final b = db.batch();
        for (final d in q.docs) {
          b.delete(d.reference);
        }
        await b.commit();
      }
    }
    final inv =
        await db.collection('invites').where('houseId', isEqualTo: houseId).get();
    final b = db.batch();
    for (final d in inv.docs) {
      b.delete(d.reference);
    }
    b.delete(_houses.doc(houseId));
    await b.commit();
  }

  Future<House> _get(String houseId) async {
    final s = await _houses.doc(houseId).get();
    return House.fromMap(s.id, s.data()!);
  }
}

class InviteRepo {
  final FirebaseFirestore db;
  final Actor actor;
  InviteRepo(this.db, this.actor);

  CollectionReference<Map<String, dynamic>> get _col => db.collection('invites');

  Future<void> send(House house, String email, Role role) async {
    if (role == Role.owner) throw StateError('single-owner');
    final e = normEmail(email);
    final id = inviteId(house.id, e);
    await _col.doc(id).set(Invite(
            id: id,
            houseId: house.id,
            houseName: house.name,
            email: e,
            role: role,
            invitedBy: actor.uid,
            status: InviteStatus.pending)
        .toMap());
  }

  // Single-field queries (status filtered on the client) so no composite
  // index has to be deployed.
  List<Invite> _pending(QuerySnapshot<Map<String, dynamic>> q) => q.docs
      .map((d) => Invite.fromMap(d.id, d.data()))
      .where((i) => i.status == InviteStatus.pending)
      .toList();

  Stream<List<Invite>> mine() => _col
      .where('email', isEqualTo: normEmail(actor.email))
      .snapshots()
      .map(_pending);

  Stream<List<Invite>> forHouse(String houseId) =>
      _col.where('houseId', isEqualTo: houseId).snapshots().map(_pending);

  Future<void> cancel(Invite i) => _col.doc(i.id).delete();

  Future<void> accept(Invite i) async {
    final b = db.batch()
      ..update(db.collection('houses').doc(i.houseId), {
        'members.${actor.uid}': i.role.name,
        'memberEmails.${actor.uid}': normEmail(actor.email),
        'memberUids': FieldValue.arrayUnion([actor.uid]),
      })
      ..update(_col.doc(i.id), {'status': InviteStatus.accepted.name});
    await b.commit();
  }

  Future<void> decline(Invite i) =>
      _col.doc(i.id).update({'status': InviteStatus.declined.name});
}
