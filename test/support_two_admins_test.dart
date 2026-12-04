import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/overview/club_support_actions.dart';
import 'package:teamzone_app/src/features/support/support_approvals.dart';

// Decision package 14, step 6 (ROL-10): two support administrators, and the
// club's admins see what support has done.
class _Approvals implements SupportApprovalServices {
  final calls = <String>[];
  var pending = [
    SupportApproval(
      id: 'r1',
      kind: 'grant_support_admin',
      reason: 'Ny i supporten',
      requestedAt: DateTime(2026, 12, 4),
      requestedBy: 'Anna',
      mine: false,
      targetName: 'Bo',
    ),
    SupportApproval(
      id: 'r2',
      kind: 'apply_board_change',
      reason: 'Styrelsen kan inte godkänna',
      requestedAt: DateTime(2026, 12, 4),
      requestedBy: 'Jag',
      mine: true,
      clubName: 'Eksjö FF',
      targetName: 'Cia',
      office: 'chair',
      action: 'grant',
    ),
  ];

  @override
  Future<List<SupportApproval>> listSupportApprovals() async => pending;

  @override
  Future<void> decideSupportApproval({
    required String requestId,
    required String decision,
  }) async {
    calls.add('$decision $requestId');
    pending = pending.where((item) => item.id != requestId).toList();
  }
}

class _ClubActions implements ClubSupportActionServices {
  @override
  Future<List<ClubSupportAction>> listClubSupportActions(String clubId) async =>
      [
        ClubSupportAction(
          id: 'e1',
          occurredAt: DateTime(2026, 12, 4, 10),
          action: 'club_admin_granted',
          reason: 'Klubben saknade admin',
          person: 'Dan',
        ),
      ];
}

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('sv'),
  supportedLocales: const [Locale('sv')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  testWidgets('another admin approves; the one who asked may only withdraw', (
    tester,
  ) async {
    final services = _Approvals();
    var decided = 0;
    await tester.pumpWidget(
      _app(
        SupportApprovalsSection(services: services, onDecided: () => decided++),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ny supportadministratör: Bo'), findsOneWidget);
    expect(find.textContaining('Eksjö FF'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('support-approval-approve-r2')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('support-approval-withdraw-r2')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('support-approval-approve-r1')));
    await tester.pumpAndSettle();
    expect(services.calls, ['approve r1']);
    expect(decided, 1);
    expect(find.text('Ny supportadministratör: Bo'), findsNothing);
  });

  testWidgets('the club sees what support did and why', (tester) async {
    await tester.pumpWidget(
      _app(ClubSupportActionsPage(clubId: 'c1', services: _ClubActions())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ny klubbadmin: Dan'), findsOneWidget);
    expect(find.textContaining('Klubben saknade admin'), findsOneWidget);
  });
}
