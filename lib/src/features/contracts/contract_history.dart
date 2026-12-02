import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// Kontrakt (product owner, 2026-12-02): who changed the contract, when,
/// what and why. Newest first.
class ContractHistorySection extends StatelessWidget {
  const ContractHistorySection({
    super.key,
    required this.versions,
    required this.swedish,
  });
  final List<ContractVersion> versions;
  final bool swedish;

  static String actionLabel(String action, bool sv) => switch (action) {
    'created' => sv ? 'Skapat' : 'Created',
    'extended' => sv ? 'Skapat som förlängning' : 'Created as an extension',
    'signed' => sv ? 'Markerat som signerat' : 'Marked signed',
    'terminated' => sv ? 'Avslutat i förtid' : 'Terminated',
    'draft' => sv ? 'Tillbaka till utkast' : 'Back to draft',
    _ => sv ? 'Ändrat' : 'Changed',
  };

  static String fieldLabel(String field, bool sv) => switch (field) {
    'person' => sv ? 'Person' : 'Person',
    'kind' => sv ? 'Typ' : 'Kind',
    'title' => sv ? 'Rubrik' : 'Title',
    'team' => sv ? 'Lag' : 'Team',
    'role_title' => sv ? 'Roll' : 'Role',
    'starts_on' => sv ? 'Från' : 'From',
    'ends_on' => sv ? 'Till' : 'To',
    'compensation' => sv ? 'Ersättning' : 'Pay',
    'benefits' => sv ? 'Förmåner' : 'Benefits',
    'terms' => sv ? 'Övriga villkor' : 'Other terms',
    'body' => sv ? 'Avtalstext' : 'Contract text',
    'notes' => sv ? 'Interna anteckningar' : 'Internal notes',
    'signed_on' => sv ? 'Signeringsdatum' : 'Signing date',
    'terminated_on' => sv ? 'Avslutsdatum' : 'End date',
    'guardian_signed' =>
      sv ? 'Vårdnadshavare har skrivit under' : 'Guardian signed',
    _ => field,
  };

  /// "Till: 31 dec. 2026 → 31 jan. 2027", "Förmåner: + Gymkort, − Bostad".
  static String describe(
    ContractChange change,
    bool sv,
    MaterialLocalizations material,
  ) {
    final label = fieldLabel(change.field, sv);
    String value(Object? v) {
      if (v == null || v == '') {
        return switch (change.field) {
          'ends_on' => sv ? 'tills vidare' : 'open-ended',
          'compensation' => sv ? 'ingen' : 'none',
          _ => '–',
        };
      }
      if (change.field.endsWith('_on') && v is String) {
        final day = DateTime.tryParse(v);
        if (day != null) return contractDate(day, sv);
      }
      if (change.field == 'compensation' && v is Map) {
        return contractCompensation(
              (v['kr'] as num?)?.toInt(),
              v['period'] as String?,
              sv,
            ) ??
            '–';
      }
      if (v is bool) return v ? (sv ? 'ja' : 'yes') : (sv ? 'nej' : 'no');
      if (change.field == 'kind' && v is String) {
        return contractKindLabel(v, sv);
      }
      return '$v';
    }

    switch (change.field) {
      case 'body' || 'notes' || 'terms':
        return '$label ${sv ? 'ändrades' : 'changed'}';
      case 'benefits':
        final before = [for (final b in change.from as List? ?? const []) '$b'];
        final after = [for (final b in change.to as List? ?? const []) '$b'];
        final parts = [
          for (final b in after)
            if (!before.contains(b)) '+ $b',
          for (final b in before)
            if (!after.contains(b)) '− $b',
        ];
        return '$label: ${parts.isEmpty ? (sv ? 'ny ordning' : 'reordered') : parts.join(', ')}';
    }
    return '$label: ${value(change.from)} → ${value(change.to)}';
  }

  @override
  Widget build(BuildContext context) {
    final sv = swedish;
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return ExpansionTile(
      key: const Key('contract-history'),
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.history),
      title: Text(sv ? 'Versionshistorik' : 'Version history'),
      subtitle: Text(
        versions.isEmpty
            ? (sv ? 'Inga ändringar sparade' : 'No changes kept')
            : (sv
                  ? '${versions.length} händelser, senast ${contractDate(versions.first.at, sv)}'
                  : '${versions.length} events, last ${contractDate(versions.first.at, sv)}'),
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, version) in versions.indexed)
          ListTile(
            key: Key('contract-version-$i'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              [
                actionLabel(version.action, sv),
                version.by ?? (sv ? 'okänd' : 'unknown'),
              ].join(' · '),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${contractDate(version.at, sv)} '
                  '${material.formatTimeOfDay(TimeOfDay.fromDateTime(version.at), alwaysUse24HourFormat: true)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (version.reason != null)
                  Text(
                    '${sv ? 'Anledning' : 'Reason'}: ${version.reason}',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                for (final change in version.changes)
                  Text(describe(change, sv, material)),
              ],
            ),
          ),
      ],
    );
  }
}
