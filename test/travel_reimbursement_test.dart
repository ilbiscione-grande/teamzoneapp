import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/economy/economy_models.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart';
import 'package:teamzone_app/src/features/economy/travel_claims_page.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';

/// Keeps the journal as the server does.
class _FakeTravel implements TravelServices {
  TravelSettings settings = const TravelSettings(
    enabled: true,
    perMil: 25,
    perHour: 120,
  );
  TravelDefaults? defaults = const TravelDefaults(minutes: 30, km: 12);
  final trips = <TravelTrip>[];
  final sent = <List<String>>[];
  final decided = <String>[];
  var suggestions = [
    TravelSuggestion(
      eventId: 'e1',
      title: 'Träning',
      eventType: 'training',
      startsAt: DateTime(2026, 11, 28, 18),
      teamName: 'Herr A',
    ),
  ];
  List<TravelClaim> clubClaims = const [];

  @override
  Future<MyTravel> mine(String clubId) async => MyTravel(
    personId: 'me',
    name: 'Coach',
    settings: settings,
    defaults: defaults,
    trips: [...trips],
    suggestions: [
      for (final s in suggestions)
        if (!trips.any(
          (t) =>
              t.eventId == s.eventId ||
              travelDateOf(t.tripOn) == travelDateOf(s.startsAt),
        ))
          s,
    ],
  );

  @override
  Future<int> saveTrip(String c, TravelTripDraft d, int? r) async {
    trips.add(
      TravelTrip(
        id: d.id,
        tripOn: d.tripOn,
        purpose: d.purpose,
        revision: 1,
        eventId: d.eventId,
        minutes: d.minutes,
        km: d.km,
        roundTrip: d.roundTrip,
      ),
    );
    return 1;
  }

