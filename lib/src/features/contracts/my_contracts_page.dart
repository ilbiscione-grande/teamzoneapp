import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/contracts/contract_benefits.dart';
import 'package:teamzone_app/src/features/contracts/contract_files.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// Mina kontrakt: the signed-in person's own signed and ended contracts in
/// the active club, and those of children under 18 they are a guardian of,
/// read only.
class MyContractsPage extends StatefulWidget {
  const MyContractsPage({super.key, required this.clubId});
  final String clubId;

  @override
  State<MyContractsPage> createState() => _MyContractsPageState();
}

class _MyContractsPageState extends State<MyContractsPage> {
  late Future<List<Contract>> _load = _read();

  Future<List<Contract>> _read() async {
    try {
      return await ContractsFeature.services.mine(widget.clubId);
    } catch (error) {
      if (error is! ContractException) {
        AppErrors.caught('contracts.mine', error);
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    return Scaffold(
      appBar: AppBar(title: Text(sv ? 'Mina kontrakt' : 'My contracts')),
      body: FutureBuilder<List<Contract>>(
        future: _load,
        builder: (context, snapshot) {
          final error = snapshot.error;
          if (error != null) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  error is ContractException
                      ? error.message(sv)
                      : (sv
                            ? 'Kontrakten kunde inte läsas.'
                            : 'The contracts could not be read.'),
                ),
                if (error is! ContractException)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _load = _read();
                      }),
                      child: Text(sv ? 'Försök igen' : 'Retry'),
                    ),
                  ),
              ],
            );
          }
          final contracts = snapshot.data;
          if (contracts == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (contracts.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                sv
                    ? 'Du har inga signerade kontrakt med klubben, och inga barn under 18 år med kontrakt.'
                    : 'You have no signed contracts with the club, and no children under 18 with contracts.',
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              for (final c in contracts)
                Card(
                  key: Key('my-contract-${c.id}'),
                  margin: const EdgeInsets.only(top: 8),
                  child: ExpansionTile(
                    title: Text(
                      c.forChild ? '${c.name} · ${c.title}' : c.title,
                    ),
                    subtitle: Text(
                      [
                        contractStatusLabel(c.status, sv),
                        c.endsOn == null
                            ? '${contractDate(c.startsOn, sv)} – ${sv ? 'tills vidare' : 'open-ended'}'
                            : '${contractDate(c.startsOn, sv)} – ${contractDate(c.endsOn!, sv)}',
                        ?contractCompensation(
                          c.compensationKr,
                          c.compensationPeriod,
                          sv,
                        ),
                      ].join(' · '),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.benefits.isNotEmpty) ...[
                        Text(
                          sv ? 'Förmåner' : 'Benefits',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        ContractBenefitsList(benefits: c.benefits),
                        const SizedBox(height: 8),
                      ],
                      if (c.terms.isNotEmpty) ...[
                        Text(
                          sv ? 'Övriga villkor' : 'Other terms',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(c.terms),
                        const SizedBox(height: 8),
                      ],
                      ContractFilesSection(files: c.files, swedish: sv),
                      if (c.body.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          sv ? 'Avtalstext' : 'Contract text',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        SelectableText(c.body),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
