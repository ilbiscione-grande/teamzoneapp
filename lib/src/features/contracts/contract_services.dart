/// Kontrakt (product owner, 2026-11-30), part of the package Styrelse &
/// ekonomi: the club's contracts with players and leaders, made from the
/// club's templates, with the signed document uploaded. Club administrators
/// and the board see them; the person sees their own signed ones.
/// Plan: docs/implementation/contracts.md.
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/contracts/contract_commitments.dart';
import 'package:teamzone_app/src/features/contracts/contract_version.dart';

export 'package:teamzone_app/src/features/contracts/contract_commitments.dart';
export 'package:teamzone_app/src/features/contracts/contract_version.dart';

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

String contractDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// A new contract's, template's or file's id.
String newContractId() {
  final random = Random.secure();
  final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [
    for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class ContractTemplate {
  const ContractTemplate({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.revision,
    this.archived = false,
  });
  factory ContractTemplate.fromJson(Map<String, dynamic> json) =>
      ContractTemplate(
        id: json['id'] as String,
        kind: json['kind'] as String,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        revision: (json['revision'] as num).toInt(),
        archived: json['archived'] == true,
      );

  /// player, leader or other.
  final String id, kind, title, body;
  final int revision;
  final bool archived;
}

class ContractPerson {
  const ContractPerson({
    required this.personId,
    required this.name,
    this.roles = const [],
  });
  factory ContractPerson.fromJson(Map<String, dynamic> json) => ContractPerson(
    personId: json['person_id'] as String,
    name: json['name'] as String? ?? '',
    roles: [
      for (final item in json['roles'] as List? ?? const [])
        (
          role: (item as Map<String, dynamic>)['role'] as String,
          teamId: item['team_id'] as String?,
        ),
    ],
  );
  final String personId, name;
  final List<({String role, String? teamId})> roles;

  bool get isLeader => roles.any((r) => r.role == 'leader');
}

class ContractFile {
  const ContractFile({
    required this.id,
    required this.kind,
    required this.name,
    required this.mimeType,
    required this.objectKey,
    this.sizeBytes = 0,
  });
  factory ContractFile.fromJson(Map<String, dynamic> json) => ContractFile(
    id: json['id'] as String,
    kind: json['kind'] as String,
    name: json['name'] as String? ?? '',
    mimeType: json['mime_type'] as String? ?? '',
    objectKey: json['object_key'] as String,
    sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
  );

  /// generated, signed or attachment.
  final String id, kind, name, mimeType, objectKey;
  final int sizeBytes;
}

class Contract {
  const Contract({
    required this.id,
    required this.personId,
    required this.name,
    required this.kind,
    required this.title,
    required this.startsOn,
    required this.state,
    required this.status,
    required this.revision,
    this.teamId,
    this.teamName,
    this.roleTitle = '',
    this.endsOn,
    this.compensationKr,
    this.compensationPeriod,
    this.signedOn,
    this.terminatedOn,
    this.templateId,
    this.hasSignedFile = false,
    this.terms = '',
    this.body = '',
    this.notes,
    this.files = const [],
    this.benefits = const [],
    this.extendedFrom,
    this.extensions = const [],
    this.versions = const [],
    this.minor,
    this.guardianSigned = false,
    this.guardians = const [],
    this.forChild = false,
  });
  factory Contract.fromJson(Map<String, dynamic> json) => Contract(
    id: json['id'] as String,
    personId: json['person_id'] as String,
    name: json['name'] as String? ?? '',
    kind: json['kind'] as String,
    title: json['title'] as String? ?? '',
    teamId: json['team_id'] as String?,
    teamName: json['team_name'] as String?,
    roleTitle: json['role_title'] as String? ?? '',
    startsOn: _date(json['starts_on'])!,
    endsOn: _date(json['ends_on']),
    compensationKr: (json['compensation_kr'] as num?)?.toInt(),
    compensationPeriod: json['compensation_period'] as String?,
    state: json['state'] as String,
    status: json['status'] as String,
    signedOn: _date(json['signed_on']),
    terminatedOn: _date(json['terminated_on']),
    templateId: json['template_id'] as String?,
    revision: (json['revision'] as num).toInt(),
    hasSignedFile: json['has_signed_file'] == true,
    terms: json['terms'] as String? ?? '',
    body: json['body'] as String? ?? '',
    notes: json['notes'] as String?,
    files: [
      for (final item in json['files'] as List? ?? const [])
        ContractFile.fromJson(item as Map<String, dynamic>),
    ],
    benefits: [
      for (final item in json['benefits'] as List? ?? const []) item as String,
    ],
    extendedFrom: json['extended_from'] as String?,
    extensions: [
      for (final item in json['extensions'] as List? ?? const [])
        ContractExtension.fromJson(item as Map<String, dynamic>),
    ],
    versions: [
      for (final item in json['versions'] as List? ?? const [])
        ContractVersion.fromJson(item as Map<String, dynamic>),
    ],
    minor: json['minor'] as bool?,
    guardianSigned: json['guardian_signed'] == true,
    guardians: [
      for (final item in json['guardians'] as List? ?? const []) item as String,
    ],
    forChild: json['for_child'] == true,
  );
  final String id, personId, name, kind, title, roleTitle, state;

  /// draft, upcoming, active, expiring, ended or terminated.
  final String status;
  final String? teamId, teamName, compensationPeriod, templateId;
  final DateTime startsOn;
  final DateTime? endsOn, signedOn, terminatedOn;
  final int? compensationKr;
  final int revision;
  final bool hasSignedFile;

  /// Only in a contract read on its own.
  final String terms, body;

  /// The club's internal notes; never for the person.
  final String? notes;
  final List<ContractFile> files;

  /// What the contract includes, as a list ("Fri utrustning").
  final List<String> benefits;

  /// The contract this one extends (Förläng), and the ones extending it.
  final String? extendedFrom;
  final List<ContractExtension> extensions;

  /// Newest first; only for the board, in a contract read on its own.
  final List<ContractVersion> versions;

  /// Under 18 the day it starts; null when the birth date is unknown.
  final bool? minor;

  /// For a minor: the board has said a guardian signed it too.
  final bool guardianSigned;

  /// The person's guardians in the club; only for the board.
  final List<String> guardians;

  /// In Mina kontrakt: a child's contract, read as their guardian.
  final bool forChild;

  /// Signing needs a guardian's signature first.
  bool get needsGuardian => minor == true && !guardianSigned;

  /// Förläng: a signed contract with an end date.
  bool get canExtend => state == 'signed' && endsOn != null;
}

class ClubContracts {
  const ClubContracts({
    this.canEdit = false,
    this.clubName = '',
    this.contracts = const [],
    this.templates = const [],
    this.people = const [],
    this.teams = const {},
  });
  factory ClubContracts.fromJson(Map<String, dynamic> json) => ClubContracts(
    canEdit: json['can_edit'] == true,
    clubName: json['club_name'] as String? ?? '',
    contracts: [
      for (final item in json['contracts'] as List? ?? const [])
        Contract.fromJson(item as Map<String, dynamic>),
    ],
    templates: [
      for (final item in json['templates'] as List? ?? const [])
        ContractTemplate.fromJson(item as Map<String, dynamic>),
    ],
    people: [
      for (final item in json['people'] as List? ?? const [])
        ContractPerson.fromJson(item as Map<String, dynamic>),
    ],
    teams: {
      for (final item in json['teams'] as List? ?? const [])
        (item as Map<String, dynamic>)['id'] as String: item['name'] as String,
    },
  );
  final bool canEdit;
  final String clubName;
  final List<Contract> contracts;
  final List<ContractTemplate> templates;
  final List<ContractPerson> people;

  /// Team id to name.
  final Map<String, String> teams;
}

/// What is saved of a contract; the id is chosen here.
class ContractDraft {
  const ContractDraft({
    required this.id,
    required this.personId,
    required this.kind,
    required this.title,
    required this.startsOn,
    this.teamId,
    this.roleTitle = '',
    this.endsOn,
    this.compensationKr,
    this.compensationPeriod,
    this.terms = '',
    this.body = '',
    this.templateId,
    this.notes = '',
    this.benefits = const [],
  });
  final String id, personId, kind, title, roleTitle, terms, body, notes;
  final List<String> benefits;
  final String? teamId, compensationPeriod, templateId;
  final DateTime startsOn;
  final DateTime? endsOn;
  final int? compensationKr;
}

class ContractException implements Exception {
  const ContractException(this.code);
  final String code;

  static const conflict = 'stale_revision';
  static const codes = [
    conflict,
    'package_missing',
    'package_read_only',
    'invalid_dates',
    'invalid_compensation',
    'invalid_person',
    'invalid_team',
    'invalid_template',
    'invalid_state',
    'invalid_file',
    'contract_terminated',
    'person_locked',
    'not_draft',
    'not_extendable',
    'guardian_signature_missing',
    'invalid_benefits',
    'too_many_files',
    'upload_missing',
    'invalid_input',
    'not_found',
  ];

  String message(bool swedish) => switch (code) {
    conflict =>
      swedish
          ? 'Kontraktet har ändrats av någon annan. Ladda om och försök igen.'
          : 'Someone else changed the contract. Reload and try again.',
    'package_missing' =>
      swedish
          ? 'Kontrakt ingår i paketet Styrelse & ekonomi, som klubben inte har.'
          : 'Contracts are part of the Board & economy package, which the club does not have.',
    'package_read_only' =>
      swedish
          ? 'Paketet Styrelse & ekonomi har gått ut. Kontrakten kan läsas men inte ändras.'
          : 'The Board & economy package has ended. Contracts can be read, not changed.',
    'invalid_dates' =>
      swedish
          ? 'Slutdatum kan inte vara före startdatum.'
          : 'The end date cannot be before the start date.',
    'invalid_compensation' =>
      swedish
          ? 'Ange både belopp och period, eller ingetdera.'
          : 'Enter both amount and period, or neither.',
    'invalid_person' =>
      swedish ? 'Välj en person i klubben.' : 'Pick a person in the club.',
    'invalid_team' || 'invalid_template' =>
      swedish
          ? 'Laget eller mallen finns inte längre.'
          : 'The team or template no longer exists.',
    'invalid_state' =>
      swedish
          ? 'Kontraktet har redan den statusen.'
          : 'The contract already has that status.',
    'contract_terminated' =>
      swedish
          ? 'Ett avslutat kontrakt kan inte ändras. Återaktivera det först.'
          : 'A terminated contract cannot be changed. Reactivate it first.',
    'person_locked' =>
      swedish
          ? 'Personen på ett signerat kontrakt kan inte bytas.'
          : 'The person on a signed contract cannot change.',
    'not_draft' =>
      swedish
          ? 'Bara utkast kan tas bort. Avsluta kontraktet i stället.'
          : 'Only drafts can be deleted. Terminate the contract instead.',
    'guardian_signature_missing' =>
      swedish
          ? 'Personen är under 18 år. En vårdnadshavare måste skriva under avtalet först.'
          : 'The person is under 18. A guardian has to sign the contract first.',
    'not_extendable' =>
      swedish
          ? 'Bara ett signerat kontrakt med slutdatum kan förlängas.'
          : 'Only a signed contract with an end date can be extended.',
    'invalid_benefits' =>
      swedish
          ? 'Högst 40 förmåner, var och en högst 200 tecken.'
          : 'At most 40 benefits of at most 200 characters each.',
    'too_many_files' =>
      swedish
          ? 'Högst 20 filer per kontrakt.'
          : 'At most 20 files per contract.',
    'invalid_file' || 'upload_missing' =>
      swedish
          ? 'Filen kunde inte laddas upp. PDF eller bild, högst 20 MB.'
          : 'The file could not be uploaded. PDF or image, at most 20 MB.',
    'invalid_input' => swedish ? 'Kontrollera fälten.' : 'Check the fields.',
    _ =>
      swedish
          ? 'Kontrakt visas för klubbens administratörer och styrelse.'
          : 'Contracts show for the club\'s administrators and board.',
  };
}

abstract interface class ContractServices {
  Future<ClubContracts> list(String clubId);

  /// What the signed contracts commit the club to in [year].
  Future<ContractCommitments> commitments(String clubId, int year);
  Future<Contract> get(String contractId);

  /// [reason]: why a signed contract changes, kept in its history.
  Future<int> save(
    String clubId,
    ContractDraft draft,
    int? expectedRevision, {
    String? reason,
  });

  /// Förläng: a new draft [newId] from the signed contract; its id.
  Future<String> extend(String contractId, String newId);
  Future<int> setState(
    String contractId,
    int expectedRevision,
    String state,
    DateTime? onDate, {
    bool guardianSigned = false,
  });
  Future<void> delete(String contractId, int expectedRevision);
  Future<int> saveTemplate(
    String clubId, {
    required String id,
    required String kind,
    required String title,
    required String body,
    bool archived = false,
    int? expectedRevision,
  });
  Future<void> upload(
    String contractId, {
    required String fileId,
    required String kind,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  });
  Future<void> deleteFile(String fileId);

  /// A short-lived link to open the file.
  Future<String> fileLink(ContractFile file);
  Future<List<Contract>> mine(String clubId);
}

class UnconfiguredContractServices implements ContractServices {
  const UnconfiguredContractServices();
  Future<T> _error<T>() =>
      Future.error(StateError('Supabase is not configured.'));
  @override
  Future<ClubContracts> list(String clubId) => _error();
  @override
  Future<ContractCommitments> commitments(String c, int y) => _error();
  @override
  Future<Contract> get(String contractId) => _error();
  @override
  Future<int> save(String c, ContractDraft d, int? r, {String? reason}) =>
      _error();
  @override
  Future<String> extend(String c, String n) => _error();
  @override
  Future<int> setState(
    String c,
    int r,
    String s,
    DateTime? o, {
    bool guardianSigned = false,
  }) => _error();
  @override
  Future<void> delete(String c, int r) => _error();
  @override
  Future<int> saveTemplate(
    String clubId, {
    required String id,
    required String kind,
    required String title,
    required String body,
    bool archived = false,
    int? expectedRevision,
  }) => _error();
  @override
  Future<void> upload(
    String contractId, {
    required String fileId,
    required String kind,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) => _error();
  @override
  Future<void> deleteFile(String fileId) => _error();
  @override
  Future<String> fileLink(ContractFile file) => _error();
  @override
  Future<List<Contract>> mine(String clubId) => _error();
}

class SupabaseContractServices implements ContractServices {
  SupabaseContractServices(this._client);
  final SupabaseClient _client;
  static const _bucket = 'contract-files';

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client
          .schema('api')
          .rpc<Object?>(name, params: params)
          .timeout(const Duration(seconds: 15));
    } on PostgrestException catch (error) {
      final code = ContractException.codes
          .where(error.message.contains)
          .firstOrNull;
      if (code != null) throw ContractException(code);
      rethrow;
    }
  }

  Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid contract answer.');
    }
    return value;
  }

  int _revision(Object? value) => (_map(value)['revision'] as num).toInt();

  Future<void> _removeObjects(List<String> keys) async {
    if (keys.isEmpty) return;
    try {
      await _client.storage.from(_bucket).remove(keys);
    } catch (_) {
      // The row is gone; a left object is unreachable without it.
    }
  }

  @override
  Future<ClubContracts> list(String clubId) async => ClubContracts.fromJson(
    _map(await _rpc('list_contracts', {'target_club_id': clubId})),
  );

  @override
  Future<ContractCommitments> commitments(String clubId, int year) async =>
      ContractCommitments.fromJson(
        _map(
          await _rpc('contract_commitments', {
            'target_club_id': clubId,
            'target_year': year,
          }),
        ),
      );

  @override
  Future<Contract> get(String contractId) async => Contract.fromJson(
    _map(await _rpc('get_contract', {'target_contract_id': contractId})),
  );

  @override
  Future<int> save(
    String clubId,
    ContractDraft draft,
    int? expectedRevision, {
    String? reason,
  }) async => _revision(
    await _rpc('save_contract', {
      'target_club_id': clubId,
      'target_contract_id': draft.id,
      'expected_revision': expectedRevision,
      'new_person_id': draft.personId,
      'new_kind': draft.kind,
      'new_title': draft.title,
      'new_team_id': draft.teamId,
      'new_role_title': draft.roleTitle,
      'new_starts_on': contractDay(draft.startsOn),
      'new_ends_on': draft.endsOn == null ? null : contractDay(draft.endsOn!),
      'new_compensation_kr': draft.compensationKr,
      'new_compensation_period': draft.compensationPeriod,
      'new_terms': draft.terms,
      'new_body': draft.body,
      'new_template_id': draft.templateId,
      'new_notes': draft.notes,
      'new_benefits': draft.benefits,
      'change_reason': reason,
    }),
  );

  @override
  Future<String> extend(String contractId, String newId) async =>
      _map(
            await _rpc('extend_contract', {
              'target_contract_id': contractId,
              'new_contract_id': newId,
            }),
          )['id']
          as String;

  @override
  Future<int> setState(
    String contractId,
    int expectedRevision,
    String state,
    DateTime? onDate, {
    bool guardianSigned = false,
  }) async => _revision(
    await _rpc('set_contract_state', {
      'target_contract_id': contractId,
      'expected_revision': expectedRevision,
      'new_state': state,
      'on_date': onDate == null ? null : contractDay(onDate),
      'guardian_signed': guardianSigned,
    }),
  );

  @override
  Future<void> delete(String contractId, int expectedRevision) async {
    final value = _map(
      await _rpc('delete_contract', {
        'target_contract_id': contractId,
        'expected_revision': expectedRevision,
      }),
    );
    await _removeObjects([
      for (final key in value['object_keys'] as List? ?? const [])
        key as String,
    ]);
  }

  @override
  Future<int> saveTemplate(
    String clubId, {
    required String id,
    required String kind,
    required String title,
    required String body,
    bool archived = false,
    int? expectedRevision,
  }) async => _revision(
    await _rpc('save_contract_template', {
      'target_club_id': clubId,
      'target_template_id': id,
      'expected_revision': expectedRevision,
      'new_kind': kind,
      'new_title': title,
      'new_body': body,
      'new_archived': archived,
    }),
  );

  @override
  Future<void> upload(
    String contractId, {
    required String fileId,
    required String kind,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final staged = _map(
      await _rpc('stage_contract_file', {
        'target_contract_id': contractId,
        'target_file_id': fileId,
        'new_kind': kind,
        'new_name': name,
        'new_mime_type': mimeType,
        'new_size': bytes.length,
      }),
    );
    if (staged['state'] == 'staged') {
      try {
        await _client.storage
            .from(_bucket)
            .uploadBinary(
              staged['object_key'] as String,
              bytes,
              fileOptions: FileOptions(contentType: mimeType, upsert: false),
            );
      } on StorageException catch (error) {
        // An earlier attempt may have uploaded it; finalize checks the size.
        if (error.statusCode != '409' && error.statusCode != '400') rethrow;
      }
    }
    await _rpc('finalize_contract_file', {'target_file_id': fileId});
  }

  @override
  Future<void> deleteFile(String fileId) async {
    final key = await _rpc('delete_contract_file', {'target_file_id': fileId});
    if (key is String) await _removeObjects([key]);
  }

  @override
  Future<String> fileLink(ContractFile file) =>
      _client.storage.from(_bucket).createSignedUrl(file.objectKey, 300);

  @override
  Future<List<Contract>> mine(String clubId) async {
    final value = await _rpc('list_my_contracts', {'target_club_id': clubId});
    return [
      for (final item in value as List? ?? const [])
        Contract.fromJson(item as Map<String, dynamic>),
    ];
  }
}

/// The services the contract pages use, set when Supabase starts.
abstract final class ContractsFeature {
  static ContractServices services = const UnconfiguredContractServices();

  static void configure(SupabaseClient client) =>
      services = SupabaseContractServices(client);
}
