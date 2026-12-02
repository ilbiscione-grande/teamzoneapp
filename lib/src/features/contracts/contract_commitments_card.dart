import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/calendar/referee_services.dart'
    show formatKronor;
import 'package:teamzone_app/src/features/contracts/contract_services.dart';

const _monthsSv = [
  'jan',
  'feb',
  'mar',
  'apr',
  'maj',
  'jun',
  'jul',
  'aug',
  'sep',
  'okt',
  'nov',
  'dec',
];
const _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// In Ekonomi: what the signed contracts commit the club to in a year, in
/// sums only. Hidden for those who may not read the contracts and for clubs
/// without the package.
class ContractCommitmentsCard extends StatefulWidget {
  const ContractCommitmentsCard({super.key, required this.clubId, this.year});
  final String clubId;

  /// The year to open with; this year by default.
  final int? year;

  @override
  State<ContractCommitmentsCard> createState() =>
      _ContractCommitmentsCardState();
}

class _ContractCommitmentsCardState extends State<ContractCommitmentsCard> {
  late int _year = widget.year ?? DateTime.now().year;
  late Future<ContractCommitments?> _load = _read();

  Future<ContractCommitments?> _read() async {
    try {
      return await ContractsFeature.services.commitments(widget.clubId, _year);
    } on ContractException {
      // Not a contract reader, or no package: nothing to show.
      return null;
    } catch (error) {
      AppErrors.caught('contracts.commitments', error);
      rethrow;
    }
  }

  @override
  void didUpdateWidget(covariant ContractCommitmentsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clubId != widget.clubId) _load = _read();
  }

  void _move(int by) => setState(() {
    _year += by;
    _load = _read();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<ContractCommitments?>(
    future: _load,
    builder: (context, snapshot) {
      final sv = AppStrings.of(context).isSwedish;
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      if (snapshot.hasError) {
        return Card(
          child: ListTile(
            leading: const Icon(Icons.handshake_outlined),
            title: Text(
              sv
                  ? 'Kontraktens kostnader kunde inte läsas.'
                  : 'The contract costs could not be read.',
            ),
          ),
        );
      }
      final data = snapshot.data;
      if (data == null) return const SizedBox.shrink();
      return Card(
        key: const Key('contract-commitments'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _body(context, data, sv),
        ),
      );
    },
  );

  Widget _body(BuildContext context, ContractCommitments data, bool sv) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final kinds = [
      if (data.player > 0)
        '${sv ? 'Spelare' : 'Players'} ${formatKronor(data.player)}',
      if (data.leader > 0)
        '${sv ? 'Ledare' : 'Leaders'} ${formatKronor(data.leader)}',
      if (data.other > 0)
        '${sv ? 'Övrigt' : 'Other'} ${formatKronor(data.other)}',
    ];
    final highest = data.months.fold(
      0,
      (top, m) => m.total > top ? m.total : top,
    );
    final names = sv ? _monthsSv : _monthsEn;
    final empty = data.contracts == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.handshake_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                sv ? 'Åtaganden enligt kontrakt' : 'Committed by contracts',
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              key: const Key('commitments-prev'),
              tooltip: sv ? 'Föregående år' : 'Previous year',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _move(-1),
            ),
            Text('${data.year}', key: const Key('commitments-year')),
            IconButton(
              key: const Key('commitments-next'),
              tooltip: sv ? 'Nästa år' : 'Next year',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _move(1),
            ),
          ],
        ),
        if (empty)
          Text(
            sv
                ? 'Inga signerade avtal med ersättning ${data.year}.'
                : 'No signed contracts with compensation in ${data.year}.',
          )
        else ...[
          Text(
            formatKronor(data.total),
            key: const Key('commitments-total'),
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            [
              sv
                  ? '${data.contracts} avtal'
                  : '${data.contracts} ${data.contracts == 1 ? 'contract' : 'contracts'}',
              ...kinds,
            ].join(' · '),
          ),
          ExpansionTile(
            key: const Key('commitments-months'),
            tilePadding: EdgeInsets.zero,
            title: Text(sv ? 'Per månad' : 'By month'),
            children: [
              for (final month in data.months)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(width: 40, child: Text(names[month.month - 1])),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: highest == 0 ? 0 : month.total / highest,
                        ),
                      ),
                      SizedBox(
                        width: 96,
                        child: Text(
                          formatKronor(month.total),
                          key: Key('commitments-month-${month.month}'),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        for (final match in data.perMatch)
          Text(
            sv
                ? '${match.count} avtal med ${formatKronor(match.kr)} per match räknas inte in.'
                : '${match.count} ${match.count == 1 ? 'contract' : 'contracts'} at ${formatKronor(match.kr)} per match not counted.',
            key: Key('commitments-match-${match.kr}'),
          ),
        const SizedBox(height: 8),
        Text(
          sv
              ? 'Signerade avtal. Månadsbelopp räknas varje månad avtalet gäller, årsbelopp delas på 12, säsongsbelopp på avtalets månader och engångsbelopp i startmånaden. Inget bokförs.'
              : 'Signed contracts. Monthly amounts count each month the contract runs, yearly ones are split over 12, season ones over the contract\'s months and one-offs in the first month. Nothing is booked.',
          style: muted,
        ),
      ],
    );
  }
}
