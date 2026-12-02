import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/contracts/contract_benefits.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// Kontrakt (product owner, 2026-12-02): a contract read, not edited. The
/// board opens a contract here and has to choose Redigera to change it.
class ContractOverview extends StatelessWidget {
  const ContractOverview({
    super.key,
    required this.contract,
    required this.swedish,
  });
  final Contract contract;
  final bool swedish;

  @override
  Widget build(BuildContext context) {
    final sv = swedish;
    final c = contract;
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    Widget fact(String label, String value, [Key? key]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, key: key)),
        ],
      ),
    );
    final period =
        '${contractDate(c.startsOn, sv)} – '
        '${c.endsOn == null ? (sv ? 'tills vidare' : 'open-ended') : contractDate(c.endsOn!, sv)}';
    return Column(
      key: const Key('contract-overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                fact(sv ? 'Person' : 'Person', c.name),
                fact(sv ? 'Typ' : 'Kind', contractKindLabel(c.kind, sv)),
                if (c.teamName != null) fact(sv ? 'Lag' : 'Team', c.teamName!),
                if (c.roleTitle.isNotEmpty)
                  fact(sv ? 'Roll' : 'Role', c.roleTitle),
                fact(
                  sv ? 'Avtalstid' : 'Period',
                  period,
                  const Key('contract-overview-period'),
                ),
                fact(
                  sv ? 'Ersättning' : 'Pay',
                  contractCompensation(
                        c.compensationKr,
                        c.compensationPeriod,
                        sv,
                      ) ??
                      (sv ? 'Ingen' : 'None'),
                  const Key('contract-overview-pay'),
                ),
              ],
            ),
          ),
        ),
        if (c.minor == true) ...[
          const SizedBox(height: 12),
          Card(
            key: const Key('contract-minor'),
            margin: EdgeInsets.zero,
            color: c.guardianSigned
                ? null
                : theme.colorScheme.tertiaryContainer,
            child: ListTile(
              leading: const Icon(Icons.family_restroom_outlined),
              title: Text(
                sv
                    ? 'Minderårig när avtalet börjar'
                    : 'A minor when the contract starts',
              ),
              subtitle: Text(
                [
                  c.guardianSigned
                      ? (sv
                            ? 'En vårdnadshavare har skrivit under.'
                            : 'A guardian has signed.')
                      : (sv
                            ? 'En vårdnadshavare ska skriva under avtalet.'
                            : 'A guardian has to sign the contract.'),
                  c.guardians.isEmpty
                      ? (sv
                            ? 'Ingen vårdnadshavare är kopplad i TeamZone, så ingen vårdnadshavare ser avtalet i appen.'
                            : 'No guardian is linked in TeamZone, so no guardian sees the contract in the app.')
                      : (sv
                            ? 'Ser avtalet i Mina kontrakt: ${c.guardians.join(', ')}.'
                            : 'Sees it in My contracts: ${c.guardians.join(', ')}.'),
                ].join(' '),
              ),
            ),
          ),
        ],
        heading(sv ? 'Förmåner' : 'Benefits'),
        if (c.benefits.isEmpty)
          Text(sv ? 'Inga förmåner angivna.' : 'No benefits listed.')
        else
          ContractBenefitsList(
            key: const Key('contract-overview-benefits'),
            benefits: c.benefits,
          ),
        if (c.terms.isNotEmpty) ...[
          heading(sv ? 'Övriga villkor' : 'Other terms'),
          Text(c.terms),
        ],
        if ((c.notes ?? '').isNotEmpty) ...[
          heading(sv ? 'Interna anteckningar' : 'Internal notes'),
          Text(c.notes!),
        ],
        if (c.body.isNotEmpty)
          ExpansionTile(
            key: const Key('contract-overview-body'),
            tilePadding: EdgeInsets.zero,
            title: Text(sv ? 'Avtalstext' : 'Contract text'),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [SelectableText(c.body)],
          ),
      ],
    );
  }
}
