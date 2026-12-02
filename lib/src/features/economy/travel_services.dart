/// Reseersättning (product owner, 2026-11-30): every user keeps a journal of
/// their own trips to trainings, matches and meetings, in travel time and/or
/// kilometres, and sends it to the club. The club's treasurer approves,
/// rejects and marks claims paid. Only the person's own account writes the
/// journal. Plan: docs/implementation/travel-reimbursement.md.
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/economy/travel_expenses.dart';

export 'package:teamzone_app/src/features/economy/travel_expenses.dart';

DateTime _day(String value) => DateTime.parse(value);
double? _km(Object? value) => value is num ? value.toDouble() : null;

String travelDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// The club's rates and whether reporting is on.
class TravelSettings {
  const TravelSettings({
    this.enabled = false,
    this.perMil = 0,
    this.perHour = 0,
    this.instructions = '',
    this.ledgerAccountId,
    this.ledgerAccountName,
    this.ledgerAccounts = const [],
  });
  factory TravelSettings.fromJson(Map<String, dynamic>? json) => json == null
      ? const TravelSettings()
      : TravelSettings(
          enabled: json['enabled'] == true,
          perMil: (json['per_mil'] as num?)?.toInt() ?? 0,
          perHour: (json['per_hour'] as num?)?.toInt() ?? 0,
          instructions: json['instructions'] as String? ?? '',
          ledgerAccountId: json['ledger_account_id'] as String?,
          ledgerAccountName: json['ledger_account_name'] as String?,
          ledgerAccounts: [
            for (final item in json['ledger_accounts'] as List? ?? const [])
              (
                id: (item as Map<String, dynamic>)['id'] as String,
                name: item['name'] as String? ?? '',
              ),
          ],
        );
  final bool enabled;

  /// The Ekonomi account paid claims are booked on; null books nothing.
  final String? ledgerAccountId, ledgerAccountName;

  /// The club's active Ekonomi accounts; only for those who change the
  /// settings.
  final List<({String id, String name})> ledgerAccounts;

  /// Kronor per mil (10 km) and per hour of travel.
  final int perMil, perHour;
  final String instructions;

  int amount(int minutes, double km) =>
      (km * perMil / 10 + minutes * perHour / 60).round();
}

/// The saved standard trip, one way.
class TravelDefaults {
  const TravelDefaults({this.minutes, this.km, this.roundTrip = true});
  factory TravelDefaults.fromJson(Map<String, dynamic> json) => TravelDefaults(
    minutes: (json['minutes'] as num?)?.toInt(),
    km: _km(json['km']),
    roundTrip: json['round_trip'] != false,
  );
  final int? minutes;
  final double? km;
  final bool roundTrip;
}

/// A place (an away ground, a hall) with the person's own trip to it.
class TravelPlace {
  const TravelPlace({required this.name, required this.trip});
  factory TravelPlace.fromJson(Map<String, dynamic> json) => TravelPlace(
    name: json['name'] as String? ?? '',
    trip: TravelDefaults.fromJson(json),
  );
  final String name;
  final TravelDefaults trip;
}

class TravelTrip {
  const TravelTrip({
    required this.id,
    required this.tripOn,
    required this.purpose,
    required this.revision,
    this.eventId,
    this.eventType,
    this.minutes,
    this.km,
    this.roundTrip = true,
    this.note = '',
    this.claimId,
  });
  factory TravelTrip.fromJson(Map<String, dynamic> json) => TravelTrip(
    id: json['id'] as String,
    tripOn: _day(json['trip_on'] as String),
    purpose: json['purpose'] as String? ?? '',
    revision: (json['revision'] as num).toInt(),
    eventId: json['event_id'] as String?,
    eventType: json['event_type'] as String?,
    minutes: (json['minutes'] as num?)?.toInt(),
    km: _km(json['km']),
    roundTrip: json['round_trip'] != false,
    note: json['note'] as String? ?? '',
    claimId: json['claim_id'] as String?,
  );
  final String id, purpose, note;
  final DateTime tripOn;
  final int revision;
  final String? eventId, eventType, claimId;

