import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/support/support_tacticsboard_seats.dart';
import 'package:teamzone_app/src/features/tacticsboard_seats/club_tacticsboard_seats_page.dart';
import 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_seats.dart';

TacticsboardSeatTeam _team(
  String id, {
  bool assigned = false,
  bool active = false,
  int leaders = 2,
}) => TacticsboardSeatTeam(
  teamId: id,
  name: 'Lag $id',
  assigned: assigned,
  active: active,
  leaders: leaders,
  overLimit: leaders > 6,
);

class _FakeSeats
    implements ClubTacticsboardSeatServices, SupportTacticsboardSeatServices {
  _FakeSeats(this.seats, this.teams);
  int seats;
  List<TacticsboardSeatTeam> teams;
  final calls = <String>[];

  TacticsboardSeats get _view => TacticsboardSeats(
    clubId: 'club',
    seats: seats,
    supportSeats: seats,
    leaderLimit: 6,
    teams: teams,
  );

  @override
  Future<TacticsboardSeats> getClubTacticsboardSeats(String clubId) async =>
      _view;

  @override
  Future<TacticsboardSeats> setTeamTacticsboardSeat({
    required String teamId,
    required bool hasSeat,
  }) async {
    calls.add('$teamId=$hasSeat');
    teams = [
      for (final team in teams)
        team.teamId == teamId
            ? _team(
                teamId,
                assigned: hasSeat,
                active: hasSeat,
                leaders: team.leaders,
              )
            : team,
    ];
    return _view;
  }

  @override
  Future<TacticsboardSeats> setClubTacticsboardSeats({
    required String clubId,
    required int seats,
    required String reason,
  }) async {
    calls.add('seats=$seats:$reason');
    this.seats = seats;
    return _view;
  }

  @override
  Future<List<TacticsboardSeatClub>> listTacticsboardSeatClubs() async => [
    const TacticsboardSeatClub(
      clubId: 'club',
      clubName: 'IF Klubben',
      seats: 2,
      used: 1,
      waiting: 0,
      overLimit: [(name: 'Lag a', leaders: 8)],
    ),
  ];
}

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('sv'),
  supportedLocales: const [Locale('sv'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: child,
);

void main() {
  testWidgets('the club admin moves the only seat from one team to another', (
    tester,
  ) async {
    final services = _FakeSeats(1, [
      _team('a', assigned: true, active: true, leaders: 8),
      _team('b'),
    ]);
    await tester.pumpWidget(
      _app(ClubTacticsboardSeatsPage(clubId: 'club', services: services)),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 av 1 lagplatser används'), findsOneWidget);
    expect(find.textContaining('Fler än 6 ledare'), findsOneWidget);
    SwitchListTile seat(String id) => tester.widget<SwitchListTile>(
      find.byKey(ValueKey('club-tacticsboard-seat-$id')),
    );
    // No free seat: team b cannot get one until a seat is freed.
    expect(seat('b').onChanged, isNull);

    await tester.tap(find.byKey(const ValueKey('club-tacticsboard-seat-a')));
    await tester.pumpAndSettle();
    expect(seat('b').onChanged, isNotNull);
    await tester.tap(find.byKey(const ValueKey('club-tacticsboard-seat-b')));
    await tester.pumpAndSettle();

    expect(services.calls, ['a=false', 'b=true']);
    expect(seat('b').value, isTrue);
    expect(find.text('1 av 1 lagplatser används'), findsOneWidget);
  });

  testWidgets('a club without seats is told to contact support', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ClubTacticsboardSeatsPage(
          clubId: 'club',
          services: _FakeSeats(0, [_team('a')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Kontakta TeamZones support'), findsOneWidget);
  });

  testWidgets('support sets the number of seats with a reason', (tester) async {
    final services = _FakeSeats(0, [_team('a')]);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ListView(
            children: [
              SupportClubSeatsSection(clubId: 'club', services: services),
              SupportSeatClubsSection(services: services),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 lagplatser, 0 används'), findsOneWidget);
    expect(find.text('IF Klubben'), findsOneWidget);
    expect(find.textContaining('Lag a: 8 ledare'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-club-seats-change')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('support-seats-count')),
      '3',
    );
    await tester.tap(find.byKey(const ValueKey('support-seats-save')));
    await tester.pumpAndSettle();
    // A reason is required.
    expect(services.calls, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('support-seats-reason')),
      'Betaklubb',
    );
    await tester.tap(find.byKey(const ValueKey('support-seats-save')));
    await tester.pumpAndSettle();

    expect(services.calls, ['seats=3:Betaklubb']);
    expect(find.text('3 lagplatser, 0 används'), findsOneWidget);
  });
}
