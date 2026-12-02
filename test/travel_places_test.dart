import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';

/// Reseersättning step 4: the saved trip per place.
class _FakeTravel implements TravelServices {
  TravelDefaults? defaults = const TravelDefaults(minutes: 30, km: 10);
  List<TravelSuggestion> suggestions = [];
  List<TravelPlace> places = [];
  final saved = <TravelTripDraft>[];
  final placeSaves = <(String, int?, double?, bool)>[];

  @override
  Future<MyTravel> mine(String clubId) async => MyTravel(
    personId: 'me',
    name: 'Coach',
    settings: const TravelSettings(enabled: true, perMil: 25),
    defaults: defaults,
    suggestions: [
      for (final s in suggestions)
        if (!saved.any((t) => t.eventId == s.eventId)) s,
    ],
    places: places,
  );

  @override
  Future<int> saveTrip(String c, TravelTripDraft d, int? r) async {
    saved.add(d);
    return 1;
  }

  @override
  Future<void> savePlace(
    String c,
    String p, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async => placeSaves.add((p, minutes, km, roundTrip));

  @override
  Future<void> saveDefaults(
    String c, {
    int? minutes,
    double? km,
    bool roundTrip = true,
  }) async {}
  @override
  Future<void> deleteTrip(String t, int r) async {}
  @override
  Future<TravelClaim> submit(
    String c,
    String id,
    List<String> tripIds,
    String note, {
    List<String> expenseIds = const [],
  }) => throw UnimplementedError();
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
  Future<String> receiptLink(TravelReceipt r) async => '';
  @override
  Future<void> withdraw(String claimId) async {}
  @override
  Future<TravelClaims> claims(String clubId, {String? state}) async =>
      const TravelClaims(settings: TravelSettings(), claims: []);
  @override
  Future<int> decide(
    String c,
    List<String> ids, {
    required bool approve,
    String? reason,
  }) async => ids.length;
  @override
  Future<int> markPaid(String c, List<String> ids) async => ids.length;
  @override
  Future<void> saveSettings(String c, TravelSettings s) async {}
}

const _vetlanda = TravelDefaults(minutes: 45, km: 38);

TravelSuggestion _activity(
  String id,
  DateTime at, {
  String place = '',
  TravelDefaults? trip,
}) => TravelSuggestion(
  eventId: id,
  title: 'Aktivitet $id',
  eventType: 'match',
  startsAt: at,
  place: place,
  placeTrip: trip,
);

void main() {
  late _FakeTravel travel;
  setUp(() => TravelFeature.services = travel = _FakeTravel());
  tearDown(() => TravelFeature.services = const UnconfiguredTravelServices());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('sv'),
        supportedLocales: [Locale('sv')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MyTravelPage(clubId: 'c1'),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('a day takes the longest saved place, else the standard trip', () {
    const near = TravelDefaults(minutes: 20, km: 12);
    const standard = TravelDefaults(minutes: 30, km: 10);
    final day = DateTime(2026, 11, 28, 10);
    expect(
      travelDayTrip([
        _activity('a', day, trip: near),
        _activity('b', day, trip: _vetlanda),
        _activity('c', day),
      ], standard),
      same(_vetlanda),
    );
    expect(travelDayTrip([_activity('c', day)], standard), same(standard));
    expect(travelDayTrip([_activity('c', day)], null), isNull);
  });

  testWidgets('one tap adds the trip to the place, not the standard trip', (
    tester,
  ) async {
    final away = DateTime(2026, 11, 28, 14);
    travel.suggestions = [
      _activity('m', away, place: 'Vetlanda IP', trip: _vetlanda),
      _activity('t', away.add(const Duration(hours: 4))),
      _activity('h', DateTime(2026, 11, 25, 18), place: 'Hemmaplan'),
    ];
    await pump(tester);
    expect(find.textContaining('Vetlanda IP'), findsOneWidget);

    await tester.tap(find.byKey(const Key('travel-quick-add-t')));
    await tester.pumpAndSettle();
    final trip = travel.saved.single;
    expect([trip.minutes, trip.km, trip.eventId], [45, 38, 'm']);

    await tester.tap(find.byKey(const Key('travel-quick-add-h')));
    await tester.pumpAndSettle();
    expect([travel.saved.last.minutes, travel.saved.last.km], [30, 10]);
  });

  testWidgets('without a standard trip a saved place still adds at once', (
    tester,
  ) async {
    travel.defaults = null;
    travel.suggestions = [
      _activity(
        'm',
        DateTime(2026, 11, 28, 14),
        place: 'Vetlanda IP',
        trip: _vetlanda,
      ),
    ];
    await pump(tester);
    await tester.tap(find.byKey(const Key('travel-quick-add-m')));
    await tester.pumpAndSettle();
    expect(travel.saved.single.km, 38);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a new trip to a place is remembered for it', (tester) async {
    travel.suggestions = [
      _activity('m', DateTime(2026, 11, 28, 14), place: 'Vetlanda IP'),
    ];
    await pump(tester);
    await tester.tap(find.byKey(const Key('travel-suggestion-m')));
    await tester.pumpAndSettle();
    expect(find.text('Kom ihåg för Vetlanda IP'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('travel-minutes')), '45');
    await tester.enterText(find.byKey(const Key('travel-km')), '38');
    await tester.tap(find.byKey(const Key('travel-save')));
    await tester.pumpAndSettle();
    expect(travel.placeSaves.single, ('Vetlanda IP', 45, 38.0, true));
    expect(travel.saved.single.km, 38);
  });

  testWidgets('a saved place fills the trip and is not saved again', (
    tester,
  ) async {
    travel.suggestions = [
      _activity(
        'm',
        DateTime(2026, 11, 28, 14),
        place: 'Vetlanda IP',
        trip: _vetlanda,
      ),
    ];
    await pump(tester);
    await tester.tap(find.byKey(const Key('travel-suggestion-m')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('travel-minutes')))
          .controller!
          .text,
      '45',
    );
    final remember = tester.widget<CheckboxListTile>(
      find.byKey(const Key('travel-remember-place')),
    );
    expect(remember.value, isFalse);
    await tester.tap(find.byKey(const Key('travel-save')));
    await tester.pumpAndSettle();
    expect(travel.placeSaves, isEmpty);
  });

  testWidgets('saved places are listed, changed and forgotten', (tester) async {
    travel.places = [const TravelPlace(name: 'Vetlanda IP', trip: _vetlanda)];
    await pump(tester);
    await tester.tap(find.byKey(const Key('travel-place-Vetlanda IP')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AlertDialog, 'Vetlanda IP'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('travel-km')), '40');
    await tester.tap(find.byKey(const Key('travel-defaults-save')));
    await tester.pumpAndSettle();
    expect(travel.placeSaves.single, ('Vetlanda IP', 45, 40.0, true));

    await tester.tap(find.byKey(const Key('travel-place-Vetlanda IP')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-place-forget')));
    await tester.pumpAndSettle();
    expect(travel.placeSaves.last, ('Vetlanda IP', null, null, true));
  });
}