  /// One way.
  final int? minutes;
  final double? km;
  final bool roundTrip;

  int get _times => roundTrip ? 2 : 1;
  int get totalMinutes => (minutes ?? 0) * _times;
  double get totalKm => (km ?? 0) * _times;
}

class TravelClaim {
  const TravelClaim({
    required this.id,
    required this.name,
    required this.firstDay,
    required this.lastDay,
    required this.tripCount,
    required this.totalMinutes,
    required this.totalKm,
    required this.amount,
    required this.state,
    required this.submittedAt,
    this.personId,
    this.perMil = 0,
    this.perHour = 0,
    this.note = '',
    this.rejectReason,
    this.decidedAt,
    this.paidAt,
    this.trips = const [],
    this.expenseCount = 0,
    this.expenseAmount = 0,
    this.expenses = const [],
    this.ledgerState,
  });
  factory TravelClaim.fromJson(Map<String, dynamic> json) => TravelClaim(
    id: json['id'] as String,
    personId: json['person_id'] as String?,
    name: json['name'] as String? ?? '',
    firstDay: _day(json['first_day'] as String),
    lastDay: _day(json['last_day'] as String),
    tripCount: (json['trip_count'] as num).toInt(),
    totalMinutes: (json['total_minutes'] as num?)?.toInt() ?? 0,
    totalKm: _km(json['total_km']) ?? 0,
    perMil: (json['per_mil'] as num?)?.toInt() ?? 0,
    perHour: (json['per_hour'] as num?)?.toInt() ?? 0,
    amount: (json['amount'] as num).toInt(),
    note: json['note'] as String? ?? '',
    state: json['state'] as String,
    submittedAt: DateTime.parse(json['submitted_at'] as String),
    decidedAt: DateTime.tryParse(json['decided_at'] as String? ?? ''),
    paidAt: DateTime.tryParse(json['paid_at'] as String? ?? ''),
    rejectReason: json['reject_reason'] as String?,
    ledgerState: json['ledger_state'] as String?,
    trips: [
      for (final item in json['trips'] as List? ?? const [])
        TravelTrip.fromJson(item as Map<String, dynamic>),
    ],
    expenseCount: (json['expense_count'] as num?)?.toInt() ?? 0,
    expenseAmount: (json['expense_amount'] as num?)?.toDouble() ?? 0,
    expenses: [
      for (final item in json['expenses'] as List? ?? const [])
        TravelExpense.fromJson(item as Map<String, dynamic>),
    ],
  );
  final String id, name, note, state;
  final String? personId, rejectReason;
  final DateTime firstDay, lastDay, submittedAt;
  final DateTime? decidedAt, paidAt;

  /// [amount] is the trips' part, in whole kronor.
  final int tripCount, totalMinutes, amount, perMil, perHour;
  final double totalKm;
  final List<TravelTrip> trips;
  final int expenseCount;
  final double expenseAmount;
  final List<TravelExpense> expenses;

  /// Trips and expenses together.
  double get total => amount + expenseAmount;

  /// The claim's entry in Ekonomi: pending, posted, …; null when not booked.
  final String? ledgerState;
}

/// An activity a trip can be logged for.
class TravelSuggestion {
  const TravelSuggestion({
    required this.eventId,
    required this.title,
    required this.eventType,
    required this.startsAt,
    this.teamName = '',
    this.attended = false,
    this.place = '',
    this.placeTrip,
  });
  factory TravelSuggestion.fromJson(Map<String, dynamic> json) =>
      TravelSuggestion(
        eventId: json['event_id'] as String,
        title: json['title'] as String? ?? '',
        eventType: json['event_type'] as String? ?? 'activity',
        startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
        teamName: json['team_name'] as String? ?? '',
        attended: json['attended'] == true,
        place: json['place'] as String? ?? '',
        placeTrip: json['place_trip'] is Map<String, dynamic>
            ? TravelDefaults.fromJson(
                json['place_trip'] as Map<String, dynamic>,
              )
            : null,
      );
  final String eventId, title, eventType, teamName;

  /// The activity's place in the calendar, empty when it has none.
  final String place;

