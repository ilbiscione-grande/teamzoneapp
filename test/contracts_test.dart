import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/calendar/referee_services.dart'
    show formatKronor;
import 'package:teamzone_app/src/app/product_route_contract.dart';
import 'package:teamzone_app/src/features/contracts/contract_commitments_card.dart';
import 'package:teamzone_app/src/features/contracts/contract_history.dart';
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
  bool? minor,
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
  minor: minor,
);

/// Keeps contracts as the server does.
class _FakeContracts implements ContractServices {
  ContractCommitments? sums;
  final years = <int>[];
  @override
  Future<ContractCommitments> commitments(String c, int year) async {
    years.add(year);
    final value = sums;
    if (value == null) throw const ContractException('not_found');
    return ContractCommitments(
      year: year,
      months: value.months,
      total: value.total,
      player: value.player,
      leader: value.leader,
      other: value.other,
      contracts: value.contracts,
      perMatch: value.perMatch,
    );
  }

  final saved = <ContractDraft>[];
  final templates = <ContractTemplate>[];
  var contracts = [
    _contract('c1', 'Ada', 'expiring'),
    _contract('c2', 'Bo', 'active', kind: 'leader', signedFile: false),
    _contract('c3', 'Cia', 'draft', state: 'draft', minor: true),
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
  final reasons = <String?>[];
  final extended = <String>[];

  /// A signed contract as read on its own: benefits, text and history.
  static final _history = [
    ContractVersion(
      at: DateTime(2026, 6, 1, 14, 5),
      action: 'changed',
      by: 'Kim Kassör',
      reason: 'Ny överenskommelse',
      changes: const [
        ContractChange(
          field: 'compensation',
          from: {'kr': 2000, 'period': 'month'},
          to: {'kr': 2500, 'period': 'month'},
        ),
        ContractChange(
          field: 'benefits',
          from: ['Fri utrustning'],
          to: ['Fri utrustning', 'Gymkort'],
        ),
      ],
    ),
    ContractVersion(
      at: DateTime(2026, 1, 2, 9),
      action: 'created',
      by: 'Ordföranden',
    ),
  ];

  @override
  Future<Contract> get(String contractId) async {
    final existing = contracts.where((c) => c.id == contractId).firstOrNull;
    final drafts = saved.where((d) => d.id == contractId).toList();
    if (drafts.isEmpty) {
      final c = existing!;
      return Contract(
        id: c.id,
        personId: c.personId,
        name: c.name,
        kind: c.kind,
        title: c.title,
        startsOn: c.startsOn,
        endsOn: c.endsOn,
        compensationKr: 2500,
        compensationPeriod: 'month',
        state: c.state,
        status: c.status,
        revision: 3,
        hasSignedFile: c.hasSignedFile,
        minor: c.minor,
        guardians: c.minor == true ? const ['Gun'] : const [],
        benefits: const ['Fri utrustning', 'Gymkort'],
        terms: 'Träna 4 ggr/vecka',
        body: 'Avtalstext',
        notes: '',
        versions: _history,
      );
    }
    final draft = drafts.last;
    return Contract(
      id: draft.id,
      personId: draft.personId,
      name: existing?.name ?? 'Eva',
      kind: draft.kind,
      title: draft.title,
      startsOn: draft.startsOn,
      endsOn: draft.endsOn,
      state: existing?.state ?? 'draft',
      status: existing?.status ?? 'draft',
      revision: drafts.length + 3,
      body: draft.body,
      terms: draft.terms,
      notes: draft.notes,
      teamId: draft.teamId,
      benefits: draft.benefits,
    );
  }

  @override
  Future<int> save(String c, ContractDraft d, int? r, {String? reason}) async {
    saved.add(d);
    reasons.add(reason);
    return saved.length;
  }

  @override
  Future<String> extend(String contractId, String newId) async {
    extended.add(contractId);
    final c = await get(contractId);
    saved.add(
      ContractDraft(
        id: newId,
        personId: c.personId,
        kind: c.kind,
        title: c.title,
        startsOn: c.endsOn!.add(const Duration(days: 1)),
        endsOn: DateTime(2027, 12, 31),
        terms: c.terms,
        benefits: c.benefits,
      ),
    );
    return newId;
  }

  final states = <(String, String, bool)>[];
  @override
  Future<int> setState(
    String c,
    int r,
    String s,
    DateTime? o, {
    bool guardianSigned = false,
  }) async {
    states.add((c, s, guardianSigned));
    return r + 1;
  }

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
      benefits: const ['Gymkort'],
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
    Contract(
      id: 'm2',
      personId: 'child',
      name: 'Lo',
      kind: 'player',
      title: 'Spelaravtal',
      startsOn: DateTime(2026, 1, 1),
      state: 'signed',
      status: 'active',
      revision: 1,
      minor: true,
      guardianSigned: true,
      forChild: true,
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

  testWidgets('Ekonomi shows what the contracts commit the club to', (
    tester,
  ) async {
    services.sums = ContractCommitments(
      year: 2027,
      months: [
        for (var m = 1; m <= 12; m++)
          ContractMonth(month: m, total: m == 2 ? 8000 : 2000),
      ],
      total: 30000,
      player: 17000,
      leader: 13000,
      contracts: 6,
      perMatch: const [(kr: 500, count: 1)],
    );
    await pump(
      tester,
      const SingleChildScrollView(
        child: ContractCommitmentsCard(clubId: 'club', year: 2027),
      ),
    );
    expect(find.text('Åtaganden enligt kontrakt'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('commitments-total'))).data,
      formatKronor(30000),
    );
    expect(
      find.text(
        '6 avtal · Spelare ${formatKronor(17000)} · Ledare ${formatKronor(13000)}',
      ),
      findsOneWidget,
    );
    expect(
      find.text('1 avtal med ${formatKronor(500)} per match räknas inte in.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('commitments-months')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('commitments-month-2'))).data,
      formatKronor(8000),
    );

    await tester.tap(find.byKey(const Key('commitments-next')));
    await tester.pumpAndSettle();
    expect(services.years, [2027, 2028]);
    expect(find.text('2028'), findsOneWidget);
  });

  testWidgets('Ekonomi hides the contracts from those who may not read them', (
    tester,
  ) async {
    await pump(tester, const ContractCommitmentsCard(clubId: 'club'));
    expect(find.byKey(const Key('contract-commitments')), findsNothing);
    expect(find.text('Åtaganden enligt kontrakt'), findsNothing);
  });

  testWidgets('the reminder opens the expiring ones', (tester) async {
    expect(
      ProductRouteContract.canonicalInitialLocation(
        '/contracts?filter=expiring',
      ),
      '/contracts?filter=expiring',
    );
    await pump(tester, const ContractsPage(clubId: 'club', filter: 'expiring'));
    expect(find.byKey(const Key('contract-c1')), findsOneWidget);
    expect(find.byKey(const Key('contract-c2')), findsNothing);
  });

  testWidgets('an unknown filter opens the current ones', (tester) async {
    await pump(tester, const ContractsPage(clubId: 'club', filter: 'x'));
    expect(find.byKey(const Key('contract-c2')), findsOneWidget);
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

  test('the benefits are filled in as a list before the other terms', () {
    final text = fillContractTemplate(
      'Villkor:\n{villkor}\nFörmåner:\n{förmåner}',
      club: 'IF Test',
      name: 'Eva',
      role: '',
      team: '',
      startsOn: DateTime(2027, 1, 1),
      terms: 'Träna 4 ggr/vecka',
      benefits: const ['Fri utrustning', 'Gymkort'],
    );
    expect(
      text,
      'Villkor:\n• Fri utrustning\n• Gymkort\n\nTräna 4 ggr/vecka\n'
      'Förmåner:\n• Fri utrustning\n• Gymkort',
    );
    expect(
      fillContractTemplate(
        '{villkor} {förmåner}',
        club: '',
        name: '',
        role: '',
        team: '',
        startsOn: DateTime(2027, 1, 1),
      ),
      '- -',
    );
  });

  testWidgets('the overview is exported as the list shows it', (tester) async {
    final original = saveExportFile;
    final saved = <String, Uint8List>{};
    saveExportFile = (name, bytes) async {
      saved[name] = bytes;
      return true;
    };
    addTearDown(() => saveExportFile = original);
    services.contracts = [
      ...services.contracts,
      Contract(
        id: 'c5',
        personId: 'p-c5',
        name: 'Lo; "junior"',
        kind: 'player',
        title: 'Spelaravtal',
        startsOn: DateTime(2026, 3, 1),
        state: 'signed',
        status: 'active',
        revision: 1,
        benefits: const ['Fri utrustning', 'Gymkort'],
        minor: true,
        guardianSigned: true,
      ),
    ];
    await pump(tester, const ContractsPage(clubId: 'club'));
    await tester.tap(find.byKey(const Key('contracts-export')));
    await tester.pumpAndSettle();
    expect(find.text('3 rader, som listan visar nu.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-csv')));
    await tester.pumpAndSettle();

    final name = saved.keys.single;
    expect(name, matches(RegExp(r'^kontrakt-\d{4}-\d{2}-\d{2}\.csv$')));
    final lines = utf8.decode(saved[name]!).split('\r\n');
    expect(saved[name]!.sublist(0, 3), [0xEF, 0xBB, 0xBF], reason: 'a BOM');
    expect(lines.first, startsWith('Namn;Typ;Lag;Roll;Rubrik;Status;'));
    expect(lines.length, 5, reason: 'a header, three rows and the end');
    expect(
      lines,
      contains(
        'Ada;Spelare;;;Spelaravtal;Löper ut snart;2026-01-01;2026-12-31;2000;per månad;;;ja;;',
      ),
    );
    expect(
      lines,
      contains(
        '"Lo; ""junior""";Spelare;;;Spelaravtal;Aktivt;2026-03-01;tills vidare;;;"Fri utrustning; Gymkort";;nej;ja;ja',
      ),
    );

    saved.clear();
    await tester.tap(find.byKey(const Key('contracts-filter-draft')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contracts-export')));
    await tester.pumpAndSettle();
    expect(find.text('1 rad, som listan visar nu.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-pdf')));
    await tester.pumpAndSettle();
    expect(latin1.decode(saved.values.single.sublist(0, 5)), '%PDF-');
  });

  testWidgets('a history line says what changed', (tester) async {
    await pump(tester, const SizedBox());
    final material = MaterialLocalizations.of(
      tester.element(find.byType(SizedBox)),
    );
    String line(String field, Object? from, Object? to) =>
        ContractHistorySection.describe(
          ContractChange(field: field, from: from, to: to),
          true,
          material,
        );
    expect(
      line('ends_on', null, '2027-06-30'),
      'Till: tills vidare → 30 juni 2027',
    );
    expect(
      line('benefits', ['Bostad', 'Gymkort'], ['Gymkort', 'Hyrbil']),
      'Förmåner: + Hyrbil, − Bostad',
    );
    expect(line('kind', 'player', 'leader'), 'Typ: Spelare → Ledare');
    expect(line('body', null, null), 'Avtalstext ändrades');
    expect(
      line('guardian_signed', false, true),
      'Vårdnadshavare har skrivit under: nej → ja',
    );
    expect(
      line('compensation', null, {'kr': 500, 'period': 'match'}),
      'Ersättning: ingen → ${formatKronor(500)} per match',
    );
  });

  testWidgets('a signed contract opens as an overview and asks before editing', (
    tester,
  ) async {
    await pump(tester, const ContractsPage(clubId: 'club'));
    await tester.tap(find.byKey(const Key('contract-c1')));
    await tester.pumpAndSettle();

    // An overview: no fields, the benefits as a list, the history.
    expect(find.byKey(const Key('contract-overview')), findsOneWidget);
    expect(find.byKey(const Key('contract-save')), findsNothing);
    expect(find.byKey(const Key('contract-title')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('contract-overview-benefits')),
        matching: find.text('Gymkort'),
      ),
      findsOneWidget,
    );
    expect(find.text('Träna 4 ggr/vecka'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('contract-history')));
    await tester.tap(find.byKey(const Key('contract-history')));
    await tester.pumpAndSettle();
    expect(find.text('Ändrat · Kim Kassör'), findsOneWidget);
    expect(find.text('Anledning: Ny överenskommelse'), findsOneWidget);
    expect(
      find.text(
        'Ersättning: ${formatKronor(2000)} per månad → ${formatKronor(2500)} per månad',
      ),
      findsOneWidget,
    );
    expect(find.text('Förmåner: + Gymkort'), findsOneWidget);
    expect(find.text('Skapat · Ordföranden'), findsOneWidget);

    // Cancelling the question leaves it read only.
    await tester.tap(find.byKey(const Key('contract-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avbryt'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-title')), findsNothing);

    await tester.tap(find.byKey(const Key('contract-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Redigera ett signerat avtal?'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('contract-edit-reason')),
      'Efter samtal i maj',
    );
    await tester.tap(find.byKey(const Key('contract-edit-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-editing-signed')), findsOneWidget);
    expect(find.text('Anledning: Efter samtal i maj'), findsOneWidget);

    // Benefits: a suggestion, one of the club's own, one removed.
    final suggestion = find.byKey(const Key('benefit-suggestion-Bostad'));
    await tester.ensureVisible(suggestion);
    await tester.tap(suggestion);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('benefit-suggestion-Fri utrustning')),
      findsNothing,
      reason: 'a chosen one is not suggested',
    );
    await tester.enterText(
      find.byKey(const Key('benefit-custom')),
      ' Hyrbil  vid bortamatch ',
    );
    await tester.tap(find.byKey(const Key('benefit-add')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('benefit-Gymkort')),
        matching: find.byIcon(Icons.clear),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-save')));
    await tester.pumpAndSettle();

    expect(services.saved.single.benefits, [
      'Fri utrustning',
      'Bostad',
      'Hyrbil vid bortamatch',
    ]);
    expect(services.reasons.single, 'Efter samtal i maj');
    expect(find.byKey(const Key('contract-overview')), findsOneWidget);
    expect(find.byKey(const Key('contract-save')), findsNothing);
  });

  testWidgets('Förläng makes a draft from the contract and opens it', (
    tester,
  ) async {
    await pump(tester, const ContractsPage(clubId: 'club'));
    await tester.tap(find.byKey(const Key('contract-c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-extend')));
    await tester.pumpAndSettle();
    expect(find.textContaining('från 1 jan 2027'), findsOneWidget);
    await tester.tap(find.byKey(const Key('contract-extend-confirm')));
    await tester.pumpAndSettle();

    expect(services.extended, ['c1']);
    final draft = services.saved.single;
    expect(draft.startsOn, DateTime(2027, 1, 1));
    expect(draft.benefits, ['Fri utrustning', 'Gymkort']);
    expect(find.text('Utkast'), findsOneWidget);
    expect(find.byKey(const Key('contract-extend')), findsNothing);
    // A draft opens in the fields without asking.
    await tester.tap(find.byKey(const Key('contract-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-title')), findsOneWidget);
    expect(find.byKey(const Key('contract-editing-signed')), findsNothing);
  });

  testWidgets('a minor contract is signed only with a guardian', (
    tester,
  ) async {
    await pump(tester, const ContractsPage(clubId: 'club', filter: 'draft'));
    await tester.tap(find.byKey(const Key('contract-c3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-minor')), findsOneWidget);
    expect(
      find.textContaining('En vårdnadshavare ska skriva under'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Ser avtalet i Mina kontrakt: Gun.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('contract-sign')));
    await tester.pumpAndSettle();
    expect(find.text('Har en vårdnadshavare skrivit under?'), findsOneWidget);
    await tester.tap(find.text('Inte än'));
    await tester.pumpAndSettle();
    expect(services.states, isEmpty);

    await tester.tap(find.byKey(const Key('contract-sign')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract-guardian-signed')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(services.states, [('c3', 'signed', true)]);
  });

  testWidgets('an adult contract is signed without the question', (
    tester,
  ) async {
    services.contracts = [
      _contract('c9', 'Vuxen', 'draft', state: 'draft', minor: false),
    ];
    await pump(tester, const ContractsPage(clubId: 'club', filter: 'draft'));
    await tester.tap(find.byKey(const Key('contract-c9')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract-minor')), findsNothing);
    await tester.tap(find.byKey(const Key('contract-sign')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(services.states, [('c9', 'signed', false)]);
  });

  testWidgets('a guardian sees the child contract by the child name', (
    tester,
  ) async {
    await pump(tester, const MyContractsPage(clubId: 'club'));
    expect(find.text('Lo · Spelaravtal'), findsOneWidget);
  });

  testWidgets('the person sees their own contract and its signed file', (
    tester,
  ) async {
    await pump(tester, const MyContractsPage(clubId: 'club'));
    expect(find.text('Spelaravtal 2026'), findsOneWidget);
    await tester.tap(find.text('Spelaravtal 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Fri utrustning'), findsOneWidget);
    expect(find.text('Gymkort'), findsOneWidget);
    expect(find.text('avtal.pdf'), findsOneWidget);
    expect(find.text('Signerat avtal'), findsOneWidget);
  });
}
