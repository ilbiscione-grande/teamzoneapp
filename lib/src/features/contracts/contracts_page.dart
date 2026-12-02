import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/contracts/contract_export.dart';
import 'package:teamzone_app/src/features/contracts/contract_page.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_templates_view.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// Kontrakt: the club's contracts with players and leaders at a glance,
/// what is expiring first, and the club's templates.
class ContractsPage extends StatefulWidget {
  const ContractsPage({super.key, required this.clubId, this.filter});
  final String clubId;

  /// The filter to open with, such as 'expiring' from the reminder.
  final String? filter;

  @override
  State<ContractsPage> createState() => _ContractsPageState();
}

/// The overview's filters; [statuses] null means all but ended ones.
const _filters = <(String, Set<String>?)>[
  ('current', {'active', 'expiring', 'upcoming'}),
  ('expiring', {'expiring'}),
  ('draft', {'draft'}),
  ('ended', {'ended', 'terminated'}),
  ('all', null),
];

class _ContractsPageState extends State<ContractsPage> {
  late Future<ClubContracts> _load = _read();
  late String _filter = _known(widget.filter) ?? 'current';

  static String? _known(String? filter) =>
      _filters.any((f) => f.$1 == filter) ? filter : null;

  /// A reminder opened while the page is shown switches the filter.
  @override
  void didUpdateWidget(covariant ContractsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _known(widget.filter);
    if (next != null && widget.filter != oldWidget.filter) _filter = next;
  }

  String? _kind;
  String _query = '';

  Future<ClubContracts> _read() async {
    try {
      return await ContractsFeature.services.list(widget.clubId);
    } catch (error) {
      if (error is! ContractException) {
        AppErrors.caught('contracts.list', error);
      }
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final next = _read();
    setState(() {
      _load = next;
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder.
    }
  }

  Future<void> _open(ClubContracts data, [Contract? contract]) async {
    await ContractPage.open(
      context,
      clubId: widget.clubId,
      club: data,
      contractId: contract?.id,
    );
    if (mounted) await _refresh();
  }

  /// The rows the list shows, as a CSV or a PDF.
  Future<void> _export(ClubContracts data, List<Contract> shown) async {
    final sv = AppStrings.of(context).isSwedish;
    final format = await askExportFormat(
      context,
      swedish: sv,
      what: sv ? 'kontrakt' : 'contracts',
      count: shown.length,
    );
    if (format == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final label = [
      _filterLabel(_filter, sv),
      if (_kind != null) contractKindLabel(_kind!, sv),
      if (_query.trim().isNotEmpty) '"${_query.trim()}"',
    ].join(' · ');
    try {
      final bytes = format == 'csv'
          ? csvBytes(contractsCsv(shown, sv))
          : await contractsPdf(
              shown,
              club: data.clubName,
              shown: label,
              sv: sv,
            );
      final saved = await saveExportFile(
        exportFileName(sv ? 'kontrakt' : 'contracts', format),
        bytes,
      );
      if (saved) {
        messenger?.showSnackBar(
          SnackBar(content: Text(sv ? 'Filen är sparad.' : 'File saved.')),
        );
      }
    } catch (error) {
      AppErrors.caught('contracts.export', error);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            sv ? 'Filen kunde inte sparas.' : 'The file could not be saved.',
          ),
        ),
      );
    }
  }