  /// The person's saved trip to [place], used instead of the standard trip.
  final TravelDefaults? placeTrip;
  final DateTime startsAt;

  /// Marked present (or late, partly) in the activity's attendance.
  final bool attended;
}

class MyTravel {
  const MyTravel({
    required this.personId,
    required this.name,
    this.settings = const TravelSettings(),
    this.canDecide = false,
    this.canEdit = true,
    this.defaults,
    this.trips = const [],
    this.claims = const [],
    this.suggestions = const [],
    this.expenses = const [],
    this.places = const [],
  });
  factory MyTravel.fromJson(Map<String, dynamic> json) => MyTravel(
    personId: json['person_id'] as String,
    name: json['name'] as String? ?? '',
    settings: TravelSettings.fromJson(
      json['settings'] as Map<String, dynamic>?,
    ),
    canDecide: json['can_decide'] == true,
    canEdit: json['can_edit'] != false,
    defaults: json['defaults'] is Map<String, dynamic>
        ? TravelDefaults.fromJson(json['defaults'] as Map<String, dynamic>)
        : null,
    trips: [
      for (final item in json['trips'] as List? ?? const [])
        TravelTrip.fromJson(item as Map<String, dynamic>),
    ],
    claims: [
      for (final item in json['claims'] as List? ?? const [])
        TravelClaim.fromJson(item as Map<String, dynamic>),
    ],
    suggestions: [
      for (final item in json['suggestions'] as List? ?? const [])
        TravelSuggestion.fromJson(item as Map<String, dynamic>),
    ],
    expenses: [
      for (final item in json['expenses'] as List? ?? const [])
        TravelExpense.fromJson(item as Map<String, dynamic>),
    ],
    places: [
      for (final item in json['places'] as List? ?? const [])
        TravelPlace.fromJson(item as Map<String, dynamic>),
    ],
  );
  final String personId, name;
  final TravelSettings settings;
  final bool canDecide;

  /// False after the package Styrelse & ekonomi has ended.
  final bool canEdit;
  final TravelDefaults? defaults;

  /// Not yet sent, newest first.
  final List<TravelTrip> trips;
  final List<TravelClaim> claims;
  final List<TravelSuggestion> suggestions;

  /// Not yet sent, newest first.
  final List<TravelExpense> expenses;

  /// Saved trips per place, by name.
  final List<TravelPlace> places;
}

/// The club's claims for the treasurer.
class TravelClaims {
  const TravelClaims({
    this.settings = const TravelSettings(),
    this.canManageSettings = false,
    this.ownPersonIds = const {},
    this.counts = const {},
    this.claims = const [],
  });
  factory TravelClaims.fromJson(Map<String, dynamic> json) => TravelClaims(
    settings: TravelSettings.fromJson(
      json['settings'] as Map<String, dynamic>?,
    ),
    canManageSettings: json['can_manage_settings'] == true,
    ownPersonIds: {
      for (final item in json['own_person_ids'] as List? ?? const [])
        item as String,
    },
    counts: {
      for (final entry
          in (json['counts'] as Map<String, dynamic>? ?? const {}).entries)
        entry.key: (entry.value as num).toInt(),
    },
    claims: [
      for (final item in json['claims'] as List? ?? const [])
        TravelClaim.fromJson(item as Map<String, dynamic>),
    ],
  );
  final TravelSettings settings;
  final bool canManageSettings;

  /// The signed-in account's own people; their claims are not decided here.
  final Set<String> ownPersonIds;
  final Map<String, int> counts;
  final List<TravelClaim> claims;
}

/// What is saved of a trip. The id is chosen here, so a save sent again does
/// not make a second trip.
class TravelTripDraft {
  const TravelTripDraft({
    required this.id,
    required this.tripOn,
    required this.purpose,
    this.eventId,
    this.minutes,
    this.km,
    this.roundTrip = true,
    this.note = '',
  });
  final String id, purpose, note;
  final DateTime tripOn;
  final String? eventId;
  final int? minutes;
  final double? km;
  final bool roundTrip;
}

class TravelException implements Exception {
  const TravelException(this.code);
  final String code;

