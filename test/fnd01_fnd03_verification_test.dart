import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/core/preferences/language_preferences.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/shared/async/async_data_controller.dart';
import 'package:teamzone_app/src/shared/forms/app_form_controller.dart';

void main() {
  testWidgets(
    'English assistant default name and personal settings use the selected language',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_verifiedApp(locale: const Locale('en')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('My assistant'), findsOneWidget);
      await tester.tap(find.byKey(const Key('assistant-coach-mobile-fab')));
      await tester.pumpAndSettle();
      expect(find.text('My assistant'), findsOneWidget);
      await tester.tap(find.byKey(const Key('assistant-settings-button')));
      await tester.pumpAndSettle();
      expect(find.text('Assistant settings'), findsOneWidget);
      expect(find.text('Appearance and name'), findsOneWidget);
      expect(find.text('Name my assistant'), findsOneWidget);
      expect(find.text('My queue'), findsOneWidget);
      expect(find.textContaining('All areas share a queue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('FND-02 shared state widget contract', () {
    testWidgets('renders loading, empty, ready, stale and safe failure', (
      tester,
    ) async {
      final firstLoad = Completer<List<String>>();
      var failRefresh = false;
      final controller = AsyncDataController<List<String>>(
        scopeKey: 'verification',
        loader: () async {
          if (!firstLoad.isCompleted) return firstLoad.future;
          if (failRefresh) throw StateError('private backend detail');
          return const ['Ready item'];
        },
        isEmpty: (items) => items.isEmpty,
      );

      await tester.pumpWidget(_AsyncStateHarness(controller: controller));
      unawaited(controller.load());
      await tester.pump();
      expect(find.text('loading'), findsOneWidget);

      firstLoad.complete(const []);
      await tester.pumpAndSettle();
      expect(find.text('empty'), findsOneWidget);

      controller.replaceScope(
        scopeKey: 'ready',
        loader: () async {
          if (failRefresh) throw StateError('private backend detail');
          return const ['Ready item'];
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Ready item'), findsOneWidget);

      failRefresh = true;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('stale: Ready item'), findsOneWidget);
      expect(find.textContaining('private backend detail'), findsNothing);

      controller.replaceScope(
        scopeKey: 'failed',
        loader: () async => throw StateError('private backend detail'),
      );
      await tester.pumpAndSettle();
      expect(find.text('failed'), findsOneWidget);
      expect(find.textContaining('private backend detail'), findsNothing);

      controller.dispose();
    });
  });

  group('FND-03 responsive product shell', () {
    testWidgets(
      'personal language changes immediately, survives restart and resets to device',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const preferences = SharedPreferencesLanguagePreferences();
        await tester.pumpWidget(_verifiedApp(languagePreferences: preferences));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('drawer-my-zone')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('my-zone-settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('setting-language')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('English').last);
        await tester.pumpAndSettle();
        expect(find.text('Language'), findsOneWidget);
        expect(find.text('Settings'), findsWidgets);
        expect(await preferences.readLanguage(), AppLanguage.en);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(_verifiedApp(languagePreferences: preferences));
        await tester.pumpAndSettle();
        expect(
          Localizations.localeOf(
            tester.element(find.byType(Scaffold).first),
          ).languageCode,
          'en',
        );
        await tester.tap(find.byKey(const Key('drawer-my-zone')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('my-zone-settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('setting-language')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Device language').last);
        await tester.pumpAndSettle();
        expect(find.text('Språk'), findsOneWidget);
        expect(await preferences.readLanguage(), AppLanguage.system);
        expect(
          (await SharedPreferences.getInstance()).containsKey(
            SharedPreferencesLanguagePreferences.key,
          ),
          isFalse,
        );
      },
    );

    for (final window in const [
      (name: 'phone', size: Size(390, 844), usesRail: false),
      (name: 'tablet', size: Size(800, 1100), usesRail: true),
      (name: 'desktop', size: Size(1440, 900), usesRail: true),
    ]) {
      testWidgets('${window.name} uses the canonical navigation layout', (
        tester,
      ) async {
        tester.view.physicalSize = window.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_verifiedApp());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('permanent-navigation-sidebar')),
          window.usesRail ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(NavigationBar),
          window.usesRail ? findsNothing : findsOneWidget,
        );
        expect(find.textContaining('Verifieringslaget'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('desktop sidebar remains accessible beside the active route', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();

      final tree = tester
          .binding
          .renderViews
          .single
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!
          .toStringDeep();
      semantics.dispose();
      expect(tree, contains('Kalender'));
      expect(tree, contains('Min zon'));
      expect(tree, contains('Logga ut'));
    });

    testWidgets('cold link and app rebuild retain a canonical destination', (
      tester,
    ) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = '/team';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();
      expect(find.text('Översikt'), findsOneWidget);
      expect(find.textContaining('Verifieringslaget'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();
      expect(find.text('Översikt'), findsOneWidget);
      expect(find.textContaining('Verifieringslaget'), findsWidgets);
    });

    testWidgets('system back returns from assistant to the previous surface', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('assistant-coach-mobile-fab')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('assistant-coach-holding-surface')),
        findsOneWidget,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('assistant-coach-holding-surface')),
        findsNothing,
      );
      expect(find.text('Hem'), findsWidgets);
    });

    testWidgets('system back steps through visited pages before exiting', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();
      expect(find.text('Hem'), findsWidgets);

      // .go()-based navigation (bottom nav, drawer) replaces the current
      // location rather than pushing a history entry, so without the
      // shell's own history tracking there would be nothing to pop here.
      await tester.tap(find.text('Kalender').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Vy och filter'), findsOneWidget);

      final popped = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(popped, isTrue);
      expect(find.byTooltip('Vy och filter'), findsNothing);
      expect(find.text('Hem'), findsWidgets);
    });

    testWidgets('system back on the first page opened asks before exiting', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final exitCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            exitCalls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();

      // Startup already sends unrelated SystemChrome.* calls over this
      // same channel, so check for the specific exit method rather than
      // asserting the call log stays empty.
      bool exitRequested() =>
          exitCalls.any((call) => call.method == 'SystemNavigator.pop');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Stäng TeamZone?'), findsOneWidget);
      expect(exitRequested(), isFalse);

      await tester.tap(find.text('Avbryt'));
      await tester.pumpAndSettle();
      expect(find.text('Hem'), findsWidgets);
      expect(exitRequested(), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stäng'));
      await tester.pumpAndSettle();
      expect(
        exitCalls.map((call) => call.method),
        contains('SystemNavigator.pop'),
      );
    });

    testWidgets('phone drawer closes after tapping a nav item', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.person));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('app-navigation-panel-list')),
        findsOneWidget,
      );

      await tester.tap(find.text('Kalender').last);
      await tester.pumpAndSettle();

      final scaffoldState = tester.state<ScaffoldState>(
        find.byType(Scaffold).first,
      );
      expect(scaffoldState.isDrawerOpen, isFalse);
    });

    testWidgets('swiping up on Home opens the role-aware quick actions sheet', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_verifiedApp());
      await tester.pumpAndSettle();

      // An ordinary tap on Home still just navigates — the overlay only
      // intercepts an upward drag, not a tap in the same spot.
      await tester.tap(find.text('Hem'));
      await tester.pumpAndSettle();
      expect(find.text('Genvägar'), findsNothing);

      await tester.fling(find.text('Hem'), const Offset(0, -300), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Genvägar'), findsOneWidget);
      expect(find.text('Öppna inkorgen'), findsOneWidget);
      // Send-a-message is offered to everyone, regardless of capability.
      expect(find.text('Skicka meddelande'), findsOneWidget);
      // The verification identity only holds 'team.read', so the
      // capability-gated shortcuts (event creation, roster invite/manage)
      // stay hidden. ('Statistik' isn't checked for absence here — it's
      // always present as the bottom nav's own destination label.)
      expect(find.text('Skapa nytt event'), findsNothing);
      expect(find.text('Bjud in spelare'), findsNothing);
      expect(find.text('Hantera laget'), findsNothing);

      // Tap the base Kalender shortcut — reuses the same reliable
      // post-navigation marker as the neighboring back-button test, since
      // the Inbox surface's own AppBar actions only mount once its
      // (unconfigured-in-this-harness) data has loaded.
      await tester.tap(find.text('Kalender').last);
      await tester.pumpAndSettle();
      expect(find.text('Genvägar'), findsNothing);
      expect(find.byTooltip('Vy och filter'), findsOneWidget);
    });
  });

  testWidgets('system back warns before discarding unsaved changes', (
    tester,
  ) async {
    final controller = AppFormController()..markDirty();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => AppUnsavedChangesScope(
                    controller: controller,
                    title: 'Discard changes?',
                    message: 'Unsaved data will be lost.',
                    discardLabel: 'Discard',
                    cancelLabel: 'Keep editing',
                    child: const Scaffold(body: Text('Editing event')),
                  ),
                ),
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Editing event'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Open editor'), findsOneWidget);
  });

  testWidgets('quick actions lead with the current page\'s own actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_leaderVerifiedApp());
    await tester.pumpAndSettle();

    Future<void> openSheet() async {
      await tester.fling(find.text('Hem'), const Offset(0, -300), 1000);
      await tester.pumpAndSettle();
    }

    Future<void> closeSheet() async {
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();
    }

    // Within the sheet: the page behind it can show the same labels.
    Finder inSheet(String text) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(text),
    );
    bool above(String first, String second) =>
        tester.getTopLeft(inSheet(first)).dy <
        tester.getTopLeft(inSheet(second)).dy;

    // Home: each page's main action leads; the rest are one tap away.
    await openSheet();
    expect(above('Skapa nytt event', 'Ny match'), isTrue);
    expect(above('Bjud in spelare', 'Ledare och roller'), isTrue);
    expect(
      find.descendant(
        of: find.byKey(const Key('quick-actions-more')),
        matching: find.text('Ny match'),
      ),
      findsOneWidget,
    );
    // Further actions and destinations each share one scrolling row.
    expect(
      tester
          .widget<SingleChildScrollView>(
            find.byKey(const Key('quick-actions-more')),
          )
          .scrollDirection,
      Axis.horizontal,
    );
    final goTo = find.byKey(const Key('quick-actions-go-to'));
    expect(
      tester.widget<SingleChildScrollView>(goTo).scrollDirection,
      Axis.horizontal,
    );
    expect(
      find.descendant(of: goTo, matching: find.text('Öppna inkorgen')),
      findsOneWidget,
    );
    await closeSheet();

    // Team page: managing the team comes first.
    await tester.tap(find.text('Laget'));
    await tester.pumpAndSettle();
    await openSheet();
    expect(above('Ledare och roller', 'Skapa nytt event'), isTrue);
    expect(above('Kontaktuppdatering', 'Skapa nytt event'), isTrue);
    expect(above('Medlemsansökningar', 'Skicka meddelande'), isTrue);
    await closeSheet();

    // Inbox: new message and announcement come first.
    await tester.tap(find.text('Inkorg'));
    await tester.pumpAndSettle();
    await openSheet();
    expect(above('Skicka meddelande', 'Skapa nytt event'), isTrue);
    expect(above('Nytt informationsmeddelande', 'Bjud in spelare'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Ny match" opens the editor with match preselected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_leaderVerifiedApp());
    await tester.pumpAndSettle();
    await tester.fling(find.text('Hem'), const Offset(0, -300), 1000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ny match'));
    await tester.pumpAndSettle();
    expect(find.text('Skapa event'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const ValueKey('event-type-match')))
          .selected,
      isTrue,
    );
    expect(find.text('Motståndare *'), findsOneWidget);
  });

  testWidgets(
    '"Skapa nytt event" opens the create-event dialog immediately, not '
    'just the calendar page',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Exercised via the real in-app flow (swipe, then tap), not a cold
      // deep link — matches how a person actually reaches this, and a
      // leader-capable identity is needed for the shortcut to appear.
      await tester.pumpWidget(_leaderVerifiedApp());
      await tester.pumpAndSettle();

      await tester.fling(find.text('Hem'), const Offset(0, -300), 1000);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skapa nytt event'));
      await tester.pumpAndSettle();
      expect(find.text('Skapa event'), findsOneWidget);
    },
  );

  testWidgets(
    '"Bjud in spelare" opens the invitations sheet immediately, not just '
    'the team page',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_leaderVerifiedApp());
      await tester.pumpAndSettle();

      await tester.fling(find.text('Hem'), const Offset(0, -300), 1000);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bjud in spelare'));
      await tester.pumpAndSettle();
      expect(find.text('Inbjudningar och lagkoder'), findsOneWidget);
    },
  );
}

