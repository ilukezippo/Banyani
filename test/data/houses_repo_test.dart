import 'package:banyani/data/house_repo.dart';
import 'package:banyani/data/houses_repo.dart';
import 'package:banyani/domain/models.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  const owner = Actor('u1', 'owner@x.com');
  const ahmad = Actor('u2', 'ahmad@gmail.com');

  setUp(() => db = FakeFirebaseFirestore());

  test('create_house_seeds_categories_and_lists_it', () async {
    final repo = HousesRepo(db, owner);
    final id = await repo.createHouse('بيتي');
    final houses = await repo.watchMyHouses().first;
    expect(houses.single.id, id);
    expect(houses.single.members['u1'], Role.owner);
    final cats = await db.collection('houses/$id/categories').get();
    expect(cats.docs.map((d) => d.data()['name']),
        containsAll(['كهرباء', 'صحي', 'تشطيب', 'أخرى']));
  });

  test('invite_email_case_insensitive', () async {
    final id = await HousesRepo(db, owner).createHouse('بيتي');
    final house = (await HousesRepo(db, owner).watchMyHouses().first).single;
    await InviteRepo(db, owner).send(house, ' Ahmad@Gmail.com ', Role.editor);
    final mine = await InviteRepo(db, ahmad).mine().first;
    expect(mine.single.houseId, id);
    expect(mine.single.role, Role.editor);
  });

  test('accept_adds_member_with_role', () async {
    await HousesRepo(db, owner).createHouse('بيتي');
    final house = (await HousesRepo(db, owner).watchMyHouses().first).single;
    await InviteRepo(db, owner).send(house, 'ahmad@gmail.com', Role.viewer);
    final inv = (await InviteRepo(db, ahmad).mine().first).single;
    await InviteRepo(db, ahmad).accept(inv);
    final h = (await HousesRepo(db, ahmad).watchMyHouses().first).single;
    expect(h.members['u2'], Role.viewer);
    expect(h.memberEmails['u2'], 'ahmad@gmail.com');
    expect(await InviteRepo(db, ahmad).mine().first, isEmpty);
  });

  test('decline_hides_invite', () async {
    await HousesRepo(db, owner).createHouse('بيتي');
    final house = (await HousesRepo(db, owner).watchMyHouses().first).single;
    await InviteRepo(db, owner).send(house, 'ahmad@gmail.com', Role.viewer);
    final inv = (await InviteRepo(db, ahmad).mine().first).single;
    await InviteRepo(db, ahmad).decline(inv);
    expect(await InviteRepo(db, ahmad).mine().first, isEmpty);
    expect(await HousesRepo(db, ahmad).watchMyHouses().first, isEmpty);
  });

  test('owner_can_remove_member_and_change_role', () async {
    await HousesRepo(db, owner).createHouse('بيتي');
    var house = (await HousesRepo(db, owner).watchMyHouses().first).single;
    await InviteRepo(db, owner).send(house, 'ahmad@gmail.com', Role.viewer);
    await InviteRepo(db, ahmad).accept((await InviteRepo(db, ahmad).mine().first).single);
    final repo = HousesRepo(db, owner);
    await repo.setRole(house.id, 'u2', Role.editor);
    house = (await repo.watchMyHouses().first).single;
    expect(house.members['u2'], Role.editor);
    await repo.removeMember(house.id, 'u2');
    expect(await HousesRepo(db, ahmad).watchMyHouses().first, isEmpty);
  });

  test('cannot_remove_owner', () async {
    final id = await HousesRepo(db, owner).createHouse('بيتي');
    expect(() => HousesRepo(db, owner).removeMember(id, 'u1'), throwsStateError);
  });

  test('delete_house_removes_everything', () async {
    final repo = HousesRepo(db, owner);
    final id = await repo.createHouse('بيتي');
    await HouseRepo(db, id, owner)
        .saveCompany(const Company(id: 'co', name: 'x'));
    await repo.deleteHouse(id);
    expect((await db.doc('houses/$id').get()).exists, isFalse);
    expect((await db.collection('houses/$id/companies').get()).docs, isEmpty);
    expect((await db.collection('houses/$id/categories').get()).docs, isEmpty);
  });
}