  static const conflict = 'stale_revision';
  static const codes = [
    conflict,
    'event_already_logged',
    'invalid_event',
    'invalid_distance',
    'invalid_date',
    'invalid_text',
    'invalid_trips',
    'invalid_amount',
    'invalid_place',
    'too_many_places',
    'receipt_missing',
    'upload_missing',
    'invalid_file',
    'trip_locked',
    'travel_off',
    'claim_decided',
    'own_claim',
    'invalid_account',
    'no_person',
    'package_missing',
    'package_read_only',
    'not_found',
  ];

  String message(bool swedish) => switch (code) {
    conflict =>
      swedish
          ? 'Resan har ändrats i en annan flik eller enhet. Ladda om och försök igen.'
          : 'The trip was changed elsewhere. Reload and try again.',
    'event_already_logged' =>
      swedish
          ? 'Du har redan en resa för den aktiviteten.'
          : 'You already have a trip for that activity.',
    'invalid_event' =>
      swedish
          ? 'Aktiviteten finns inte längre eller syns inte för dig.'
          : 'The activity is gone or not visible to you.',
    'invalid_distance' =>
      swedish
          ? 'Ange restid (1–1440 min) eller sträcka (0,1–5000 km).'
          : 'Enter travel time (1–1440 min) or distance (0.1–5000 km).',
    'invalid_date' =>
      swedish
          ? 'Datumet får vara högst drygt ett år tillbaka.'
          : 'The date can be at most about a year back.',
    'invalid_text' =>
      swedish
          ? 'Skriv vad resan gällde (högst 160 tecken).'
          : 'Say what the trip was for (at most 160 characters).',
    'invalid_trips' =>
      swedish
          ? 'Någon av resorna är redan skickad eller borttagen. Ladda om.'
          : 'One of the trips is already sent or deleted. Reload.',
    'invalid_place' =>
      swedish
          ? 'Platsens namn ska vara 1–160 tecken.'
          : 'The place name must be 1–160 characters.',
    'too_many_places' =>
      swedish
          ? 'Du kan spara högst 200 platser. Ta bort någon först.'
          : 'You can save at most 200 places. Delete one first.',
    'invalid_amount' =>
      swedish
          ? 'Ange beloppet i kronor, högst 50 000 och högst två decimaler.'
          : 'Enter the amount in kronor, at most 50,000 and two decimals.',
    'receipt_missing' =>
      swedish
          ? 'Ett utlägg skickas med kvitto. Lägg till en bild eller PDF av kvittot.'
          : 'An expense is sent with its receipt. Add a photo or PDF of it.',
    'upload_missing' || 'invalid_file' =>
      swedish
          ? 'Kvittot kunde inte laddas upp. Bild eller PDF, högst 10 MB.'
          : 'The receipt could not be uploaded. Image or PDF, at most 10 MB.',
    'trip_locked' =>
      swedish
          ? 'Det är skickat till klubben. Ta tillbaka inskicket för att ändra.'
          : 'It has been sent to the club. Withdraw the claim to change it.',
    'travel_off' =>
      swedish
          ? 'Klubben har inte slagit på reseersättning ännu.'
          : 'The club has not turned on travel reimbursement yet.',
    'claim_decided' =>
      swedish
          ? 'Klubben har redan behandlat inskicket.'
          : 'The club has already handled the claim.',
    'invalid_account' =>
      swedish
          ? 'Kontot finns inte längre i Ekonomi. Välj ett annat.'
          : 'The account is no longer in Ekonomi. Pick another.',
    'own_claim' =>
      swedish
          ? 'Ditt eget inskick godkänns av någon annan i klubben.'
          : 'Someone else in the club approves your own claim.',
    'package_missing' =>
      swedish
          ? 'Reseersättning ingår i paketet Styrelse & ekonomi, som klubben inte har.'
          : 'Travel reimbursement is part of the Board & economy package, which the club does not have.',
    'package_read_only' =>
      swedish
          ? 'Paketet Styrelse & ekonomi har gått ut. Resorna kan läsas men inte ändras.'
          : 'The Board & economy package has ended. Trips can be read, not changed.',
    'no_person' =>
      swedish
          ? 'Ditt konto är inte kopplat till en person i den här klubben.'
          : 'Your account is not linked to a person in this club.',
    _ =>
      swedish
          ? 'Reseersättningar visas för klubbens kassör och administratörer.'
          : 'Travel claims show for the club\'s treasurer and administrators.',
  };
}

