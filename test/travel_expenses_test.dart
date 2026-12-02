import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart';
import 'package:teamzone_app/src/features/economy/travel_claims_page.dart';
import 'package:teamzone_app/src/features/economy/travel_expense_dialog.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';

/// Keeps expenses and receipts as the server does.
class _FakeTravel implements TravelServices {
  final settings = const TravelSettings(
    enabled: true,
    perMil: 25,
    perHour: 120,
  );
  final trips = <TravelTrip>[];
  final expenses = <TravelExpense>[];
  final uploads = <(String, String, int)>[];
  final links = <String>[];
  List<String>? sentExpenses;
  List<TravelClaim> clubClaims = const [];

  @override
  Future<MyTravel> mine(String clubId) async => MyTravel(
    personId: 'me',
    name: 'Coach',
    settings: settings,
    trips: [...trips],
    expenses: [...expenses],
  );

  @override
  Future<int> saveExpense(String c, TravelExpenseDraft d, int? r) async {
    final old = expenses.where((e) => e.id == d.id).firstOrNull;
    expenses.removeWhere((e) => e.id == d.id);
    expenses.add(
      TravelExpense(
        id: d.id,
        spentOn: d.spentOn,
        kind: d.kind,
        description: d.description,
        amount: d.amount,
        revision: (old?.revision ?? 0) + 1,
        receipt: old?.receipt,
      ),
    );
    return (old?.revision ?? 0) + 1;
  }

  @override
  Future<void> uploadReceipt(
    String expenseId, {
    required String receiptId,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    uploads.add((expenseId, mimeType, bytes.length));
    final index = expenses.indexWhere((e) => e.id == expenseId);
    final e = expenses[index];
    expenses[index] = TravelExpense(
      id: e.id,
      spentOn: e.spentOn,
      kind: e.kind,
      description: e.description,
      amount: e.amount,
      revision: e.revision,
      receipt: TravelReceipt(
        id: receiptId,
        objectKey: 'c/me/${e.id}/$receiptId',
        mimeType: mimeType,
      ),
    );
  }

  @override
  Future<String> receiptLink(TravelReceipt receipt) async {
    links.add(receipt.objectKey);
    throw StateError('no browser in tests');
  }

  @override
  Future<TravelClaim> submit(
    String c,
    String id,
    List<String> tripIds,
    String note, {
    List<String> expenseIds = const [],
  }) async {
    sentExpenses = expenseIds;
    trips.removeWhere((t) => tripIds.contains(t.id));
    expenses.removeWhere((e) => expenseIds.contains(e.id));
    return _claim(id, 'me', 'Coach');
  }

  @override
  Future<TravelClaims> claims(String clubId, {String? state}) async =>
      TravelClaims(settings: settings, claims: clubClaims);

  @override
  Future<void> deleteExpense(String e, int r) async =>
      expenses.removeWhere((item) => item.id == e);
  @override
  Future<int> saveTrip(String c, TravelTripDraft d, int? r) async => 1;
  @override
  Future<void> deleteTrip(String t, int r) async {}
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
  }) async {}
  @override
  Future<void> withdraw(String claimId) async {}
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

TravelExpense _expense(String id, double amount, {bool receipt = true}) =>
    TravelExpense(
      id: id,
      spentOn: DateTime(2026, 11, 27),
      kind: 'parking',
      description: 'Parkering $id',
      amount: amount,
      revision: 1,
      receipt: receipt
          ? TravelReceipt(
              id: 'r-$id',
              objectKey: 'c/me/$id/r',
              mimeType: 'image/jpeg',
            )
          : null,
    );

TravelClaim _claim(String id, String person, String name) => TravelClaim(
  id: id,
  personId: person,
  name: name,
  firstDay: DateTime(2026, 11, 27),
  lastDay: DateTime(2026, 11, 28),
  tripCount: 1,
  totalMinutes: 60,
  totalKm: 24,
  amount: 180,
  expenseCount: 1,
  expenseAmount: 45.5,
  expenses: [_expense('x1', 45.5)],
  state: 'submitted',
  submittedAt: DateTime(2026, 11, 30),
);

