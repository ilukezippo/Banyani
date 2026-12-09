import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';

const _eq = DeepCollectionEquality();

String normEmail(String e) => e.trim().toLowerCase();

DateTime? _date(Object? v) => v == null
    ? null
    : v is Timestamp
        ? v.toDate()
        : v is DateTime
            ? v
            : DateTime.parse(v as String);
Timestamp? _ts(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

/// Value equality based on the Firestore map + id.
abstract class Entity {
  const Entity();
  String get id;
  Map<String, dynamic> toMap();

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is Entity &&
      other.id == id &&
      _eq.equals(other.toMap(), toMap());

  @override
  int get hashCode => Object.hash(runtimeType, id, _eq.hash(toMap()));
}

enum Role { owner, editor, viewer }

extension RoleX on Role {
  bool get canWrite => this != Role.viewer;
}

class House extends Entity {
  @override
  final String id;
  final String name;
  final String ownerUid;
  final Map<String, Role> members;
  final Map<String, String> memberEmails;
  const House(
      {required this.id,
      required this.name,
      required this.ownerUid,
      required this.members,
      required this.memberEmails});

  Role? roleOf(String uid) => members[uid];

  @override
  Map<String, dynamic> toMap() => {
        'name': name,
        'ownerUid': ownerUid,
        'members': members.map((k, v) => MapEntry(k, v.name)),
        'memberEmails': memberEmails,
      };
  factory House.fromMap(String id, Map<String, dynamic> m) => House(
        id: id,
        name: m['name'] as String,
        ownerUid: m['ownerUid'] as String,
        members: (m['members'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, Role.values.byName(v as String))),
        memberEmails: (m['memberEmails'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, v as String)),
      );
  House copyWith({String? name, Map<String, Role>? members, Map<String, String>? memberEmails}) =>
      House(
          id: id,
          name: name ?? this.name,
          ownerUid: ownerUid,
          members: members ?? this.members,
          memberEmails: memberEmails ?? this.memberEmails);
}

class BankAccount extends Entity {
  @override
  final String id;
  final String name;
  final String? bank;
  final int openingFils;
  final String? notes;
  final bool archived;
  const BankAccount(
      {required this.id,
      required this.name,
      this.bank,
      required this.openingFils,
      this.notes,
      this.archived = false});
  @override
  Map<String, dynamic> toMap() => {
        'name': name,
        'bank': bank,
        'openingFils': openingFils,
        'notes': notes,
        'archived': archived,
      };
  factory BankAccount.fromMap(String id, Map<String, dynamic> m) => BankAccount(
      id: id,
      name: m['name'] as String,
      bank: m['bank'] as String?,
      openingFils: (m['openingFils'] as num).toInt(),
      notes: m['notes'] as String?,
      archived: m['archived'] as bool? ?? false);
  BankAccount copyWith(
          {String? name, String? bank, int? openingFils, String? notes, bool? archived}) =>
      BankAccount(
          id: id,
          name: name ?? this.name,
          bank: bank ?? this.bank,
          openingFils: openingFils ?? this.openingFils,
          notes: notes ?? this.notes,
          archived: archived ?? this.archived);
}

enum TxnType { payment, deposit, transfer, adjustment }

class Txn extends Entity {
  @override
  final String id;
  final TxnType type;
  final int amountFils;
  final DateTime date;
  final String accountId;
  final String? toAccountId;
  final String? contractId;
  final String? installmentId;
  final String? categoryId;
  final String? note;
  final String? createdBy;
  final DateTime? createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  Txn(
      {required this.id,
      required this.type,
      required this.amountFils,
      required this.date,
      required this.accountId,
      this.toAccountId,
      this.contractId,
      this.installmentId,
      this.categoryId,
      this.note,
      this.createdBy,
      this.createdAt,
      this.updatedBy,
      this.updatedAt}) {
    if (type == TxnType.adjustment) {
      if (amountFils == 0) throw ArgumentError('adjustment cannot be zero');
    } else if (amountFils <= 0) {
      throw ArgumentError('amount must be positive');
    }
    if (type == TxnType.transfer &&
        (toAccountId == null || toAccountId == accountId)) {
      throw ArgumentError('transfer needs a different target account');
    }
    if (installmentId != null && contractId == null) {
      throw ArgumentError('installment requires contract');
    }
  }

  @override
  Map<String, dynamic> toMap() => {
        'type': type.name,
        'amountFils': amountFils,
        'date': _ts(date),
        'accountId': accountId,
        'toAccountId': toAccountId,
        'contractId': contractId,
        'installmentId': installmentId,
        'categoryId': categoryId,
        'note': note,
        'createdBy': createdBy,
        'createdAt': _ts(createdAt),
        'updatedBy': updatedBy,
        'updatedAt': _ts(updatedAt),
      };
  factory Txn.fromMap(String id, Map<String, dynamic> m) => Txn(
        id: id,
        type: TxnType.values.byName(m['type'] as String),
        amountFils: (m['amountFils'] as num).toInt(),
        date: _date(m['date'])!,
        accountId: m['accountId'] as String,
        toAccountId: m['toAccountId'] as String?,
        contractId: m['contractId'] as String?,
        installmentId: m['installmentId'] as String?,
        categoryId: m['categoryId'] as String?,
        note: m['note'] as String?,
        createdBy: m['createdBy'] as String?,
        createdAt: _date(m['createdAt']),
        updatedBy: m['updatedBy'] as String?,
        updatedAt: _date(m['updatedAt']),
      );

  /// Copy with explicit nullable overrides (use [clear*] flags to null out).
  Txn copyWith({
    TxnType? type,
    int? amountFils,
    DateTime? date,
    String? accountId,
    String? toAccountId,
    String? contractId,
    String? installmentId,
    String? categoryId,
    String? note,
    String? createdBy,
    DateTime? createdAt,
    String? updatedBy,
    DateTime? updatedAt,
    bool clearInstallment = false,
  }) =>
      Txn(
        id: id,
        type: type ?? this.type,
        amountFils: amountFils ?? this.amountFils,
        date: date ?? this.date,
        accountId: accountId ?? this.accountId,
        toAccountId: toAccountId ?? this.toAccountId,
        contractId: contractId ?? this.contractId,
        installmentId:
            clearInstallment ? null : installmentId ?? this.installmentId,
        categoryId: categoryId ?? this.categoryId,
        note: note ?? this.note,
        createdBy: createdBy ?? this.createdBy,
        createdAt: createdAt ?? this.createdAt,
        updatedBy: updatedBy ?? this.updatedBy,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class Company extends Entity {
  @override
  final String id;
  final String name;
  final String? kind;
  final String? phone;
  final String? notes;
  const Company(
      {required this.id, required this.name, this.kind, this.phone, this.notes});
  @override
  Map<String, dynamic> toMap() =>
      {'name': name, 'kind': kind, 'phone': phone, 'notes': notes};
  factory Company.fromMap(String id, Map<String, dynamic> m) => Company(
      id: id,
      name: m['name'] as String,
      kind: m['kind'] as String?,
      phone: m['phone'] as String?,
      notes: m['notes'] as String?);
}

enum ContractStatus { active, completed, cancelled }

class Installment extends Entity {
  @override
  final String id;
  final String label;
  final int amountFils;
  final DateTime? dueDate;
  final String? stage;
  const Installment(
      {required this.id,
      required this.label,
      required this.amountFils,
      this.dueDate,
      this.stage});
  @override
  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'amountFils': amountFils,
        'dueDate': _ts(dueDate),
        'stage': stage,
      };
  factory Installment.fromMap(Map<String, dynamic> m) => Installment(
      id: m['id'] as String,
      label: m['label'] as String,
      amountFils: (m['amountFils'] as num).toInt(),
      dueDate: _date(m['dueDate']),
      stage: m['stage'] as String?);
}

class Contract extends Entity {
  @override
  final String id;
  final String companyId;
  final String title;
  final int valueFils;
  final ContractStatus status;
  final List<Installment> installments;
  final String? notes;
  const Contract(
      {required this.id,
      required this.companyId,
      required this.title,
      required this.valueFils,
      this.status = ContractStatus.active,
      this.installments = const [],
      this.notes});
  @override
  Map<String, dynamic> toMap() => {
        'companyId': companyId,
        'title': title,
        'valueFils': valueFils,
        'status': status.name,
        'installments': installments.map((i) => i.toMap()).toList(),
        'notes': notes,
      };
  factory Contract.fromMap(String id, Map<String, dynamic> m) => Contract(
      id: id,
      companyId: m['companyId'] as String,
      title: m['title'] as String,
      valueFils: (m['valueFils'] as num).toInt(),
      status: ContractStatus.values.byName(m['status'] as String? ?? 'active'),
      installments: ((m['installments'] as List?) ?? [])
          .map((e) => Installment.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: m['notes'] as String?);
  Contract copyWith(
          {String? companyId,
          String? title,
          int? valueFils,
          ContractStatus? status,
          List<Installment>? installments,
          String? notes}) =>
      Contract(
          id: id,
          companyId: companyId ?? this.companyId,
          title: title ?? this.title,
          valueFils: valueFils ?? this.valueFils,
          status: status ?? this.status,
          installments: installments ?? this.installments,
          notes: notes ?? this.notes);
}

class Category extends Entity {
  @override
  final String id;
  final String name;
  const Category({required this.id, required this.name});
  @override
  Map<String, dynamic> toMap() => {'name': name};
  factory Category.fromMap(String id, Map<String, dynamic> m) =>
      Category(id: id, name: m['name'] as String);
}

class AuditEntry extends Entity {
  @override
  final String id;
  final String uid;
  final String userEmail;
  final String action; // create | update | delete
  final String entity;
  final String entityId;
  final String summary;
  final DateTime at;
  const AuditEntry(
      {required this.id,
      required this.uid,
      required this.userEmail,
      required this.action,
      required this.entity,
      required this.entityId,
      required this.summary,
      required this.at});
  @override
  Map<String, dynamic> toMap() => {
        'uid': uid,
        'userEmail': userEmail,
        'action': action,
        'entity': entity,
        'entityId': entityId,
        'summary': summary,
        'at': _ts(at),
      };
  factory AuditEntry.fromMap(String id, Map<String, dynamic> m) => AuditEntry(
      id: id,
      uid: m['uid'] as String,
      userEmail: m['userEmail'] as String? ?? '',
      action: m['action'] as String,
      entity: m['entity'] as String,
      entityId: m['entityId'] as String,
      summary: m['summary'] as String,
      at: _date(m['at']) ?? DateTime.fromMillisecondsSinceEpoch(0));
}

enum InviteStatus { pending, accepted, declined }

class Invite extends Entity {
  @override
  final String id;
  final String houseId;
  final String houseName;
  final String email;
  final Role role;
  final String invitedBy;
  final InviteStatus status;
  const Invite(
      {required this.id,
      required this.houseId,
      required this.houseName,
      required this.email,
      required this.role,
      required this.invitedBy,
      required this.status});
  @override
  Map<String, dynamic> toMap() => {
        'houseId': houseId,
        'houseName': houseName,
        'email': normEmail(email),
        'role': role.name,
        'invitedBy': invitedBy,
        'status': status.name,
      };
  factory Invite.fromMap(String id, Map<String, dynamic> m) => Invite(
      id: id,
      houseId: m['houseId'] as String,
      houseName: m['houseName'] as String? ?? '',
      email: m['email'] as String,
      role: Role.values.byName(m['role'] as String),
      invitedBy: m['invitedBy'] as String,
      status: InviteStatus.values.byName(m['status'] as String));
}