  @override
  Future<void> deleteTrip(String t, int r) async =>
      trips.removeWhere((trip) => trip.id == t);
  @override
  Future<void> savePlace(
    String c,
    String p, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async {}
  @override
  Future<void> saveDefaults(
    String c, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async =>
      defaults = TravelDefaults(minutes: minutes, km: km, roundTrip: roundTrip);
  @override
  Future<TravelClaim> submit(
    String c,
    String id,
    List<String> tripIds,
    String note, {
    List<String> expenseIds = const [],
  }) async {
    sent.add(tripIds);
    trips.removeWhere((t) => tripIds.contains(t.id));
    return TravelClaim(
      id: id,
      name: 'Coach',
      firstDay: DateTime(2026, 11, 28),
      lastDay: DateTime(2026, 11, 28),
      tripCount: tripIds.length,
      totalMinutes: 60,
      totalKm: 24,
      amount: 180,
      state: 'submitted',
      submittedAt: DateTime(2026, 11, 30),
    );
  }

  @override
  Future<int> saveExpense(String c, TravelExpenseDraft d, int? r) async => 1;
  @override
  Future<void> deleteExpense(String e, int r) async {}
  @override
  Future<void> uploadReceipt(
    String e, {
    required String receiptId,
    required String mimeType,
    required Uint8List bytes,
  }) async {}
  @override
  Future<String> receiptLink(TravelReceipt receipt) async => '';
  @override
  Future<void> withdraw(String claimId) async {}
  @override
  Future<TravelClaims> claims(String clubId, {String? state}) async =>
      TravelClaims(
        settings: settings,
        canManageSettings: true,
        ownPersonIds: const {'me'},
        claims: clubClaims,
      );
  @override
  Future<int> decide(
    String c,
    List<String> ids, {
    required bool approve,
    String? reason,
  }) async {
    decided.addAll(ids);
    return ids.length;
  }

  @override
  Future<int> markPaid(String c, List<String> ids) async => ids.length;
  @override
  Future<void> saveSettings(String c, TravelSettings s) async => settings = s;
}

TravelClaim _claim(String id, String person, String name) => TravelClaim(
  id: id,
  personId: person,
  name: name,
  firstDay: DateTime(2026, 11, 1),
  lastDay: DateTime(2026, 11, 28),
  tripCount: 8,
  totalMinutes: 480,
  totalKm: 192,
  amount: 1440,
  state: 'submitted',
  submittedAt: DateTime(2026, 11, 30),
);

void main() {
  late _FakeTravel travel;
  setUp(() => TravelFeature.services = travel = _FakeTravel());
  tearDown(() => TravelFeature.services = const UnconfiguredTravelServices());

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('sv'),
    supportedLocales: const [Locale('sv')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(home));
    await tester.pumpAndSettle();
  }

  test('a return trip counts twice and the club rates give the amount', () {
    final trip = TravelTrip(
      id: 't',
      tripOn: DateTime(2026, 11, 28),
      purpose: 'Träning',
      revision: 1,
      minutes: 30,
      km: 12.3,
    );
    expect(trip.totalMinutes, 60);
    expect(trip.totalKm, closeTo(24.6, 0.001));
    // 25 kr/mil * 2.46 mil = 61.5; 120 kr/h * 1 h = 120.
    expect(
      const TravelSettings(perMil: 25, perHour: 120).amount(60, 24.6),
      182,
    );
    expect(describeTrip(trip, true), '30 min · 12,3 km · tur och retur');
    expect(formatTravelMinutes(90), '1 h 30 min');
  });

  testWidgets('an activity is added with one tap and sent to the club', (
    tester,
  ) async {
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    expect(find.text('Träning'), findsOneWidget);
    expect(find.text('30 min · 12 km · tur och retur'), findsOneWidget);

    await tester.tap(find.byKey(const Key('travel-quick-add-e1')));
    await tester.pumpAndSettle();
    expect(travel.trips.single.eventId, 'e1');
    expect(travel.trips.single.minutes, 30);
    expect(find.byKey(const Key('travel-quick-add-e1')), findsNothing);
    expect(find.text('1 resa · 1 h · 24 km'), findsOneWidget);

    await tester.tap(find.byKey(const Key('travel-submit')));
    await tester.pumpAndSettle();
    // 2.4 mil * 25 = 60 kr; 1 h * 120 = 120 kr.
    expect(
      tester.widget<Text>(find.byKey(const Key('travel-submit-total'))).data,
      '1 resa · 1 h · 24 km · 180 kr',
    );
    await tester.tap(find.byKey(const Key('travel-submit-send')));
    await tester.pumpAndSettle();
    expect(travel.sent.single, hasLength(1));
    expect(find.text('Skickat till klubben.'), findsOneWidget);
  });

  testWidgets('every attended activity is added at once', (tester) async {
    travel.suggestions = [
      TravelSuggestion(
        eventId: 'e1',
        title: 'Träning',
        eventType: 'training',
        startsAt: DateTime(2026, 11, 28, 18),
        attended: true,
      ),
      TravelSuggestion(
        eventId: 'e2',
        title: 'Match',
        eventType: 'match',
        startsAt: DateTime(2026, 11, 26, 13),
        attended: true,
      ),
      TravelSuggestion(
        eventId: 'e3',
        title: 'Möte',
        eventType: 'meeting',
        startsAt: DateTime(2026, 11, 25, 19),
      ),
    ];
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    expect(find.textContaining('Närvarande'), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('travel-add-attended')));
    await tester.pumpAndSettle();
    expect(travel.trips.map((t) => t.eventId), ['e1', 'e2']);
    expect(find.byKey(const Key('travel-add-attended')), findsNothing);
    expect(find.byKey(const Key('travel-suggestion-e3')), findsOneWidget);
  });

  testWidgets('several activities on one day are one trip', (tester) async {
    TravelSuggestion at(String id, String title, int hour, {bool att = true}) =>
        TravelSuggestion(
          eventId: id,
          title: title,
          eventType: 'meeting',
          startsAt: DateTime(2026, 11, 27, hour),
          attended: att,
        );
    travel.suggestions = [
      at('m2', 'Styrelsemöte', 20),
      at('t1', 'Träning', 18),
      at('m1', 'Ledarmöte', 10, att: false),
    ];
    await pump(tester, const MyTravelPage(clubId: 'c1'));

    // One tap on the day: one trip that names the whole day.
    await tester.tap(find.byKey(const Key('travel-quick-add-t1')));
    await tester.pumpAndSettle();
    expect(travel.trips.single.eventId, 'm1');
    expect(travel.trips.single.purpose, 'Ledarmöte, Träning, Styrelsemöte');
    expect(find.byKey(const Key('travel-suggestion-m2')), findsNothing);
  });

