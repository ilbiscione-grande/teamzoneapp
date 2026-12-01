import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';
import 'package:teamzone_app/src/features/contracts/contracts_page.dart';
import 'package:teamzone_app/src/features/contracts/my_contracts_page.dart';
import 'package:teamzone_app/src/features/economy/club_packages.dart';

Contract _contract(
  String id,
  String name,
  String status, {
  String state = 'signed',
  String kind = 'player',
  bool signedFile = true,
}) => Contract(
  id: id,
  personId: 'p-$id',
  name: name,
  kind: kind,
  title: kind == 'leader' ? 'Ledaravtal' : 'Spelaravtal',
  startsOn: DateTime(2026, 1, 1),
  endsOn: DateTime(2026, 12, 31),
  compensationKr: 2000,
  compensationPeriod: 'month',
  state: state,
  status: status,
  revision: 1,
  hasSignedFile: signedFile,
);

/// Keeps contracts as the server does.
class _FakeContracts implements ContractServices {
  final saved = <ContractDraft>[];
  final templates = <ContractTemplate>[];
  var contracts = [
    _contract('c1', 'Ada', 'expiring'),
    _contract('c2', 'Bo', 'active', kind: 'leader', signedFile: false),
    _contract('c3', 'Cia', 'draft', state: 'draft'),
    _contract('c4', 'Dan', 'ended'),
  ];

  ClubContracts get _club => ClubContracts(
    canEdit: true,
    clubName: 'IF Test',
    contracts: contracts,
    templates: templates,
    people: const [
      ContractPerson(
        personId: 'p-new',
        name: 'Eva',
        roles: [(role: 'leader', teamId: 't1')],
      ),
    ],
    teams: const {'t1': 'Herr A'},
  );

  @override
  Future<ClubContracts> list(String clubId) async => _club;
  @override
  Future<Contract> get(String contractId) async {
    final draft = saved.lastWhere((d) => d.id == contractId);
    return Contract(
      id: draft.id,
      personId: draft.personId,
      name: 'Eva',
      kind: draft.kind,
      title: draft.title,
      startsOn: draft.startsOn,
      state: 'draft',
      status: 'draft',
      revision: saved.where((d) => d.id == contractId).length,
      body: draft.body,
      terms: draft.terms,
      notes: draft.notes,
      teamId: draft.teamId,
    );
  }

  @override
  Future<int> save(String c, ContractDraft d, int? r) async {
    saved.add(d);
    return saved.length;
  }

  @override
  Future<int> setState(String c, int r, String s, DateTime? o) async => r + 1;
  @override
  Future<void> delete(String c, int r) async {}
  @override
  Future<int> saveTemplate(
    String clubId, {
    required String id,
    required String kind,
    required String title,
    required String body,
    bool archived = false,
    int? expectedRevision,
  }) async {
    templates.add(
      ContractTemplate(
        id: id,
        kind: kind,
        title: title,
        body: body,
        revision: 1,
      ),
    );
    return 1;
  }

  @override
  Future<void> upload(
    String contractId, {
    required String fileId,
    required String kind,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {}
  @override
  Future<void> deleteFile(String fileId) async {}
  @override
  Future<String> fileLink(ContractFile file) async => 'https://example.test';
  @override
  Future<List<Contract>> mine(String clubId) async => [
    Contract(
      id: 'm1',
      personId: 'me',
      name: 'Ada',
      kind: 'player',
      title: 'Spelaravtal 2026',
      startsOn: DateTime(2026, 1, 1),
      state: 'signed',
      status: 'active',
      revision: 1,
      terms: 'Fri utrustning',
      files: const [
        ContractFile(
          id: 'f1',
          kind: 'signed',
          name: 'avtal.pdf',
          mimeType: 'application/pdf',
          objectKey: 'k',
        ),
      ],
    ),
  ];
}

void main() {
  late _FakeContracts services;
  setUp(() => ContractsFeature.services = services = _FakeContracts());
  tearDown(
    () => ContractsFeature.services = const UnconfiguredContractServices(),
  );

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
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(home));
    await tester.pumpAndSettle();
  }