abstract interface class TravelServices {
  Future<MyTravel> mine(String clubId);
  Future<int> saveTrip(
    String clubId,
    TravelTripDraft draft,
    int? expectedRevision,
  );
  Future<void> deleteTrip(String tripId, int expectedRevision);
  Future<void> saveDefaults(
    String clubId, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  });
  Future<TravelClaim> submit(
    String clubId,
    String claimId,
    List<String> tripIds,
    String note, {
    List<String> expenseIds = const [],
  });
  Future<int> saveExpense(
    String clubId,
    TravelExpenseDraft draft,
    int? expectedRevision,
  );
  Future<void> deleteExpense(String expenseId, int expectedRevision);

  /// Saves the person's trip to [place]; null for both forgets it.
  Future<void> savePlace(
    String clubId,
    String place, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  });

  /// Replaces the expense's receipt. [receiptId] is chosen by the caller, so
  /// an upload sent again does not make a second one.
  Future<void> uploadReceipt(
    String expenseId, {
    required String receiptId,
    required String mimeType,
    required Uint8List bytes,
  });

  /// A short-lived link to the receipt.
  Future<String> receiptLink(TravelReceipt receipt);
  Future<void> withdraw(String claimId);
  Future<TravelClaims> claims(String clubId, {String? state});
  Future<int> decide(
    String clubId,
    List<String> claimIds, {
    required bool approve,
    String? reason,
  });
  Future<int> markPaid(String clubId, List<String> claimIds);
  Future<void> saveSettings(String clubId, TravelSettings settings);
}

class UnconfiguredTravelServices implements TravelServices {
  const UnconfiguredTravelServices();
  Future<T> _error<T>() =>
      Future.error(StateError('Supabase is not configured.'));
  @override
  Future<MyTravel> mine(String clubId) => _error();
  @override
  Future<int> saveTrip(String c, TravelTripDraft d, int? r) => _error();
  @override
  Future<void> deleteTrip(String t, int r) => _error();
  @override
  Future<void> saveDefaults(
    String c, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) => _error();
  @override
  Future<void> savePlace(
    String c,
    String p, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) => _error();
  @override
  Future<TravelClaim> submit(
    String c,
    String i,
    List<String> t,
    String n, {
    List<String> expenseIds = const [],
  }) => _error();
  @override
  Future<int> saveExpense(String c, TravelExpenseDraft d, int? r) => _error();
  @override
  Future<void> deleteExpense(String e, int r) => _error();
  @override
  Future<void> uploadReceipt(
    String e, {
    required String receiptId,
    required String mimeType,
    required Uint8List bytes,
  }) => _error();
  @override
  Future<String> receiptLink(TravelReceipt receipt) => _error();
  @override
  Future<void> withdraw(String claimId) => _error();
  @override
  Future<TravelClaims> claims(String clubId, {String? state}) => _error();
  @override
  Future<int> decide(
    String c,
    List<String> i, {
    required bool approve,
    String? reason,
  }) => _error();
  @override
  Future<int> markPaid(String c, List<String> i) => _error();
  @override
  Future<void> saveSettings(String c, TravelSettings s) => _error();
}

