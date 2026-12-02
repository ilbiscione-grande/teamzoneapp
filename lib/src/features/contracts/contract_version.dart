/// Kontrakt (product owner, 2026-12-02): a contract's version history and
/// the drafts that extend it. Written by the database on every change; see
/// 20270509090000_contract_versions_benefits.sql.
library;

/// One field's change. [from] and [to] are null for the contract text and
/// the internal notes, which show only as changed.
class ContractChange {
  const ContractChange({required this.field, this.from, this.to});
  factory ContractChange.fromJson(Map<String, dynamic> json) => ContractChange(
    field: json['field'] as String,
    from: json['from'],
    to: json['to'],
  );

  /// person, kind, title, team, role_title, starts_on, ends_on,
  /// compensation, benefits, terms, body, notes, signed_on or terminated_on.
  final String field;
  final Object? from, to;
}

class ContractVersion {
  const ContractVersion({
    required this.at,
    required this.action,
    this.by,
    this.reason,
    this.changes = const [],
  });
  factory ContractVersion.fromJson(Map<String, dynamic> json) =>
      ContractVersion(
        at: DateTime.parse(json['at'] as String).toLocal(),
        action: json['action'] as String,
        by: json['by'] as String?,
        reason: json['reason'] as String?,
        changes: [
          for (final item in json['changes'] as List? ?? const [])
            ContractChange.fromJson(item as Map<String, dynamic>),
        ],
      );
  final DateTime at;

  /// created, extended, changed, signed, terminated or draft (back to draft).
  final String action;

  /// Who made it; null when the account is gone.
  final String? by;

  /// Why a signed contract was changed.
  final String? reason;
  final List<ContractChange> changes;
}

/// A contract made with Förläng from this one.
class ContractExtension {
  const ContractExtension({
    required this.id,
    required this.state,
    required this.startsOn,
    this.endsOn,
  });
  factory ContractExtension.fromJson(Map<String, dynamic> json) =>
      ContractExtension(
        id: json['id'] as String,
        state: json['state'] as String,
        startsOn: DateTime.parse(json['starts_on'] as String),
        endsOn: json['ends_on'] == null
            ? null
            : DateTime.parse(json['ends_on'] as String),
      );
  final String id, state;
  final DateTime startsOn;
  final DateTime? endsOn;
}