  testWidgets('the attended ones are added as one trip per day', (
    tester,
  ) async {
    TravelSuggestion at(String id, String title, int day, int hour) =>
        TravelSuggestion(
          eventId: id,
          title: title,
          eventType: 'training',
          startsAt: DateTime(2026, 11, day, hour),
          attended: true,
        );
    travel.suggestions = [
      at('b', 'Match', 29, 13),
      at('a2', 'Möte', 27, 20),
      at('a1', 'Träning', 27, 18),
    ];
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    await tester.tap(find.byKey(const Key('travel-add-attended')));
    await tester.pumpAndSettle();
    expect(travel.trips.map((t) => (t.eventId, t.purpose)), [
      ('b', 'Match'),
      ('a1', 'Träning, Möte'),
    ]);
  });

  testWidgets('without the club turned on, trips are kept but not sent', (
    tester,
  ) async {
    travel.settings = const TravelSettings();
    travel.trips.add(
      TravelTrip(
        id: 't1',
        tripOn: DateTime(2026, 11, 20),
        purpose: 'Möte',
        revision: 1,
        km: 8,
      ),
    );
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    expect(
      find.textContaining('har inte slagit på reseersättning'),
      findsOneWidget,
    );
    final send = tester.widget<FilledButton>(
      find.byKey(const Key('travel-submit')),
    );
    expect(send.onPressed, isNull);
  });

  testWidgets('paid claims are booked on the account the club picks', (
    tester,
  ) async {
    travel.settings = const TravelSettings(
      enabled: true,
      perMil: 25,
      ledgerAccounts: [(id: 'a1', name: 'Kassa'), (id: 'a2', name: 'Lag A')],
    );
    travel.clubClaims = [
      TravelClaim(
        id: 'k1',
        personId: 'p1',
        name: 'Anna',
        firstDay: DateTime(2026, 11, 1),
        lastDay: DateTime(2026, 11, 28),
        tripCount: 1,
        totalMinutes: 60,
        totalKm: 24,
        amount: 180,
        state: 'paid',
        submittedAt: DateTime(2026, 11, 30),
        ledgerState: 'pending',
      ),
    ];
    await pump(tester, const TravelClaimsPage(clubId: 'c1'));
    expect(find.textContaining('bokförs inte i Ekonomi'), findsOneWidget);
    expect(
      find.textContaining('väntar på bokföring i Ekonomi'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('travel-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-settings-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kassa').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-settings-save')));
    await tester.pumpAndSettle();
    expect(travel.settings.ledgerAccountId, 'a1');
    expect(travel.settings.perMil, 25);
  });

  test('an Ekonomi entry carries what it is for', () {
    final entry = EconomyEntry.fromJson({
      'id': 'e1',
      'account_id': 'a1',
      'amount_minor': 22550,
      'direction': 'outflow',
      'category': 'travel_reimbursement',
      'state': 'pending',
      'risk_level': 'regular',
      'reason': 'Reseersättning: Anna, 2026-11-27',
      'source_kind': 'travel',
    });
    expect(
      [entry.reason, entry.sourceKind],
      ['Reseersättning: Anna, 2026-11-27', 'travel'],
    );
    final old = EconomyEntry.fromJson({
      'id': 'e2',
      'account_id': 'a1',
      'amount_minor': 100,
      'direction': 'inflow',
      'category': 'manual_entry',
      'state': 'posted',
      'risk_level': 'regular',
    });
    expect([old.reason, old.sourceKind], ['', 'manual']);
  });

  testWidgets('the treasurer approves others\' claims, never their own', (
    tester,
  ) async {
    travel.clubClaims = [
      _claim('k1', 'p1', 'Anna'),
      _claim('k2', 'me', 'Kassör'),
    ];
    await pump(tester, const TravelClaimsPage(clubId: 'c1'));
    expect(find.textContaining('Anna'), findsOneWidget);
    expect(find.byKey(const Key('travel-club-pick-k2')), findsNothing);
    expect(find.textContaining('ditt eget'), findsOneWidget);

    await tester.tap(find.byKey(const Key('travel-club-pick-k1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('travel-approve')));
    await tester.pumpAndSettle();
    expect(travel.decided, ['k1']);
  });
}