  test('a template is filled in with the contract\'s facts', () {
    final text = fillContractTemplate(
      suggestedContractTemplates.last.body,
      club: 'IF Test',
      name: 'Eva',
      role: 'Huvudtränare',
      team: 'Herr A',
      startsOn: DateTime(2027, 1, 1),
      compensationKr: 3000,
      compensationPeriod: 'month',
    );
    expect(text, contains('mellan IF Test (föreningen) och Eva (ledaren)'));
    expect(text, contains('Ledaren är Huvudtränare för Herr A'));
    expect(text, contains('från 2027-01-01 till tills vidare'));
    expect(text, contains('3 000 kr per månad'));
    expect(text, isNot(contains('{')));
  });

  test('the contract text becomes a PDF, Swedish letters included', () async {
    final bytes = await buildContractPdf(
      club: 'IF Åby',
      title: 'Spelaravtal',
      body: 'SPELARAVTAL\n\nParter\nÅsa – spelaren “Ö”',
      kind: 'player',
    );
    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('the package is read once and remembered', () async {
    var reads = 0;
    ClubPackages.reader = (clubId) async {
      reads++;
      return PackageAccess.readOnly;
    };
    addTearDown(() {
      ClubPackages.reader = null;
      ClubPackages.clear();
    });
    expect(await ClubPackages.boardEconomy('c'), PackageAccess.readOnly);
    expect(await ClubPackages.boardEconomy('c'), PackageAccess.readOnly);
    expect(reads, 1);
    expect(ClubPackages.known('c'), PackageAccess.readOnly);
    expect(PackageAccess.parse('write').visible, isTrue);
    expect(PackageAccess.parse(null).visible, isFalse);
  });

  testWidgets('the overview shows what is current, expiring and missing', (
    tester,
  ) async {
    await pump(tester, const ContractsPage(clubId: 'club'));
    // Gällande shows active, expiring and upcoming.
    expect(find.byKey(const Key('contract-c1')), findsOneWidget);
    expect(find.byKey(const Key('contract-c2')), findsOneWidget);
    expect(find.byKey(const Key('contract-c3')), findsNothing);
    expect(find.byKey(const Key('contract-c4')), findsNothing);
    expect(find.text('Löper ut inom 60 dagar'), findsOneWidget);
    expect(find.text('Saknar signerat avtal'), findsOneWidget);

    await tester.tap(find.byKey(const Key('contracts-filter-expiring')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-c2')), findsNothing);
    expect(find.byKey(const Key('contract-c1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('contracts-filter-all')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contracts-search')), 'dan');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-c4')), findsOneWidget);
    expect(find.byKey(const Key('contract-c1')), findsNothing);
  });

  testWidgets('a contract is made from a template', (tester) async {
    await pump(tester, const ContractsPage(clubId: 'club'));
    await tester.tap(find.text('Mallar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('template-suggested')));
    await tester.pumpAndSettle();
    expect(services.templates.map((t) => t.title), [
      'Spelaravtal',
      'Ledaravtal',
    ]);

    await tester.tap(find.text('Kontrakt').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-person')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eva · Ledare').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contract-role')), 'Tränare');
    await tester.tap(find.byKey(const Key('contract-template')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ledaravtal').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-fill')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-save')));
    await tester.pumpAndSettle();

    final draft = services.saved.single;
    expect(draft.personId, 'p-new');
    expect(draft.kind, 'leader');
    expect(draft.teamId, 't1');
    expect(draft.title, 'Ledaravtal');
    expect(draft.body, contains('och Eva (ledaren)'));
    expect(draft.body, contains('Ledaren är Tränare för Herr A'));
    expect(find.text('Utkast'), findsOneWidget);
  });

  testWidgets('the person sees their own contract and its signed file', (
    tester,
  ) async {
    await pump(tester, const MyContractsPage(clubId: 'club'));
    expect(find.text('Spelaravtal 2026'), findsOneWidget);
    await tester.tap(find.text('Spelaravtal 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Fri utrustning'), findsOneWidget);
    expect(find.text('avtal.pdf'), findsOneWidget);
    expect(find.text('Signerat avtal'), findsOneWidget);
  });
}
