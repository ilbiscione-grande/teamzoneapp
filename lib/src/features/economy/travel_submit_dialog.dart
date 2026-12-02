import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';

/// "12 resor · 6 h · 240 km".
String travelTotals(int count, int minutes, double km, bool swedish) => [
  swedish
      ? '$count ${count == 1 ? 'resa' : 'resor'}'
      : '$count ${count == 1 ? 'trip' : 'trips'}',
  if (minutes > 0) formatTravelMinutes(minutes),
  if (km > 0) formatTravelKm(km, swedish),
].join(' · ');

/// "2 resor · 1 h · 24 km · 1 utlägg", leaving out what there is none of.
String travelContents(
  int trips,
  int minutes,
  double km,
  int expenses,
  bool swedish,
) => [
  if (trips > 0) travelTotals(trips, minutes, km, swedish),
  if (expenses > 0)
    swedish
        ? '$expenses utlägg'
        : '$expenses ${expenses == 1 ? 'expense' : 'expenses'}',
].join(' · ');

String travelClaimContents(TravelClaim claim, bool swedish) => travelContents(
  claim.tripCount,
  claim.totalMinutes,
  claim.totalKm,
  claim.expenseCount,
  swedish,
);

/// "12 maj · Parkering · 45,50 kr".
String describeExpense(TravelExpense expense, MaterialLocalizations material) =>
    [
      material.formatMediumDate(expense.spentOn),
      formatTravelKronor(expense.amount),
    ].join(' · ');

/// Picks the open trips and expenses to send, all by default (expenses
/// without a receipt cannot be sent), and shows the amount.
class TravelSubmitDialog extends StatefulWidget {
  const TravelSubmitDialog({
    super.key,
    required this.clubId,
    required this.swedish,
    required this.trips,
    required this.settings,
    this.expenses = const [],
  });
  final String clubId;
  final bool swedish;
  final List<TravelTrip> trips;
  final List<TravelExpense> expenses;
  final TravelSettings settings;

  @override
  State<TravelSubmitDialog> createState() => _TravelSubmitDialogState();
}

class _TravelSubmitDialogState extends State<TravelSubmitDialog> {
  late final Set<String> _picked = {
    for (final t in widget.trips) t.id,
    for (final e in widget.expenses)
      if (e.receipt != null) e.id,
  };
  final _note = TextEditingController();
  final String _claimId = newTravelId();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await TravelFeature.services.submit(
        widget.clubId,
        _claimId,
        [
          for (final t in widget.trips)
            if (_picked.contains(t.id)) t.id,
        ],
        _note.text.trim(),
        expenseIds: [
          for (final e in widget.expenses)
            if (_picked.contains(e.id)) e.id,
        ],
      );
      if (mounted) Navigator.pop(context, true);
    } on TravelException catch (error) {
      if (mounted) setState(() => _error = error.message(widget.swedish));
    } catch (error) {
      AppErrors.caught('travel.submit', error);
      if (mounted) {
        setState(
          () => _error = widget.swedish
              ? 'Det gick inte att skicka. Försök igen.'
              : 'Could not send. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggle(String id, bool? on) =>
      setState(() => on == true ? _picked.add(id) : _picked.remove(id));

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final trips = widget.trips.where((t) => _picked.contains(t.id)).toList();
    final expenses = widget.expenses
        .where((e) => _picked.contains(e.id))
        .toList();
    final minutes = trips.fold(0, (sum, t) => sum + t.totalMinutes);
    final km = trips.fold(0.0, (sum, t) => sum + t.totalKm);
    final double total =
        widget.settings.amount(minutes, km) +
        expenses.fold(0.0, (sum, e) => sum + e.amount);
    final contents = travelContents(
      trips.length,
      minutes,
      km,
      expenses.length,
      sv,
    );
    return AlertDialog(
      title: Text(sv ? 'Skicka till klubben' : 'Send to the club'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final trip in widget.trips)
                    CheckboxListTile(
                      key: Key('travel-pick-${trip.id}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _picked.contains(trip.id),
                      onChanged: (on) => _toggle(trip.id, on),
                      title: Text(trip.purpose),
                      subtitle: Text(
                        '${material.formatMediumDate(trip.tripOn)} · ${describeTrip(trip, sv)}',
                      ),
                    ),
                  for (final expense in widget.expenses)
                    CheckboxListTile(
                      key: Key('travel-pick-${expense.id}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _picked.contains(expense.id),
                      onChanged: expense.receipt == null
                          ? null
                          : (on) => _toggle(expense.id, on),
                      secondary: Icon(travelExpenseIcon(expense.kind)),
                      title: Text(expense.description),
                      subtitle: Text(
                        [
                          describeExpense(expense, material),
                          if (expense.receipt == null)
                            sv ? 'Kvitto saknas' : 'Receipt missing',
                        ].join(' · '),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (contents.isNotEmpty) contents,
                formatTravelKronor(total),
              ].join(' · '),
              key: const Key('travel-submit-total'),
              style: theme.textTheme.titleSmall,
            ),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: sv
                    ? 'Meddelande till klubben (valfritt)'
                    : 'Message to the club (optional)',
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('travel-submit-send'),
          onPressed: _busy || _picked.isEmpty ? null : _send,
          child: Text(sv ? 'Skicka' : 'Send'),
        ),
      ],
    );
  }
}