  String _filterLabel(String key, bool sv) => switch (key) {
    'current' => sv ? 'Gällande' : 'Current',
    'expiring' => sv ? 'Löper ut snart' : 'Expiring',
    'draft' => sv ? 'Utkast' : 'Drafts',
    'ended' => sv ? 'Avslutade' : 'Ended',
    _ => sv ? 'Alla' : 'All',
  };

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(sv ? 'Kontrakt' : 'Contracts'),
          bottom: TabBar(
            tabs: [
              Tab(text: sv ? 'Kontrakt' : 'Contracts'),
              Tab(text: sv ? 'Mallar' : 'Templates'),
            ],
          ),
        ),
        floatingActionButton: FutureBuilder<ClubContracts>(
          future: _load,
          builder: (context, snapshot) => snapshot.data?.canEdit == true
              ? FloatingActionButton.extended(
                  key: const Key('contract-new'),
                  onPressed: () => _open(snapshot.data!),
                  icon: const Icon(Icons.add),
                  label: Text(sv ? 'Nytt kontrakt' : 'New contract'),
                )
              : const SizedBox.shrink(),
        ),
        body: FutureBuilder<ClubContracts>(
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
                        onPressed: _refresh,
                        child: Text(sv ? 'Försök igen' : 'Retry'),
                      ),
                    ),
                ],
              );
            }
            final data = snapshot.data;
            if (data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return TabBarView(
              children: [
                RefreshIndicator(
                  onRefresh: _refresh,
                  child: _overview(context, data, sv),
                ),
                ContractTemplatesView(
                  clubId: widget.clubId,
                  data: data,
                  onChanged: _refresh,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _overview(BuildContext context, ClubContracts data, bool sv) {
    final theme = Theme.of(context);
    final statuses = _filters.firstWhere((f) => f.$1 == _filter).$2;
    final query = _query.trim().toLowerCase();
    final shown = data.contracts
        .where(
          (c) =>
              (statuses == null || statuses.contains(c.status)) &&
              (_kind == null || c.kind == _kind) &&
              (query.isEmpty ||
                  c.name.toLowerCase().contains(query) ||
                  c.title.toLowerCase().contains(query)),
        )
        .toList();
    int count(Set<String>? s) =>
        data.contracts.where((c) => s == null || s.contains(c.status)).length;
    final missingSigned = data.contracts
        .where(
          (c) =>
              !c.hasSignedFile &&
              const {'active', 'expiring', 'upcoming'}.contains(c.status),
        )
        .length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat(
              context,
              sv ? 'Gällande' : 'Current',
              count({'active', 'expiring'}),
            ),
            _stat(
              context,
              sv ? 'Löper ut inom 60 dagar' : 'Expiring in 60 days',
              count({'expiring'}),
              warn: count({'expiring'}) > 0,
            ),
            _stat(context, sv ? 'Kommande' : 'Upcoming', count({'upcoming'})),
            _stat(context, sv ? 'Utkast' : 'Drafts', count({'draft'})),
            if (missingSigned > 0)
              _stat(
                context,
                sv ? 'Saknar signerat avtal' : 'No signed document',
                missingSigned,
                warn: true,
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('contracts-search'),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: sv ? 'Sök namn eller rubrik' : 'Search name or title',
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final f in _filters)
              ChoiceChip(
                key: Key('contracts-filter-${f.$1}'),
                label: Text('${_filterLabel(f.$1, sv)} (${count(f.$2)})'),
                selected: _filter == f.$1,
                onSelected: (_) => setState(() => _filter = f.$1),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final kind in const [null, 'player', 'leader', 'other'])
              FilterChip(
                label: Text(
                  kind == null
                      ? (sv ? 'Alla roller' : 'All roles')
                      : contractKindLabel(kind, sv),
                ),
                selected: _kind == kind,
                onSelected: (_) => setState(() => _kind = kind),
              ),
          ],
        ),
        if (shown.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('contracts-export'),
              onPressed: () => _export(data, shown),
              icon: const Icon(Icons.download_outlined),
              label: Text(sv ? 'Exportera' : 'Export'),
            ),
          ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              data.contracts.isEmpty
                  ? (sv
                        ? 'Inga kontrakt ännu. Börja med en mall under Mallar, och skapa sedan ett kontrakt.'
                        : 'No contracts yet. Start with a template, then make a contract.')
                  : (sv ? 'Inget här.' : 'Nothing here.'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final c in shown) _tile(context, data, c, sv),
      ],
    );
  }

  Widget _stat(
    BuildContext context,
    String label,
    int value, {
    bool warn = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: warn ? scheme.errorContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: Theme.of(context).textTheme.titleLarge),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, ClubContracts data, Contract c, bool sv) {
    final scheme = Theme.of(context).colorScheme;
    final period = c.endsOn == null
        ? '${contractDate(c.startsOn, sv)} – ${sv ? 'tills vidare' : 'open-ended'}'
        : '${contractDate(c.startsOn, sv)} – ${contractDate(c.endsOn!, sv)}';
    final pay = contractCompensation(
      c.compensationKr,
      c.compensationPeriod,
      sv,
    );
    final warn = c.status == 'expiring';
    return Card(
      key: Key('contract-${c.id}'),
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: Icon(
          c.kind == 'leader'
              ? Icons.sports_outlined
              : c.kind == 'player'
              ? Icons.directions_run
              : Icons.description_outlined,
        ),
        title: Text('${c.name} · ${c.title}'),
        subtitle: Text(
          [
            [
              contractKindLabel(c.kind, sv),
              if (c.roleTitle.isNotEmpty) c.roleTitle,
              if (c.teamName != null) c.teamName!,
            ].join(', '),
            period,
            ?pay,
          ].join('\n'),
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              contractStatusLabel(c.status, sv),
              style: TextStyle(
                color: warn ? scheme.error : null,
                fontWeight: warn ? FontWeight.w600 : null,
              ),
            ),
            if (c.state != 'draft' && !c.hasSignedFile)
              Icon(Icons.warning_amber_outlined, size: 18, color: scheme.error),
          ],
        ),
        onTap: () => _open(data, c),
      ),
    );
  }
}
