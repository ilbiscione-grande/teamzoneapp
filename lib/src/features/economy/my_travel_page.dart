import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/economy/travel_expense_dialog.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';
import 'package:teamzone_app/src/features/economy/travel_submit_dialog.dart';
import 'package:teamzone_app/src/features/economy/travel_trip_dialog.dart';

IconData travelEventIcon(String? type) => switch (type) {
  'training' => Icons.directions_run,
  'match' => Icons.sports_soccer,
  'meeting' => Icons.groups_outlined,
  null => Icons.directions_car_outlined,
  _ => Icons.event_outlined,
};

/// "Skickad", "Godkänd" …
String travelClaimState(String state, bool swedish) => switch (state) {
  'submitted' => swedish ? 'Skickad' : 'Sent',
  'approved' => swedish ? 'Godkänd' : 'Approved',
  'rejected' => swedish ? 'Avslagen' : 'Rejected',
  'paid' => swedish ? 'Utbetald' : 'Paid',
  _ => state,
};

/// Mina resor: the signed-in user's own trip journal in the active club, the
/// club's activities to add with one tap, and what was sent to the club.
class MyTravelPage extends StatefulWidget {
  const MyTravelPage({super.key, required this.clubId, this.onOpenClaims});
  final String clubId;

  /// Opens the club's claims, for the treasurer.
  final VoidCallback? onOpenClaims;

  @override
  State<MyTravelPage> createState() => _MyTravelPageState();
}

class _MyTravelPageState extends State<MyTravelPage> {
  late Future<MyTravel> _load = _read();
  final Set<String> _adding = {};