Widget _verifiedApp({
  Locale locale = const Locale('sv'),
  LanguagePreferences languagePreferences =
      const StatelessLanguagePreferences(),
}) => TeamZoneApp(
  environment: const AppEnvironment(name: 'verification'),
  locale: locale,
  services: AppServices(
    identity: _VerificationIdentity(),
    isConfigured: true,
    languagePreferences: languagePreferences,
  ),
);

class _VerificationIdentity implements IdentityServices {
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;

  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();

  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'verification-context',
      clubId: 'verification-club',
      clubName: 'Verifieringsklubben',
      teamId: 'verification-team',
      teamName: 'Verifieringslaget',
      rolePackage: 'leader',
      capabilities: {'team.read'},
    ),
  ];

  @override
  Future<TeamZoneProfile> getProfile() async => const TeamZoneProfile(
    id: 'verification-profile',
    displayName: 'Verifierare',
    locale: 'sv',
  );

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signOut() async {}
}

Widget _leaderVerifiedApp() => TeamZoneApp(
  environment: const AppEnvironment(name: 'verification'),
  locale: const Locale('sv'),
  services: AppServices(
    identity: _LeaderVerificationIdentity(),
    isConfigured: true,
  ),
);

/// Like _VerificationIdentity but with the capabilities the quick actions
/// sheet's "Skapa nytt event" and "Bjud in spelare" shortcuts require, so
/// their ?action= deep links can be exercised directly.
class _LeaderVerificationIdentity implements IdentityServices {
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;

  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();

  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'verification-context',
      clubId: 'verification-club',
      clubName: 'Verifieringsklubben',
      teamId: 'verification-team',
      teamName: 'Verifieringslaget',
      rolePackage: 'leader',
      capabilities: {'team.read', 'event.manage', 'club.admin'},
    ),
  ];

  @override
  Future<TeamZoneProfile> getProfile() async => const TeamZoneProfile(
    id: 'verification-profile',
    displayName: 'Verifierare',
    locale: 'sv',
  );

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signOut() async {}
}

class _AsyncStateHarness extends StatelessWidget {
  const _AsyncStateHarness({required this.controller});

  final AsyncDataController<List<String>> controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        return switch (state.phase) {
          AsyncDataPhase.loading => const Text('loading'),
          AsyncDataPhase.empty => const Text('empty'),
          AsyncDataPhase.failed => const Text('failed'),
          AsyncDataPhase.ready => Text(
            '${state.isStale ? 'stale: ' : ''}${state.data!.join(', ')}',
          ),
        };
      },
    ),
  );
}
