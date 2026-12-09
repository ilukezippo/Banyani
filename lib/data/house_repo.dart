import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../core/money.dart';
import '../domain/models.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Who is acting; used for createdBy/updatedBy and the audit log.
class Actor {
  final String uid;
  final String email;
  const Actor(this.uid, this.email);
}

/// Reads and writes one house. Every write goes through a batch that also
/// appends an [AuditEntry].
class HouseRepo {
  final FirebaseFirestore db;
  final String houseId;
  final Actor actor;
  final DateTime Function() clock;
  HouseRepo(this.db, this.houseId, this.actor, {DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  DocumentReference<Map<String, dynamic>> get houseRef =>
      db.collection('houses').doc(houseId);
  CollectionReference<Map<String, dynamic>> col(String name) =>
      houseRef.collection(name);

  // ---- streams ----
  Stream<House?> watchHouse() => houseRef
      .snapshots()
      .map((s) => s.exists ? House.fromMap(s.id, s.data()!) : null);

  Stream<List<T>> _watch<T>(String name,
          T Function(String, Map<String, dynamic>) f) =>
      col(name).snapshots().map((q) => [
            // One malformed document must not take the whole house down.
            for (final d in q.docs)
              if (_tryParse(() => f(d.id, d.data())) case final T v) v,
          ]);

  static T? _tryParse<T>(T Function() f) {
    try {
      return f();
    } catch (_) {
      return null;
    }
  }

  Stream<List<BankAccount>> watchAccounts() =>
      _watch('accounts', BankAccount.fromMap);
  Stream<List<Txn>> watchTxns() => _watch('txns', Txn.fromMap)
      .map((l) => l..sort((a, b) => b.date.compareTo(a.date)));
  Stream<List<Company>> watchCompanies() =>
      _watch('companies', Company.fromMap);
  Stream<List<Contract>> watchContracts() =>
      _watch('contracts', Contract.fromMap);
  Stream<List<Category>> watchCategories() =>
      _watch('categories', Category.fromMap);
  Stream<List<AuditEntry>> watchAudit() => col('audit')
      .orderBy('at', descending: true)
      .limit(300)
      .snapshots()
      .map((q) => q.docs.map((d) => AuditEntry.fromMap(d.id, d.data())).toList());

  // ---- audit ----
  void _audit(WriteBatch b, String action, String entity, String entityId,
      String summary) {
    final id = newId();
    b.set(
        col('audit').doc(id),
        AuditEntry(
                id: id,
                uid: actor.uid,
                userEmail: actor.email,
                action: action,
                entity: entity,
                entityId: entityId,
                summary: summary,
                at: clock())
            .toMap());
  }

  /// Previous version of a doc, for audit summaries. Offline, falls back to
  /// the local cache; a doc that is in neither is treated as new.
  Future<Map<String, dynamic>?> _get(String name, String id) async {
    final ref = col(name).doc(id);
    try {
      return (await ref.get()).data();
    } catch (_) {
      try {
        return (await ref.get(const GetOptions(source: Source.cache))).data();
      } catch (_) {
        return null;
      }
    }
  }

  // ---- accounts ----
  Future<void> saveAccount(BankAccount a) async {
    final old = await _get('accounts', a.id);
    final b = db.batch()..set(col('accounts').doc(a.id), a.toMap());
    _audit(
        b,
        old == null ? 'create' : 'update',
        'account',
        a.id,
        old == null
            ? 'حساب جديد "${a.name}" برصيد ${formatFilsPlain(a.openingFils)}'
            : _diff('حساب "${a.name}"', old['openingFils'], a.openingFils,
                'الرصيد الافتتاحي'));
    await b.commit();
  }

  Future<void> deleteAccount(String id) async {
    final used = await col('txns').where('accountId', isEqualTo: id).limit(1).get();
    final usedTo =
        await col('txns').where('toAccountId', isEqualTo: id).limit(1).get();
    if (used.docs.isNotEmpty || usedTo.docs.isNotEmpty) {
      throw StateError('account-has-transactions');
    }
    final old = await _get('accounts', id);
    final b = db.batch()..delete(col('accounts').doc(id));
    _audit(b, 'delete', 'account', id, 'حذف حساب "${old?['name'] ?? ''}"');
    await b.commit();
  }

  // ---- transactions ----
  Future<void> saveTxn(Txn t) async {
    final old = await _get('txns', t.id);
    final now = clock();
    final stamped = t.copyWith(
      createdBy: old?['createdBy'] as String? ?? actor.uid,
      createdAt: old == null
          ? now
          : (old['createdAt'] as Timestamp?)?.toDate() ?? now,
      updatedBy: actor.uid,
      updatedAt: now,
    );
    final b = db.batch()..set(col('txns').doc(t.id), stamped.toMap());
    final label = _txnLabel(t.type);
    _audit(
        b,
        old == null ? 'create' : 'update',
        'txn',
        t.id,
        old == null
            ? '$label جديد ${formatFilsPlain(t.amountFils)}'
            : _diff(label, old['amountFils'], t.amountFils, 'المبلغ'));
    await b.commit();
  }

  Future<void> deleteTxn(String id) async {
    final old = await _get('txns', id);
    final b = db.batch()..delete(col('txns').doc(id));
    _audit(
        b,
        'delete',
        'txn',
        id,
        old == null
            ? 'حذف عملية'
            : 'حذف ${_txnLabel(TxnType.values.byName(old['type'] as String))} '
                '${formatFilsPlain((old['amountFils'] as num).toInt())}');
    await b.commit();
  }

  // ---- companies ----
  Future<void> saveCompany(Company c) async {
    final old = await _get('companies', c.id);
    final b = db.batch()..set(col('companies').doc(c.id), c.toMap());
    _audit(b, old == null ? 'create' : 'update', 'company', c.id,
        old == null ? 'شركة جديدة "${c.name}"' : 'تعديل شركة "${c.name}"');
    await b.commit();
  }

  Future<void> deleteCompany(String id) async {
    final used =
        await col('contracts').where('companyId', isEqualTo: id).limit(1).get();
    if (used.docs.isNotEmpty) throw StateError('company-has-contracts');
    final old = await _get('companies', id);
    final b = db.batch()..delete(col('companies').doc(id));
    _audit(b, 'delete', 'company', id, 'حذف شركة "${old?['name'] ?? ''}"');
    await b.commit();
  }

  // ---- contracts ----
  /// Saves a contract. Payments linked to installments that no longer exist
  /// keep their contract but lose the installment link (become extra payments).
  Future<void> saveContract(Contract c) async {
    final old = await _get('contracts', c.id);
    final b = db.batch()..set(col('contracts').doc(c.id), c.toMap());
    if (old != null) {
      final oldIds = ((old['installments'] as List?) ?? [])
          .map((e) => (e as Map)['id'] as String)
          .toSet();
      final removed = oldIds.difference(c.installments.map((i) => i.id).toSet());
      if (removed.isNotEmpty) {
        final linked =
            await col('txns').where('contractId', isEqualTo: c.id).get();
        for (final d in linked.docs) {
          if (removed.contains(d.data()['installmentId'])) {
            b.update(d.reference, {
              'installmentId': null,
              'updatedBy': actor.uid,
              'updatedAt': Timestamp.fromDate(clock()),
            });
          }
        }
      }
    }
    String summary;
    if (old == null) {
      summary = 'عقد جديد "${c.title}" بقيمة ${formatFilsPlain(c.valueFils)}';
    } else if (old['status'] != c.status.name) {
      summary = 'عقد "${c.title}": ${_status(old['status'] as String)} ← ${_status(c.status.name)}';
    } else {
      summary = _diff('عقد "${c.title}"', old['valueFils'], c.valueFils, 'القيمة');
    }
    _audit(b, old == null ? 'create' : 'update', 'contract', c.id, summary);
    await b.commit();
  }

  Future<void> deleteContract(String id) async {
    final used =
        await col('txns').where('contractId', isEqualTo: id).limit(1).get();
    if (used.docs.isNotEmpty) throw StateError('contract-has-payments');
    final old = await _get('contracts', id);
    final b = db.batch()..delete(col('contracts').doc(id));
    _audit(b, 'delete', 'contract', id, 'حذف عقد "${old?['title'] ?? ''}"');
    await b.commit();
  }

  // ---- categories ----
  Future<void> saveCategory(Category c) async {
    final old = await _get('categories', c.id);
    final b = db.batch()..set(col('categories').doc(c.id), c.toMap());
    _audit(b, old == null ? 'create' : 'update', 'category', c.id,
        old == null ? 'تصنيف جديد "${c.name}"' : 'تعديل تصنيف "${c.name}"');
    await b.commit();
  }

  Future<void> deleteCategory(String id) async {
    final used =
        await col('txns').where('categoryId', isEqualTo: id).limit(1).get();
    if (used.docs.isNotEmpty) throw StateError('category-in-use');
    final old = await _get('categories', id);
    final b = db.batch()..delete(col('categories').doc(id));
    _audit(b, 'delete', 'category', id, 'حذف تصنيف "${old?['name'] ?? ''}"');
    await b.commit();
  }

  // ---- helpers ----
  static String _txnLabel(TxnType t) => switch (t) {
        TxnType.payment => 'دفعة',
        TxnType.deposit => 'إيداع',
        TxnType.transfer => 'تحويل',
        TxnType.adjustment => 'تسوية',
      };
  static String _status(String s) => switch (s) {
        'active' => 'ساري',
        'completed' => 'مكتمل',
        'cancelled' => 'ملغى',
        _ => s,
      };
  static String _diff(String what, Object? oldFils, int newFils, String field) {
    final o = (oldFils as num?)?.toInt();
    if (o == null || o == newFils) return 'تعديل $what';
    return 'تعديل $what: $field ${formatFilsPlain(o)} ← ${formatFilsPlain(newFils)}';
  }
}
