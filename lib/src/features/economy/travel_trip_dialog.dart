import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';

double? _parseKm(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.').replaceAll(' ', ''));
int? _parseMinutes(String text) => int.tryParse(text.trim());
String _kmText(double? km) => km == null
    ? ''
    : (km == km.roundToDouble() ? km.toStringAsFixed(0) : '$km').replaceAll(
        '.',
        ',',
      );

/// Travel time and distance, one way, and whether it is a return trip.
class _DistanceFields extends StatelessWidget {
  const _DistanceFields({
    required this.minutes,
    required this.km,
    required this.roundTrip,
    required this.onRoundTrip,
    required this.swedish,
  });
  final TextEditingController minutes, km;
  final bool roundTrip, swedish;
  final ValueChanged<bool> onRoundTrip;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('travel-minutes'),
              controller: minutes,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: swedish ? 'Restid, enkel väg' : 'Time, one way',
                suffixText: 'min',
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              key: const Key('travel-km'),
              controller: km,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: swedish ? 'Sträcka, enkel väg' : 'Distance, one way',
                suffixText: 'km',
              ),
            ),
          ),
        ],
      ),
      SwitchListTile(
        key: const Key('travel-round-trip'),
        contentPadding: EdgeInsets.zero,
        title: Text(swedish ? 'Tur och retur' : 'Return trip'),
        subtitle: Text(swedish ? 'Räknas dubbelt.' : 'Counted twice.'),
        value: roundTrip,
        onChanged: onRoundTrip,
      ),
    ],
  );
}

/// Adds or changes one of the user's own trips. Returns true when saved or
/// deleted.
class TravelTripDialog extends StatefulWidget {
  const TravelTripDialog({
    super.key,
    required this.clubId,
    required this.swedish,
    this.trip,
    this.suggestion,
    this.defaults,
  });
  final String clubId;
  final bool swedish;

  /// The trip to change; null for a new one.
  final TravelTrip? trip;

  /// The activity a new trip is for.
  final TravelSuggestion? suggestion;
  final TravelDefaults? defaults;

  static Future<bool> open(
    BuildContext context, {
    required String clubId,
    required bool swedish,
    TravelTrip? trip,
    TravelSuggestion? suggestion,
    TravelDefaults? defaults,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => TravelTripDialog(
          clubId: clubId,
          swedish: swedish,
          trip: trip,
          suggestion: suggestion,
          defaults: defaults,
        ),
      ) ??
      false;

  @override
  State<TravelTripDialog> createState() => _TravelTripDialogState();
}

class _TravelTripDialogState extends State<TravelTripDialog> {
  late final String _id = widget.trip?.id ?? newTravelId();
  late DateTime _day =
      widget.trip?.tripOn ?? widget.suggestion?.startsAt ?? DateTime.now();
  late final _purpose = TextEditingController(
    text: widget.trip?.purpose ?? widget.suggestion?.title ?? '',
  );

  /// The saved trip to the activity's place, else the standard trip.
  late final TravelDefaults? _start =
      widget.suggestion?.placeTrip ?? widget.defaults;
  late final _minutes = TextEditingController(
    text: '${widget.trip?.minutes ?? _start?.minutes ?? ''}',
  );
  late final _km = TextEditingController(
    text: _kmText(widget.trip?.km ?? _start?.km),
  );
  late final _note = TextEditingController(text: widget.trip?.note ?? '');
  late bool _roundTrip = widget.trip?.roundTrip ?? _start?.roundTrip ?? true;

  /// The activity's place, when a new trip is made for one that has it.
  late final String _place = widget.trip == null
      ? widget.suggestion?.place ?? ''
      : '';

  /// Saves the trip for the place too; on when none is saved for it yet.
  late bool _rememberPlace = widget.suggestion?.placeTrip == null;
  bool _busy = false;
  String? _error;

  /// The revision once this dialog saved a new trip, so a second save
  /// updates it.
  int? _savedRevision;

  @override
  void dispose() {
    _purpose.dispose();
    _minutes.dispose();
    _km.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: now.subtract(const Duration(days: 400)),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } on TravelException catch (error) {
      if (mounted) setState(() => _error = error.message(widget.swedish));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = widget.swedish
              ? 'Det gick inte att spara. Försök igen.'
              : 'Could not save. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final minutes = _parseMinutes(_minutes.text);
    final km = _parseKm(_km.text);
    if (minutes == null && km == null) {
      setState(
        () => _error = const TravelException(
          'invalid_distance',
        ).message(widget.swedish),
      );
      return;
    }
    await _run(() async {
      _savedRevision = await TravelFeature.services.saveTrip(
        widget.clubId,
        TravelTripDraft(
          id: _id,
          tripOn: _day,
          purpose: _purpose.text.trim(),
          eventId: widget.trip?.eventId ?? widget.suggestion?.eventId,
          minutes: minutes,
          km: km,
          roundTrip: _roundTrip,
          note: _note.text.trim(),
        ),
        _savedRevision ?? widget.trip?.revision,
      );
      if (_place.isNotEmpty && _rememberPlace) {
        await TravelFeature.services.savePlace(
          widget.clubId,
          _place,
          minutes: minutes,
          km: km,
          roundTrip: _roundTrip,
        );
      }
    });
  }