class SupabaseTravelServices implements TravelServices {
  SupabaseTravelServices(this._client);
  final SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client
          .schema('api')
          .rpc<Object?>(name, params: params)
          .timeout(const Duration(seconds: 15));
    } on PostgrestException catch (error) {
      final code = TravelException.codes
          .where(error.message.contains)
          .firstOrNull;
      if (code != null) throw TravelException(code);
      rethrow;
    }
  }

  Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid travel answer.');
    }
    return value;
  }

  @override
  Future<MyTravel> mine(String clubId) async => MyTravel.fromJson(
    _map(await _rpc('get_my_travel', {'target_club_id': clubId})),
  );

  @override
  Future<int> saveTrip(
    String clubId,
    TravelTripDraft draft,
    int? expectedRevision,
  ) async {
    final value = _map(
      await _rpc('save_my_trip', {
        'target_club_id': clubId,
        'target_trip_id': draft.id,
        'expected_revision': expectedRevision,
        'new_event_id': draft.eventId,
        'new_trip_on': travelDay(draft.tripOn),
        'new_purpose': draft.purpose,
        'new_minutes': draft.minutes,
        'new_km': draft.km,
        'new_round_trip': draft.roundTrip,
        'new_note': draft.note,
      }),
    );
    return (value['revision'] as num).toInt();
  }

  @override
  Future<void> deleteTrip(String tripId, int expectedRevision) async => _rpc(
    'delete_my_trip',
    {'target_trip_id': tripId, 'expected_revision': expectedRevision},
  );

  @override
  Future<void> saveDefaults(
    String clubId, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async => _rpc('save_my_travel_defaults', {
    'target_club_id': clubId,
    'new_minutes': minutes,
    'new_km': km,
    'new_round_trip': roundTrip,
  });

  @override
  Future<void> savePlace(
    String clubId,
    String place, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async => _rpc('save_my_travel_place', {
    'target_club_id': clubId,
    'new_place_name': place,
    'new_minutes': minutes,
    'new_km': km,
    'new_round_trip': roundTrip,
  });

  @override
  Future<TravelClaim> submit(
    String clubId,
    String claimId,
    List<String> tripIds,
    String note, {
    List<String> expenseIds = const [],
  }) async => TravelClaim.fromJson(
    _map(
      await _rpc('submit_my_travel_claim', {
        'target_club_id': clubId,
        'target_claim_id': claimId,
        'trip_ids': tripIds,
        'expense_ids': expenseIds,
        'new_note': note,
      }),
    ),
  );

  static const _receipts = 'travel-receipts';

  /// Objects whose rows are gone; a leftover object is only storage.
  Future<void> _removeObjects(Object? keys) async {
    final list = [
      for (final key in keys as List? ?? const [])
        if (key is String) key,
    ];
    if (list.isEmpty) return;
    try {
      await _client.storage.from(_receipts).remove(list);
    } catch (_) {
      // Left for a later cleanup.
    }
  }

  @override
  Future<int> saveExpense(
    String clubId,
    TravelExpenseDraft draft,
    int? expectedRevision,
  ) async {
    final value = _map(
      await _rpc('save_my_expense', {
        'target_club_id': clubId,
        'target_expense_id': draft.id,
        'expected_revision': expectedRevision,
        'new_spent_on': travelDay(draft.spentOn),
        'new_kind': draft.kind,
        'new_description': draft.description,
        'new_amount': draft.amount,
        'new_note': draft.note,
      }),
    );
    return (value['revision'] as num).toInt();
  }

  @override
  Future<void> deleteExpense(String expenseId, int expectedRevision) async {
    final value = _map(
      await _rpc('delete_my_expense', {
        'target_expense_id': expenseId,
        'expected_revision': expectedRevision,
      }),
    );
    await _removeObjects(value['object_keys']);
  }

  @override
  Future<void> uploadReceipt(
    String expenseId, {
    required String receiptId,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final staged = _map(
      await _rpc('stage_my_receipt', {
        'target_expense_id': expenseId,
        'target_receipt_id': receiptId,
        'new_mime_type': mimeType,
        'new_size': bytes.length,
      }),
    );
    if (staged['state'] == 'staged') {
      try {
        await _client.storage
            .from(_receipts)
            .uploadBinary(
              staged['object_key'] as String,
              bytes,
              fileOptions: FileOptions(contentType: mimeType, upsert: false),
            );
      } on StorageException catch (error) {
        // An earlier attempt may have uploaded it; finalize checks the size.
        if (error.statusCode != '409' && error.statusCode != '400') rethrow;
      }
    }
    final done = _map(
      await _rpc('finalize_my_receipt', {'target_receipt_id': receiptId}),
    );
    await _removeObjects(done['object_keys']);
  }

  @override
  Future<String> receiptLink(TravelReceipt receipt) =>
      _client.storage.from(_receipts).createSignedUrl(receipt.objectKey, 300);

  @override
  Future<void> withdraw(String claimId) async =>
      _rpc('withdraw_my_travel_claim', {'target_claim_id': claimId});

  @override
  Future<TravelClaims> claims(String clubId, {String? state}) async =>
      TravelClaims.fromJson(
        _map(
          await _rpc('list_travel_claims', {
            'target_club_id': clubId,
            'target_state': state,
          }),
        ),
      );

  @override
  Future<int> decide(
    String clubId,
    List<String> claimIds, {
    required bool approve,
    String? reason,
  }) async =>
      ((await _rpc('decide_travel_claims', {
                'target_club_id': clubId,
                'claim_ids': claimIds,
                'approve': approve,
                'reason': reason,
              }))
              as num)
          .toInt();

  @override
  Future<int> markPaid(String clubId, List<String> claimIds) async =>
      ((await _rpc('mark_travel_claims_paid', {
                'target_club_id': clubId,
                'claim_ids': claimIds,
              }))
              as num)
          .toInt();

  @override
  Future<void> saveSettings(String clubId, TravelSettings settings) async =>
      _rpc('save_travel_settings', {
        'target_club_id': clubId,
        'new_enabled': settings.enabled,
        'new_per_mil': settings.perMil,
        'new_per_hour': settings.perHour,
        'new_instructions': settings.instructions,
        'new_ledger_account_id': settings.ledgerAccountId,
      });
}

/// The services the travel pages use, set when Supabase starts.
abstract final class TravelFeature {
  static TravelServices services = const UnconfiguredTravelServices();

  static void configure(SupabaseClient client) =>
      services = SupabaseTravelServices(client);
}

/// A new trip's or claim's id.
String newTravelId() {
  final random = Random.secure();
  final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [
    for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// The calendar day of [at], which a trip is kept by.
DateTime travelDateOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// [items] by day, each day in time order: several activities on one day are
/// one trip.
List<List<TravelSuggestion>> groupTravelDays(List<TravelSuggestion> items) {
  final days = <DateTime, List<TravelSuggestion>>{};
  for (final item in items) {
    days.putIfAbsent(travelDateOf(item.startsAt), () => []).add(item);
  }
  return [
    for (final day in days.values)
      day..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
  ];
}

/// The purpose of a day's trip: its activities, within the 160 characters a
/// trip's purpose holds.
/// The trip for one day's activities: the longest saved trip to one of
/// their places, otherwise the standard trip.
TravelDefaults? travelDayTrip(
  List<TravelSuggestion> day,
  TravelDefaults? standard,
) {
  TravelDefaults? best;
  for (final item in day) {
    final trip = item.placeTrip;
    if (trip == null) continue;
    if (best == null ||
        (trip.km ?? 0) > (best.km ?? 0) ||
        ((trip.km ?? 0) == (best.km ?? 0) &&
            (trip.minutes ?? 0) > (best.minutes ?? 0))) {
      best = trip;
    }
  }
  return best ?? standard;
}

String travelDayPurpose(List<TravelSuggestion> day) {
  final text = day.map((item) => item.title).join(', ');
  return text.length <= 160 ? text : '${text.substring(0, 159)}…';
}

/// "1 h 30 min", "45 min".
String formatTravelMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

/// "12,3 km" in Swedish, "12.3 km" in English.
String formatTravelKm(double km, bool swedish) {
  final text = km == km.roundToDouble()
      ? km.toStringAsFixed(0)
      : km.toStringAsFixed(1);
  return '${swedish ? text.replaceAll('.', ',') : text} km';
}

/// "30 min · 12 km · tur och retur".
String describeTrip(TravelTrip trip, bool swedish) => [
  if (trip.minutes != null) formatTravelMinutes(trip.minutes!),
  if (trip.km != null) formatTravelKm(trip.km!, swedish),
  trip.roundTrip
      ? (swedish ? 'tur och retur' : 'return')
      : (swedish ? 'enkel' : 'one way'),
].join(' · ');
