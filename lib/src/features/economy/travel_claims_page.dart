import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/economy/travel_export.dart';
import 'package:flutter/services.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart';
import 'package:teamzone_app/src/features/economy/travel_expense_dialog.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';
import 'package:teamzone_app/src/features/economy/travel_submit_dialog.dart';

/// Reseersättningar: the club's travel claims for the treasurer (economy
/// approve/manage) and club administrators. Approve or reject sent claims,
/// mark approved ones paid, and set the club's rates.
class TravelClaimsPage extends StatefulWidget {
  const TravelClaimsPage({super.key, required this.clubId});
  final String clubId;

  @override
  State<TravelClaimsPage> createState() => _TravelClaimsPageState();
}

class _TravelClaimsPageState extends State<TravelClaimsPage> {
  String _state = 'submitted';
  late Future<TravelClaims> _load = _read();
  final Set<String> _picked = {};
  bool _busy = false;

  Future<TravelClaims> _read() async {
    try {
      return await TravelFeature.services.claims(widget.clubId, state: _state);
    } catch (error) {
      if (error is! TravelException) AppErrors.caught('travel.claims', error);
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final next = _read();
    setState(() {
      _load = next;
      _picked.clear();
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder.
    }
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _act(
    String operation,
    Future<int> Function() action,
    String done,
  ) async {
    final sv = AppStrings.of(context).isSwedish;
    setState(() => _busy = true);
    try {
      final count = await action();
      _say('$done ($count)');
      await _refresh();
    } on TravelException catch (error) {
      _say(error.message(sv));
    } catch (error) {
      AppErrors.caught(operation, error);
      _say(sv ? 'Det gick inte. Försök igen.' : 'That did not work.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final sv = AppStrings.of(context).isSwedish;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sv ? 'Avslå' : 'Reject'),
        content: TextField(
          key: const Key('travel-reject-reason'),
          controller: controller,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: sv
                ? 'Varför? (syns för personen)'
                : 'Why? (shown to the person)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(sv ? 'Avbryt' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(sv ? 'Avslå' : 'Reject'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (reason == null || !mounted) return;
    await _act(
      'travel.reject',
      () => TravelFeature.services.decide(
        widget.clubId,
        _picked.toList(),
        approve: false,
        reason: reason,
      ),
      sv ? 'Avslagna' : 'Rejected',
    );
  }

  Future<void> _settings(TravelClaims data) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SettingsDialog(
        clubId: widget.clubId,
        swedish: AppStrings.of(context).isSwedish,
        settings: data.settings,
      ),
    );
    if (saved == true && mounted) await _refresh();
  }

  /// Name, period, trips and amount per line, for the club's payment run.
  Future<void> _copy(TravelClaims data) async {
    final sv = AppStrings.of(context).isSwedish;
    final lines = [
      sv
          ? 'Namn\tFrån\tTill\tResor\tMinuter\tKm\tReseersättning\tUtlägg\tUtläggsbelopp\tBelopp'
          : 'Name\tFrom\tTo\tTrips\tMinutes\tKm\tTravel\tExpenses\tExpense amount\tAmount',
      for (final claim in data.claims)
        [
          claim.name,
          travelDay(claim.firstDay),
          travelDay(claim.lastDay),
          claim.tripCount,
          claim.totalMinutes,
          claim.totalKm.toStringAsFixed(1),
          claim.amount,
          claim.expenseCount,
          claim.expenseAmount.toStringAsFixed(2),
          claim.total.toStringAsFixed(2),
        ].join('\t'),
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    _say(sv ? 'Listan är kopierad.' : 'The list is copied.');
  }

  /// The claims the list shows as a CSV or a PDF; one year or all.
  Future<void> _export(TravelClaims data) async {
    final sv = AppStrings.of(context).isSwedish;
    final years = travelClaimYears(data.claims);
    int? year;
    if (years.length > 1) {
      final picked = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(sv ? 'Vilket år?' : 'Which year?'),
          children: [
            SimpleDialogOption(
              key: const Key('travel-export-all'),
              onPressed: () => Navigator.pop(context, 0),
              child: Text(sv ? 'Alla år' : 'All years'),
            ),
            for (final y in years)
              SimpleDialogOption(
                key: Key('travel-export-$y'),
                onPressed: () => Navigator.pop(context, y),
                child: Text('$y'),
              ),
          ],
        ),
      );
      if (picked == null || !mounted) return;
      year = picked == 0 ? null : picked;
    }
    final claims = [
      for (final c in data.claims)
        if (year == null || c.lastDay.year == year) c,
    ];
    final format = await askExportFormat(
      context,
      swedish: sv,
      what: sv ? 'reseersättningar' : 'travel claims',
      count: claims.length,
    );
    if (format == null || !mounted) return;
    final shown = [
      _stateLabel(_state, sv),
      if (year != null) '$year',
    ].join(' · ');
    try {
      final bytes = format == 'csv'
          ? csvBytes(travelClaimsCsv(claims, sv))
          : await travelClaimsPdf(claims, shown: shown, sv: sv);
      final stem = [
        sv ? 'reseersattning' : 'travel-claims',
        _state,
        if (year != null) '$year',
      ].join('-');
      if (await saveExportFile(exportFileName(stem, format), bytes)) {
        _say(sv ? 'Filen är sparad.' : 'File saved.');
      }
    } catch (error) {
      AppErrors.caught('travel.export', error);
      _say(sv ? 'Filen kunde inte sparas.' : 'The file could not be saved.');
    }
  }

  String _stateLabel(String state, bool sv) => switch (state) {
    'submitted' => sv ? 'Att godkänna' : 'To approve',
    'approved' => sv ? 'Godkända' : 'Approved',
    'paid' => sv ? 'Utbetalda' : 'Paid',
    'rejected' => sv ? 'Avslagna' : 'Rejected',
    _ => state,
  };

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    const states = ['submitted', 'approved', 'paid', 'rejected'];
    return Scaffold(
      appBar: AppBar(title: Text(sv ? 'Reseersättningar' : 'Travel claims')),
      body: FutureBuilder<TravelClaims>(
        future: _load,
        builder: (context, snapshot) {
          final error = snapshot.error;
          final data = snapshot.data;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (data != null) _settingsCard(context, data, sv),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final state in states)
                      ChoiceChip(
                        key: Key('travel-filter-$state'),
                        label: Text(
                          [
                            travelClaimState(state, sv),
                            if ((data?.counts[state] ?? 0) > 0 &&
                                state != 'paid')
                              '(${data!.counts[state]})',
                          ].join(' '),
                        ),
                        selected: _state == state,
                        onSelected: (_) {
                          _state = state;
                          _refresh();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (error != null)
                  Text(
                    error is TravelException
                        ? error.message(sv)
                        : (sv
                              ? 'Inskicken kunde inte läsas.'
                              : 'The claims could not be read.'),
                  )
                else if (data == null)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  _actions(data, sv),
                  if (data.claims.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(sv ? 'Inget här.' : 'Nothing here.'),
                    ),
                  for (final claim in data.claims)
                    _claim(context, data, claim, sv),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _settingsCard(BuildContext context, TravelClaims data, bool sv) {
    final s = data.settings;
    return Card(
      child: ListTile(
        key: const Key('travel-settings'),
        leading: Icon(
          s.enabled ? Icons.check_circle_outline : Icons.pause_circle_outline,
        ),
        title: Text(
          s.enabled
              ? (sv ? 'Reseersättning är på' : 'Travel reimbursement is on')
              : (sv ? 'Reseersättning är av' : 'Travel reimbursement is off'),
        ),
        subtitle: Text(
          [
            sv
                ? '${s.perMil} kr/mil · ${s.perHour} kr/timme'
                : '${s.perMil} kr/mil · ${s.perHour} kr/hour',
            s.ledgerAccountName == null
                ? (sv ? 'bokförs inte i Ekonomi' : 'not booked in Ekonomi')
                : (sv
                      ? 'bokförs på ${s.ledgerAccountName}'
                      : 'booked on ${s.ledgerAccountName}'),
          ].join(' · '),
        ),
        trailing: data.canManageSettings
            ? const Icon(Icons.edit_outlined)
            : null,
        onTap: data.canManageSettings ? () => _settings(data) : null,
      ),
    );
  }

  Widget _actions(TravelClaims data, bool sv) {
    final ids = _picked.toList();
    final none = _busy || ids.isEmpty;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (_state == 'submitted')
          FilledButton(
            key: const Key('travel-approve'),
            onPressed: none
                ? null
                : () => _act(
                    'travel.approve',
                    () => TravelFeature.services.decide(
                      widget.clubId,
                      ids,
                      approve: true,
                    ),
                    sv ? 'Godkända' : 'Approved',
                  ),
            child: Text(sv ? 'Godkänn' : 'Approve'),
          ),
        if (_state == 'approved')
          FilledButton(
            key: const Key('travel-paid'),
            onPressed: none
                ? null
                : () => _act(
                    'travel.paid',
                    () => TravelFeature.services.markPaid(widget.clubId, ids),
                    sv ? 'Markerade som utbetalda' : 'Marked paid',
                  ),
            child: Text(sv ? 'Markera utbetald' : 'Mark paid'),
          ),
        if (_state == 'submitted' || _state == 'approved')
          OutlinedButton(
            key: const Key('travel-reject'),
            onPressed: none ? null : _reject,
            child: Text(sv ? 'Avslå' : 'Reject'),
          ),
        if (_state == 'approved' && data.claims.isNotEmpty)
          TextButton.icon(
            key: const Key('travel-copy'),
            onPressed: () => _copy(data),
            icon: const Icon(Icons.copy_outlined),
            label: Text(sv ? 'Kopiera lista' : 'Copy list'),
          ),
        if (data.claims.isNotEmpty)
          TextButton.icon(
            key: const Key('travel-export'),
            onPressed: () => _export(data),
            icon: const Icon(Icons.download_outlined),
            label: Text(sv ? 'Exportera' : 'Export'),
          ),
      ],
    );
  }

  /// How far a paid claim's entry in Ekonomi has come.
  String? _ledgerLabel(String? state, bool sv) => switch (state) {
    'pending' => sv ? 'väntar på bokföring i Ekonomi' : 'waiting in Ekonomi',
    'posted' => sv ? 'bokförd i Ekonomi' : 'booked in Ekonomi',
    'reversed' => sv ? 'återförd i Ekonomi' : 'reversed in Ekonomi',
    'rejected' => sv ? 'avvisad i Ekonomi' : 'rejected in Ekonomi',
    _ => null,
  };

  Widget _claim(
    BuildContext context,
    TravelClaims data,
    TravelClaim claim,
    bool sv,
  ) {
    final material = MaterialLocalizations.of(context);
    final own =
        claim.personId != null && data.ownPersonIds.contains(claim.personId);
    final canPick = !own && _state != 'paid' && _state != 'rejected';
    final period = claim.firstDay == claim.lastDay
        ? material.formatMediumDate(claim.firstDay)
        : '${material.formatMediumDate(claim.firstDay)} – ${material.formatMediumDate(claim.lastDay)}';
    return Card(
      key: Key('travel-club-claim-${claim.id}'),
      margin: const EdgeInsets.only(top: 8),
      child: ExpansionTile(
        leading: canPick
            ? Checkbox(
                key: Key('travel-club-pick-${claim.id}'),
                value: _picked.contains(claim.id),
                onChanged: (on) => setState(
                  () => on == true
                      ? _picked.add(claim.id)
                      : _picked.remove(claim.id),
                ),
              )
            : null,
        title: Text('${claim.name} · ${formatTravelKronor(claim.total)}'),
        subtitle: Text(
          [
            period,
            travelClaimContents(claim, sv),
            if (own) sv ? 'ditt eget' : 'your own',
            ?_ledgerLabel(claim.ledgerState, sv),
          ].join(' · '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              sv
                  ? 'Ersättning vid inskick: ${claim.perMil} kr/mil · ${claim.perHour} kr/timme'
                  : 'Rates when sent: ${claim.perMil} kr/mil · ${claim.perHour} kr/hour',
            ),
          ),
          if (claim.note.isNotEmpty)
            Align(alignment: Alignment.centerLeft, child: Text(claim.note)),
          if ((claim.rejectReason ?? '').isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${sv ? 'Avslag' : 'Rejected'}: ${claim.rejectReason}',
              ),
            ),
          for (final trip in claim.trips)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelEventIcon(trip.eventType), size: 20),
              title: Text(trip.purpose),
              subtitle: Text(
                [
                  material.formatMediumDate(trip.tripOn),
                  describeTrip(trip, sv),
                  if (trip.note.isNotEmpty) trip.note,
                ].join(' · '),
              ),
            ),
          for (final expense in claim.expenses)
            ListTile(
              key: Key('travel-club-expense-${expense.id}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelExpenseIcon(expense.kind), size: 20),
              title: Text(expense.description),
              subtitle: Text(
                [
                  describeExpense(expense, material),
                  travelExpenseKind(expense.kind, sv),
                ].join(' · '),
              ),
              trailing: expense.receipt == null
                  ? null
                  : TextButton.icon(
                      key: Key('travel-club-receipt-${expense.id}'),
                      onPressed: () =>
                          openTravelReceipt(context, expense.receipt!, sv),
                      icon: const Icon(Icons.receipt_outlined),
                      label: Text(sv ? 'Kvitto' : 'Receipt'),
                    ),
            ),
        ],
      ),
    );
  }
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.clubId,
    required this.swedish,
    required this.settings,
  });
  final String clubId;
  final bool swedish;
  final TravelSettings settings;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late bool _enabled = widget.settings.enabled;
  late final _perMil = TextEditingController(text: '${widget.settings.perMil}');
  late final _perHour = TextEditingController(
    text: '${widget.settings.perHour}',
  );
  late final _instructions = TextEditingController(
    text: widget.settings.instructions,
  );
  late String? _account =
      widget.settings.ledgerAccounts.any(
        (a) => a.id == widget.settings.ledgerAccountId,
      )
      ? widget.settings.ledgerAccountId
      : null;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _perMil.dispose();
    _perHour.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final sv = widget.swedish;
    final perMil = int.tryParse(_perMil.text.trim()) ?? -1;
    final perHour = int.tryParse(_perHour.text.trim()) ?? -1;
    if (perMil < 0 || perMil > 1000 || perHour < 0 || perHour > 2000) {
      setState(
        () => _error = sv
            ? 'Ange 0–1000 kr/mil och 0–2000 kr/timme.'
            : 'Enter 0–1000 kr/mil and 0–2000 kr/hour.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await TravelFeature.services.saveSettings(
        widget.clubId,
        TravelSettings(
          enabled: _enabled,
          perMil: perMil,
          perHour: perHour,
          instructions: _instructions.text.trim(),
          ledgerAccountId: _account,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (error is! TravelException) {
        AppErrors.caught('travel.settings', error);
      }
      if (mounted) {
        setState(
          () => _error = error is TravelException
              ? error.message(sv)
              : (sv ? 'Det gick inte att spara.' : 'Could not save.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    return AlertDialog(
      title: Text(sv ? 'Reseersättning' : 'Travel reimbursement'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const Key('travel-settings-enabled'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                sv ? 'Medlemmar kan skicka in resor' : 'Members can send trips',
              ),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('travel-settings-per-mil'),
                    controller: _perMil,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'kr/mil'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('travel-settings-per-hour'),
                    controller: _perHour,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: sv ? 'kr/timme' : 'kr/hour',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              sv
                  ? 'Skatteverkets skattefria milersättning för egen bil är 25 kr/mil. Klubben bestämmer vad som gäller. Ändrade belopp gäller nya inskick.'
                  : 'The tax-free mileage allowance for an own car is 25 kr/mil. The club decides what applies. New rates apply to new claims.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            TextField(
              controller: _instructions,
              maxLength: 1000,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                labelText: sv
                    ? 'Instruktion till medlemmarna (valfri)'
                    : 'Instructions to members (optional)',
                hintText: sv
                    ? 'Till exempel: skicka in senast den 5:e varje månad'
                    : 'For example: send by the 5th of each month',
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              key: const Key('travel-settings-account'),
              initialValue: _account,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: sv
                    ? 'Bokför utbetalningar i Ekonomi på'
                    : 'Book payouts in Ekonomi on',
                helperText: sv
                    ? 'Varje utbetalt inskick blir en post som väntar på att bokföras i Ekonomi.'
                    : 'Each paid claim becomes an entry waiting to be booked in Ekonomi.',
                helperMaxLines: 3,
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(sv ? 'Bokför inte' : 'Do not book'),
                ),
                for (final a in widget.settings.ledgerAccounts)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: (value) => setState(() => _account = value),
            ),
            if (widget.settings.ledgerAccounts.isEmpty)
              Text(
                sv
                    ? 'Klubben har inga konton i Ekonomi än.'
                    : 'The club has no accounts in Ekonomi yet.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('travel-settings-save'),
          onPressed: _busy ? null : _save,
          child: Text(sv ? 'Spara' : 'Save'),
        ),
      ],
    );
  }
}