  Future<void> _delete() async {
    final trip = widget.trip!;
    await _run(() => TravelFeature.services.deleteTrip(trip.id, trip.revision));
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    final material = MaterialLocalizations.of(context);
    final locked = widget.trip?.claimId != null;
    return AlertDialog(
      title: Text(
        widget.trip == null
            ? (sv ? 'Ny resa' : 'New trip')
            : (sv ? 'Resa' : 'Trip'),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                key: const Key('travel-day'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(material.formatMediumDate(_day)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: locked ? null : _pickDay,
              ),
              TextField(
                key: const Key('travel-purpose'),
                controller: _purpose,
                enabled: !locked,
                maxLength: 160,
                decoration: InputDecoration(
                  labelText: sv
                      ? 'Vad gällde resan?'
                      : 'What was the trip for?',
                  hintText: sv ? 'Träning, match, möte …' : 'Training, match …',
                ),
              ),
              _DistanceFields(
                minutes: _minutes,
                km: _km,
                roundTrip: _roundTrip,
                swedish: sv,
                onRoundTrip: (value) => setState(() => _roundTrip = value),
              ),
              if (_place.isNotEmpty)
                CheckboxListTile(
                  key: const Key('travel-remember-place'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _rememberPlace,
                  onChanged: (on) =>
                      setState(() => _rememberPlace = on ?? false),
                  title: Text(
                    sv ? 'Kom ihåg för $_place' : 'Remember for $_place',
                  ),
                  subtitle: Text(
                    sv
                        ? 'Nästa aktivitet där får den här resan i stället för standardresan.'
                        : 'The next activity there gets this trip instead of the standard trip.',
                  ),
                ),
              TextField(
                key: const Key('travel-note'),
                controller: _note,
                enabled: !locked,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: sv ? 'Anteckning (valfri)' : 'Note (optional)',
                  hintText: sv
                      ? 'Till exempel samåkning'
                      : 'For example carpool',
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.trip != null && !locked)
          TextButton(
            key: const Key('travel-delete'),
            onPressed: _busy ? null : _delete,
            child: Text(sv ? 'Ta bort' : 'Delete'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        if (!locked)
          FilledButton(
            key: const Key('travel-save'),
            onPressed: _busy ? null : _save,
            child: Text(sv ? 'Spara' : 'Save'),
          ),
      ],
    );
  }
}

/// The saved standard trip, or the saved trip to [place]. Returns true when
/// saved.
class TravelDefaultsDialog extends StatefulWidget {
  const TravelDefaultsDialog({
    super.key,
    required this.clubId,
    required this.swedish,
    this.defaults,
    this.place,
  });
  final String clubId;
  final bool swedish;
  final TravelDefaults? defaults;
  final String? place;

  static Future<bool> open(
    BuildContext context, {
    required String clubId,
    required bool swedish,
    TravelDefaults? defaults,
    String? place,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => TravelDefaultsDialog(
          clubId: clubId,
          swedish: swedish,
          defaults: defaults,
          place: place,
        ),
      ) ??
      false;

  @override
  State<TravelDefaultsDialog> createState() => _TravelDefaultsDialogState();
}

class _TravelDefaultsDialogState extends State<TravelDefaultsDialog> {
  late final _minutes = TextEditingController(
    text: '${widget.defaults?.minutes ?? ''}',
  );
  late final _km = TextEditingController(text: _kmText(widget.defaults?.km));
  late bool _roundTrip = widget.defaults?.roundTrip ?? true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _minutes.dispose();
    _km.dispose();
    super.dispose();
  }

  Future<void> _save({bool forget = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final minutes = forget ? null : _parseMinutes(_minutes.text);
    final km = forget ? null : _parseKm(_km.text);
    try {
      final place = widget.place;
      if (place == null) {
        await TravelFeature.services.saveDefaults(
          widget.clubId,
          minutes: minutes,
          km: km,
          roundTrip: _roundTrip,
        );
      } else {
        await TravelFeature.services.savePlace(
          widget.clubId,
          place,
          minutes: minutes,
          km: km,
          roundTrip: _roundTrip,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on TravelException catch (error) {
      if (mounted) setState(() => _error = error.message(widget.swedish));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = widget.swedish
              ? 'Det gick inte att spara.'
              : 'Could not save.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    final place = widget.place;
    return AlertDialog(
      title: Text(place ?? (sv ? 'Standardresa' : 'Standard trip')),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              place != null
                  ? (sv
                        ? 'Din resa hit. Används i stället för standardresan för aktiviteter på platsen.'
                        : 'Your trip here. Used instead of the standard trip for activities at this place.')
                  : (sv
                        ? 'Används när du lägger till en aktivitet med ett tryck. Lämna tomt för att ta bort.'
                        : 'Used when you add an activity with one tap. Leave empty to remove.'),
            ),
            const SizedBox(height: 8),
            _DistanceFields(
              minutes: _minutes,
              km: _km,
              roundTrip: _roundTrip,
              swedish: sv,
              onRoundTrip: (value) => setState(() => _roundTrip = value),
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
        if (place != null)
          TextButton(
            key: const Key('travel-place-forget'),
            onPressed: _busy ? null : () => _save(forget: true),
            child: Text(sv ? 'Glöm platsen' : 'Forget the place'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('travel-defaults-save'),
          onPressed: _busy ? null : _save,
          child: Text(sv ? 'Spara' : 'Save'),
        ),
      ],
    );
  }
}