void main() {
  late _FakeTravel travel;
  setUp(() => TravelFeature.services = travel = _FakeTravel());
  tearDown(() {
    TravelFeature.services = const UnconfiguredTravelServices();
    TravelExpenseDialog.pickOverride = null;
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  test('kronor are written and read with öre', () {
    expect(formatTravelKronor(45.5), '45,50 kr');
    expect(formatTravelKronor(1234), '1 234 kr');
    expect(parseTravelKronor('45,50'), 45.5);
    expect(parseTravelKronor('1 234'), 1234);
    expect(parseTravelKronor('12,345'), isNull);
    expect(parseTravelKronor('abc'), isNull);
  });

  testWidgets('an expense is added with a photo of the receipt', (
    tester,
  ) async {
    TravelExpenseDialog.pickOverride = (camera) async =>
        (name: 'kvitto.jpg', mimeType: 'image/jpeg', bytes: Uint8List(2048));
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    await tester.tap(find.byKey(const Key('travel-add-expense')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expense-amount')), '45,50');
    await tester.tap(find.byKey(const Key('expense-receipt-camera')));
    await tester.pumpAndSettle();
    expect(find.text('kvitto.jpg'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expense-save')));
    await tester.pumpAndSettle();

    final saved = travel.expenses.single;
    expect(
      [saved.kind, saved.description, saved.amount],
      ['parking', 'Parkering', 45.5],
    );
    expect(travel.uploads.single, (saved.id, 'image/jpeg', 2048));
    expect(find.byKey(Key('travel-expense-${saved.id}')), findsOneWidget);
    expect(find.textContaining('Kvitto saknas'), findsNothing);
  });

  testWidgets('a wrong amount is not saved', (tester) async {
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    await tester.tap(find.byKey(const Key('travel-add-expense')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expense-amount')), '12,345');
    await tester.tap(find.byKey(const Key('expense-save')));
    await tester.pumpAndSettle();
    expect(travel.expenses, isEmpty);
    expect(find.textContaining('högst två decimaler'), findsOneWidget);
  });

  testWidgets('expenses go with the trips; one without receipt stays', (
    tester,
  ) async {
    travel.trips.add(
      TravelTrip(
        id: 't1',
        tripOn: DateTime(2026, 11, 28),
        purpose: 'Träning',
        revision: 1,
        minutes: 30,
        km: 12,
      ),
    );
    travel.expenses.addAll([
      _expense('e1', 45.5),
      _expense('e2', 30, receipt: false),
    ]);
    await pump(tester, const MyTravelPage(clubId: 'c1'));
    expect(find.textContaining('Kvitto saknas'), findsOneWidget);

    await tester.tap(find.byKey(const Key('travel-submit')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('travel-submit-total'))).data,
      '1 resa · 1 h · 24 km · 1 utlägg · 225,50 kr',
    );
    final missing = tester.widget<CheckboxListTile>(
      find.byKey(const Key('travel-pick-e2')),
    );
    expect([missing.value, missing.onChanged], [false, null]);
    await tester.tap(find.byKey(const Key('travel-submit-send')));
    await tester.pumpAndSettle();
    expect(travel.sentExpenses, ['e1']);
    expect(travel.expenses.single.id, 'e2');
  });

  testWidgets('the claims are exported for a year as a spreadsheet or PDF', (
    tester,
  ) async {
    final original = saveExportFile;
    final saved = <String, Uint8List>{};
    saveExportFile = (name, bytes) async {
      saved[name] = bytes;
      return true;
    };
    addTearDown(() => saveExportFile = original);
    travel.clubClaims = [
      _claim('k1', 'p1', 'Anna'),
      TravelClaim(
        id: 'k2',
        name: 'Bo',
        firstDay: DateTime(2025, 3, 1),
        lastDay: DateTime(2025, 3, 1),
        tripCount: 1,
        totalMinutes: 30,
        totalKm: 10,
        amount: 50,
        state: 'submitted',
        submittedAt: DateTime(2025, 3, 2),
      ),
    ];
    await pump(tester, const TravelClaimsPage(clubId: 'c1'));
    await tester.tap(find.byKey(const Key('travel-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-export-2026')));
    await tester.pumpAndSettle();
    expect(find.text('1 rad, som listan visar nu.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-csv')));
    await tester.pumpAndSettle();

    final name = saved.keys.single;
    expect(name, startsWith('reseersattning-submitted-2026-'));
    expect(name, endsWith('.csv'));
    final csv = utf8.decode(saved[name]!);
    expect(saved[name]!.sublist(0, 3), [0xEF, 0xBB, 0xBF], reason: 'a BOM');
    expect(csv, startsWith('Namn;Status;Från;Till;'));
    expect(
      csv,
      contains(
        'Anna;Skickad;2026-11-27;2026-11-28;2026-11-30;;1;60;24,0;0;0;180;1;45,50;225,50\r\n',
      ),
    );
    expect(csv, contains('Summa;;;;;;;;;;;;;;225,50'));
    expect(csv, contains('Anna;2026-11-27;Parkering;Parkering x1;;;;45,50;ja'));
    expect(csv, isNot(contains('Bo;')));
    expect(find.text('Filen är sparad.'), findsOneWidget);

    saved.clear();
    await tester.tap(find.byKey(const Key('travel-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-export-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 rader, som listan visar nu.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-pdf')));
    await tester.pumpAndSettle();
    final pdf = saved.values.single;
    expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
  });

  testWidgets('the treasurer sees the total and opens the receipt', (
    tester,
  ) async {
    travel.clubClaims = [_claim('k1', 'p1', 'Anna')];
    await pump(tester, const TravelClaimsPage(clubId: 'c1'));
    expect(find.text('Anna · 225,50 kr'), findsOneWidget);
    expect(
      find.textContaining('1 resa · 1 h · 24 km · 1 utlägg'),
      findsOneWidget,
    );

    await tester.tap(find.text('Anna · 225,50 kr'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('travel-club-receipt-x1')));
    await tester.pumpAndSettle();
    expect(travel.links, ['c/me/x1/r']);
    expect(find.text('Kvittot kunde inte öppnas.'), findsOneWidget);
  });
}