  Future<MyTravel> _read() async {
    try {
      return await TravelFeature.services.mine(widget.clubId);
    } catch (error) {
      if (error is! TravelException) AppErrors.caught('travel.mine', error);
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

  @override
  void didUpdateWidget(covariant MyTravelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clubId != widget.clubId) _load = _read();
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _edit(
    MyTravel data, {
    TravelTrip? trip,
    TravelSuggestion? suggestion,
  }) async {
    final saved = await TravelTripDialog.open(
      context,
      clubId: widget.clubId,
      swedish: AppStrings.of(context).isSwedish,
      trip: trip,
      suggestion: suggestion,
      defaults: data.defaults,
    );
    if (saved && mounted) await _refresh();
  }

  /// One tap: the standard trip for the activity's day. The day's other
  /// activities ride along, since one day is one trip unless the person adds
  /// another one themselves.
  Future<void> _quickAdd(MyTravel data, TravelSuggestion item) async {
    final date = travelDateOf(item.startsAt);
    final day = [
      item,
      for (final other in data.suggestions)
        if (other != item && travelDateOf(other.startsAt) == date) other,
    ];
    if (travelDayTrip(day, data.defaults) == null) {
      return _edit(data, suggestion: item);
    }
    await _addWithDefaults(data, day);
  }

  /// One trip for each day of [items]: the saved trip to the day's place
  /// (the longest, if several) or else the standard trip. The first activity
  /// of the day carries the trip and the purpose names them all. Days saved
  /// stay saved if one fails; a day with neither is left out.
  Future<void> _addWithDefaults(
    MyTravel data,
    List<TravelSuggestion> items,
  ) async {
    if (items.isEmpty) return;
    final sv = AppStrings.of(context).isSwedish;
    setState(() => _adding.addAll(items.map((item) => item.eventId)));
    try {
      for (final day in groupTravelDays(items)) {
        final trip = travelDayTrip(day, data.defaults);
        if (trip == null) continue;
        final first = day.first;
        await TravelFeature.services.saveTrip(
          widget.clubId,
          TravelTripDraft(
            id: newTravelId(),
            tripOn: first.startsAt,
            purpose: travelDayPurpose(day),
            eventId: first.eventId,
            minutes: trip.minutes,
            km: trip.km,
            roundTrip: trip.roundTrip,
          ),
          null,
        );
      }
    } on TravelException catch (error) {
      _say(error.message(sv));
    } catch (error) {
      AppErrors.caught('travel.quick_add', error);
      _say(sv ? 'Resan kunde inte sparas.' : 'The trip could not be saved.');
    } finally {
      if (mounted) {
        setState(() => _adding.removeAll(items.map((item) => item.eventId)));
        await _refresh();
      }
    }
  }

  String _describe(TravelDefaults trip, bool sv) => describeTrip(
    TravelTrip(
      id: '',
      tripOn: DateTime.now(),
      purpose: '',
      revision: 0,
      minutes: trip.minutes,
      km: trip.km,
      roundTrip: trip.roundTrip,
    ),
    sv,
  );

  Future<void> _defaults(MyTravel data, {TravelPlace? place}) async {
    final saved = await TravelDefaultsDialog.open(
      context,
      clubId: widget.clubId,
      swedish: AppStrings.of(context).isSwedish,
      defaults: place?.trip ?? data.defaults,
      place: place?.name,
    );
    if (saved && mounted) await _refresh();
  }

  Future<void> _submit(MyTravel data) async {
    final sv = AppStrings.of(context).isSwedish;
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => TravelSubmitDialog(
        clubId: widget.clubId,
        swedish: sv,
        trips: data.trips,
        expenses: data.expenses,
        settings: data.settings,
      ),
    );
    if (sent == true && mounted) {
      _say(sv ? 'Skickat till klubben.' : 'Sent to the club.');
      await _refresh();
    }
  }

  Future<void> _editExpense([TravelExpense? expense]) async {
    final saved = await TravelExpenseDialog.open(
      context,
      clubId: widget.clubId,
      swedish: AppStrings.of(context).isSwedish,
      expense: expense,
    );
    if (saved && mounted) await _refresh();
  }

  Future<void> _withdraw(TravelClaim claim) async {
    final sv = AppStrings.of(context).isSwedish;
    try {
      await TravelFeature.services.withdraw(claim.id);
      _say(
        sv
            ? 'Inskicket är tillbakataget. Resorna går att ändra igen.'
            : 'The claim is withdrawn. The trips can be changed again.',
      );
      await _refresh();
    } on TravelException catch (error) {
      _say(error.message(sv));
    } catch (error) {
      AppErrors.caught('travel.withdraw', error);
      _say(sv ? 'Det gick inte.' : 'That did not work.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    return Scaffold(
      appBar: AppBar(title: Text(sv ? 'Mina resor' : 'My trips')),
      floatingActionButton: FutureBuilder<MyTravel>(
        future: _load,
        builder: (context, snapshot) => snapshot.data?.canEdit != true
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                key: const Key('travel-add'),
                onPressed: () => _edit(snapshot.data!),
                icon: const Icon(Icons.add),
                label: Text(sv ? 'Ny resa' : 'New trip'),
              ),
      ),
      body: FutureBuilder<MyTravel>(
        future: _load,
        builder: (context, snapshot) {
          final error = snapshot.error;
          if (error != null) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  error is TravelException
                      ? error.message(sv)
                      : (sv
                            ? 'Resorna kunde inte läsas.'
                            : 'The trips could not be read.'),
                ),
                if (error is! TravelException)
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
          return RefreshIndicator(
            onRefresh: _refresh,
            child: _body(context, data, sv),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, MyTravel data, bool sv) {
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final settings = data.settings;
    final defaults = data.defaults;
    final attended = data.suggestions.where((item) => item.attended).toList();
    final openMinutes = data.trips.fold(0, (sum, t) => sum + t.totalMinutes);
    final openKm = data.trips.fold(0.0, (sum, t) => sum + t.totalKm);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(
          sv
              ? 'Bara du ser och skriver dina resor. Klubben ser dem när du skickar in.'
              : 'Only you see and write your trips. The club sees them when you send them.',
          style: muted,
        ),
        if (!data.canEdit)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              const TravelException('package_read_only').message(sv),
              key: const Key('travel-read-only'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  settings.enabled
                      ? (sv
                            ? 'Klubbens ersättning: ${settings.perMil} kr/mil · ${settings.perHour} kr/timme'
                            : 'Club rates: ${settings.perMil} kr/mil · ${settings.perHour} kr/hour')
                      : (sv
                            ? 'Klubben har inte slagit på reseersättning ännu. Du kan föra journal och skicka in när den är på.'
                            : 'The club has not turned on travel reimbursement yet. Keep your journal and send it when it is on.'),
                ),
                if (settings.instructions.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(settings.instructions, style: muted),
                ],
                if (data.canDecide && widget.onOpenClaims != null)
                  TextButton.icon(
                    key: const Key('travel-open-claims'),
                    onPressed: widget.onOpenClaims,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: Text(
                      sv ? 'Klubbens reseersättningar' : 'Club travel claims',
                    ),
                  ),
              ],
            ),
          ),
        ),
        ListTile(
          key: const Key('travel-defaults'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.home_work_outlined),
          title: Text(sv ? 'Standardresa' : 'Standard trip'),
          subtitle: Text(
            defaults == null
                ? (sv
                      ? 'Spara din vanliga resa, t.ex. 30 min enkel väg, så lägger du till aktiviteter med ett tryck.'
                      : 'Save your usual trip, e.g. 30 min one way, to add activities with one tap.')
                : _describe(defaults, sv),
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: data.canEdit ? () => _defaults(data) : null,
        ),
        for (final place in data.places)
          ListTile(
            key: Key('travel-place-${place.name}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: Text(place.name),
            subtitle: Text(_describe(place.trip, sv)),
            trailing: const Icon(Icons.edit_outlined),
            onTap: data.canEdit ? () => _defaults(data, place: place) : null,
          ),
        if (data.suggestions.isNotEmpty) ...[
          const Divider(),
          Text(
            sv ? 'Dina aktiviteter' : 'Your activities',
            style: theme.textTheme.titleMedium,
          ),
          Text(
            sv
                ? 'De senaste 60 dagarna, utan resa ännu. Flera aktiviteter samma dag blir en resa.'
                : 'The last 60 days, without a trip yet. Several activities on one day are one trip.',
            style: muted,
          ),
          if (data.canEdit && defaults != null && attended.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  key: const Key('travel-add-attended'),
                  icon: const Icon(Icons.playlist_add_check),
                  label: Text(
                    sv
                        ? 'Lägg till där du var närvarande (${attended.length})'
                        : 'Add those you attended (${attended.length})',
                  ),
                  onPressed: _adding.isEmpty
                      ? () => _addWithDefaults(data, attended)
                      : null,
                ),
              ),
            ),
          for (final item in data.suggestions)
            ListTile(
              key: Key('travel-suggestion-${item.eventId}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelEventIcon(item.eventType)),
              title: Text(item.title),
              subtitle: Text(
                [
                  material.formatMediumDate(item.startsAt),
                  if (item.teamName.isNotEmpty) item.teamName,
                  if (item.place.isNotEmpty) item.place,
                  if (item.attended) sv ? 'Närvarande' : 'Attended',
                ].join(' · '),
              ),
              onTap: data.canEdit ? () => _edit(data, suggestion: item) : null,
              trailing: _adding.contains(item.eventId)
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      key: Key('travel-quick-add-${item.eventId}'),
                      tooltip: item.placeTrip != null
                          ? (sv
                                ? 'Lägg till med resan till ${item.place}'
                                : 'Add with the trip to ${item.place}')
                          : defaults == null
                          ? (sv ? 'Lägg till resa' : 'Add trip')
                          : (sv
                                ? 'Lägg till med standardresan'
                                : 'Add with the standard trip'),
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: data.canEdit
                          ? () => _quickAdd(data, item)
                          : null,
                    ),
            ),
        ],
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Text(
                sv ? 'Ej inskickade resor' : 'Trips not sent',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (data.trips.isNotEmpty || data.expenses.isNotEmpty)
              FilledButton.icon(
                key: const Key('travel-submit'),
                onPressed: settings.enabled && data.canEdit
                    ? () => _submit(data)
                    : null,
                icon: const Icon(Icons.send_outlined),
                label: Text(sv ? 'Skicka till klubben' : 'Send to the club'),
              ),
          ],
        ),
        if (data.trips.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              sv
                  ? 'Inga resor att skicka. Lägg till från dina aktiviteter eller med Ny resa.'
                  : 'No trips to send. Add from your activities or with New trip.',
              style: muted,
            ),
          )
        else ...[
          Text(
            travelTotals(data.trips.length, openMinutes, openKm, sv),
            style: muted,
          ),
          for (final trip in data.trips)
            ListTile(
              key: Key('travel-trip-${trip.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelEventIcon(trip.eventType)),
              title: Text(trip.purpose),
              subtitle: Text(
                '${material.formatMediumDate(trip.tripOn)} · ${describeTrip(trip, sv)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: data.canEdit ? () => _edit(data, trip: trip) : null,
            ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                sv ? 'Utlägg' : 'Expenses',
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (data.canEdit)
              TextButton.icon(
                key: const Key('travel-add-expense'),
                onPressed: () => _editExpense(),
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(sv ? 'Nytt utlägg' : 'New expense'),
              ),
          ],
        ),
        if (data.expenses.isEmpty)
          Text(
            sv
                ? 'Parkering, biljetter, material: lägg till med ett foto av kvittot.'
                : 'Parking, tickets, material: add them with a photo of the receipt.',
            style: muted,
          ),
        for (final expense in data.expenses)
          ListTile(
            key: Key('travel-expense-${expense.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(travelExpenseIcon(expense.kind)),
            title: Text(expense.description),
            subtitle: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: describeExpense(expense, material)),
                  if (expense.receipt == null)
                    TextSpan(
                      text: sv ? ' · Kvitto saknas' : ' · Receipt missing',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                ],
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: data.canEdit ? () => _editExpense(expense) : null,
          ),
        if (data.claims.isNotEmpty) ...[
          const Divider(),
          Text(sv ? 'Inskickat' : 'Sent', style: theme.textTheme.titleMedium),
          for (final claim in data.claims) _claim(context, claim, sv),
        ],
      ],
    );
  }

  Widget _claim(BuildContext context, TravelClaim claim, bool sv) {
    final material = MaterialLocalizations.of(context);
    final period = claim.firstDay == claim.lastDay
        ? material.formatMediumDate(claim.firstDay)
        : '${material.formatMediumDate(claim.firstDay)} – ${material.formatMediumDate(claim.lastDay)}';
    return Card(
      key: Key('travel-claim-${claim.id}'),
      margin: const EdgeInsets.only(top: 8),
      child: ExpansionTile(
        title: Text('$period · ${formatTravelKronor(claim.total)}'),
        subtitle: Text(
          [
            travelClaimState(claim.state, sv),
            travelClaimContents(claim, sv),
            if (claim.state == 'rejected' &&
                (claim.rejectReason ?? '').isNotEmpty)
              claim.rejectReason!,
          ].join(' · '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [
          if (claim.state == 'rejected')
            Text(
              sv
                  ? 'Det ligger bland ej inskickat igen och kan ändras och skickas på nytt.'
                  : 'It is back among what is not sent and can be changed and sent again.',
            ),
          for (final trip in claim.trips)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelEventIcon(trip.eventType), size: 20),
              title: Text(trip.purpose),
              subtitle: Text(
                '${material.formatMediumDate(trip.tripOn)} · ${describeTrip(trip, sv)}',
              ),
            ),
          for (final expense in claim.expenses)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(travelExpenseIcon(expense.kind), size: 20),
              title: Text(expense.description),
              subtitle: Text(describeExpense(expense, material)),
              trailing: expense.receipt == null
                  ? null
                  : IconButton(
                      tooltip: sv ? 'Visa kvitto' : 'Show receipt',
                      icon: const Icon(Icons.receipt_outlined),
                      onPressed: () =>
                          openTravelReceipt(context, expense.receipt!, sv),
                    ),
            ),
          if (claim.note.isNotEmpty)
            Align(alignment: Alignment.centerLeft, child: Text(claim.note)),
          if (claim.state == 'submitted')
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: Key('travel-withdraw-${claim.id}'),
                onPressed: () => _withdraw(claim),
                child: Text(sv ? 'Ta tillbaka' : 'Withdraw'),
              ),
            ),
        ],
      ),
    );
  }
}
