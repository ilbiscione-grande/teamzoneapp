import 'package:teamzone_app/src/features/match_workspace/match_live_models.dart';
import 'package:teamzone_app/src/features/team_development/team_development_models.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_task_preferences.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_task_feedback.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_specialist_registry.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/shared/theme/app_theme.dart';

void main() {
  testWidgets('shot counts and short set pieces use contextual English', (
    tester,
  ) async {
    late AppStrings strings;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            strings = AppStrings.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(
      strings.shotMapSummary(
        shots: 1,
        goals: 1,
        onTarget: 0,
        missed: 0,
        blocked: 0,
      ),
      '1 shot · 1 goal · 0 on target · 0 off target · 0 blocked',
    );
    expect(
      strings.shotMapSummary(
        shots: 2,
        goals: 0,
        onTarget: 1,
        missed: 1,
        blocked: 0,
      ),
      '2 shots · 0 goals · 1 on target · 1 off target · 0 blocked',
    );
    for (final type in ['corner', 'free_kick']) {
      final label = liveEventKind(
        type,
      )!.results.firstWhere((r) => r.$1 == 'short').$2;
      expect(strings.feature(label), 'Short');
    }
    expect(strings.feature('Kort'), 'Card');
  });

  test('interactive theme targets remain at least 48 logical pixels', () {
    final theme = AppTheme.light();
    for (final style in [
      theme.filledButtonTheme.style!,
      theme.outlinedButtonTheme.style!,
      theme.textButtonTheme.style!,
      theme.iconButtonTheme.style!,
    ]) {
      final size = style.minimumSize!.resolve({})!;
      expect(size.width, greaterThanOrEqualTo(AppSizes.minimumTouchTarget));
      expect(size.height, greaterThanOrEqualTo(AppSizes.minimumTouchTarget));
    }
  });

  test('light and dark semantic color pairs meet WCAG AA contrast', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final colors = theme.colorScheme;
      for (final pair in [
        (colors.primary, colors.onPrimary, 'primary'),
        (colors.surface, colors.onSurface, 'surface'),
        (colors.error, colors.onError, 'error'),
      ]) {
        expect(
          _contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} ${pair.$3}',
        );
      }
    }
  });

  testWidgets('reduced motion turns shared durations off', (tester) async {
    Duration? result;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              result = AppMotion.accessible(context, AppMotion.medium);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(result, Duration.zero);
  });

  testWidgets('sign-in fields follow keyboard focus order and expose actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      TeamZoneApp(
        environment: const AppEnvironment(name: 'accessibility'),
        locale: const Locale('sv'),
        services: AppServices(
          identity: _Identity(status: SessionStatus.unauthenticated),
          isConfigured: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(EditableText);
    expect(fields, findsNWidgets(2));
    final email = tester.widget<EditableText>(fields.at(0));
    final password = tester.widget<EditableText>(fields.at(1));
    expect(email.textInputAction, TextInputAction.next);
    expect(password.textInputAction, TextInputAction.done);

    await tester.tap(fields.at(0));
    await tester.pump();
    expect(email.focusNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(password.focusNode.hasFocus, isTrue);
  });

  for (final window in const [
    (name: 'phone', size: Size(390, 844)),
    (name: 'tablet', size: Size(800, 1100)),
    (name: 'desktop', size: Size(1440, 900)),
  ]) {
    testWidgets('${window.name} supports 200 percent text without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = window.size;
      tester.view.devicePixelRatio = 1;
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );

      await tester.pumpWidget(
        TeamZoneApp(
          environment: const AppEnvironment(name: 'accessibility'),
          locale: const Locale('sv'),
          services: AppServices(
            identity: _Identity(status: SessionStatus.authenticated),
            isConfigured: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Tillgänglighetslaget'), findsWidgets);
      if (window.name == 'phone') {
        final navigation = tester.widget<NavigationBar>(
          find.byType(NavigationBar),
        );
        expect(
          navigation.labelBehavior,
          NavigationDestinationLabelBehavior.onlyShowSelected,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('icon buttons expose text alternatives', (tester) async {
    await tester.pumpWidget(
      TeamZoneApp(
        environment: const AppEnvironment(name: 'accessibility'),
        locale: const Locale('sv'),
        services: AppServices(
          identity: _Identity(status: SessionStatus.authenticated),
          isConfigured: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final element in find.byType(IconButton).evaluate()) {
      final button = element.widget as IconButton;
      expect(button.tooltip, isNotEmpty);
    }
  });

  // Every literal that reaches AppStrings.feature() needs English copy:
  // direct calls (also split over adjacent literals and lines) and private
  // helpers such as _showError(String) that pass their text on to feature().
  test('all copy sent to feature() has English, across lib/', () {
    // Long keys are split over adjacent literals; join them first.
    final strings = File(
      'lib/src/core/localization/app_strings.dart',
    ).readAsStringSync().replaceAll(RegExp(r"'\s+'"), '');
    const literal = r"'(?:[^'\\\n]|\\.)*'";
    final pieces = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
    final helper = RegExp(
      r'void (_\w+)\(String \w+\)\s*\{([\s\S]{0,400}?)\n  \}',
    );
    final missing = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => !file.path.endsWith('app_strings.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      final callers = [
        r'\.feature',
        r'\.formatFeature',
        for (final match in helper.allMatches(source))
          if (RegExp(r'\.feature\(\w+\)').hasMatch(match.group(2)!))
            match.group(1)!,
      ];
      for (final caller in callers) {
        final call = RegExp('$caller\\(\\s*((?:$literal\\s*)+)\\s*[,)]');
        for (final match in call.allMatches(source)) {
          final text = pieces
              .allMatches(match.group(1)!)
              .map((piece) => piece.group(1))
              .join();
          if (text.contains(r'$')) continue;
          if (!strings.contains("'$text':")) {
            missing.add('${file.path}: $text');
          }
        }
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'Missing English copy:\n${missing.join('\n')}',
    );
  });

  test('priority surfaces keep user copy behind the locale boundary', () {
    final paths = [
      'lib/src/features/auth/auth_surfaces.dart',
      'lib/src/features/overview/overview_surface.dart',
      'lib/src/features/roster/roster_surface.dart',
      'lib/src/features/calendar/calendar_surface.dart',
      'lib/src/features/messaging/inbox_surface.dart',
      'lib/src/app/product_shell.dart',
      'lib/src/features/training/training_block_dialog.dart',
      'lib/src/features/training/training_evaluation.dart',
      'lib/src/features/training/training_module.dart',
      'lib/src/features/training/training_season.dart',
      'lib/src/features/training/training_session_page.dart',
      'lib/src/features/training/training_summary.dart',
    ];
    final strings = File(
      'lib/src/core/localization/app_strings.dart',
    ).readAsStringSync();

    for (final path in paths) {
      final source = File(path).readAsStringSync();
      for (final match in RegExp(
        r"\.feature\(\s*'([^']+)'\s*\)",
      ).allMatches(source)) {
        expect(
          strings,
          contains("'${match.group(1)}':"),
          reason: '$path lacks English copy for ${match.group(1)}',
        );
      }
      for (final match in RegExp(r"Text\('([^'$]+)'\)").allMatches(source)) {
        expect(
          match.group(1),
          'TeamZone',
          reason: '$path contains hard-coded user copy: ${match.group(1)}',
        );
      }
    }
  });

  testWidgets('dynamic inbox and player-move labels work in English', (
    tester,
  ) async {
    late AppStrings strings;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: Builder(
          builder: (context) {
            strings = AppStrings.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(
      strings.formatFeature('Dag {day} av {total}', {
        'day': '{total}',
        'total': 365,
      }),
      'Day {total} of 365',
      reason: 'user values are interpolated once and retained verbatim',
    );
    // These values reach feature() dynamically and are invisible to the literal gate.
    for (final label in <String>[
      ...PeriodPhase.values.map((value) => value.label),
      ...GoalHorizon.values.map((value) => value.label),
      ...GoalState.values.map((value) => value.label),
      ...PrincipleArea.values.map((value) => value.label),
      ...CheckinStatus.values.map((value) => value.label),
      ...assistantTaskTypes.values,
      ...assistantFeedbackReasons.values,
      ...AssistantSpecialistRegistry.areas.map((area) => area.label),
      for (final kind in liveEventKinds) ...[
        kind.label,
        if (kind.secondaryLabel != null) kind.secondaryLabel!,
        ...kind.results.map((result) => result.$2),
      ],
    ]) {
      expect(strings.feature(label), isNotEmpty, reason: label);
    }
    expect(strings.feature('Återaktivera i laget'), 'Reactivate in team');
    expect(strings.inboxGroupTitle('F2014'), 'F2014');
    expect(strings.inboxGroupTitle('Flera lag'), 'Multiple teams');
    expect(strings.movePlayersAction(2), 'Move 2 players');
    expect(
      strings.playerMoveResult(2, 1),
      '2 players were moved. 1 could not be moved.',
    );
    expect(strings.contactPerson('Ada'), 'Contact Ada');
    expect(strings.selectedRecipients(3), 'Selected recipients: 3');
    expect(strings.calendarFrom('Monday'), 'From Monday');
    expect(strings.feature('Tillbaka'), 'Back');
    expect(strings.feature('Nästa'), 'Next');
    expect(strings.feature('Bekräfta och skapa'), 'Confirm and create');
    expect(
      strings.feature(
        'Välj vad du vill skapa. Nästa steg förklarar vad som händer '
        'innan något skapas.',
      ),
      'Choose what to create. The next step explains what happens '
      'before anything is created.',
    );
    expect(
      strings.feature(
        'En riktad inbjudan skickas till en specifik person via e-post och '
        'kopplas till en vald rosterpost. Mottagaren öppnar länken, '
        'verifierar sin e-post och kontot binds automatiskt till rätt '
        'person i laget. Länken fungerar en gång och är giltig i 7 dagar. '
        'TeamZone mejlar länken till adressen nedan, som hämtas från '
        'personens registrerade e-post.',
      ),
      'A targeted invitation is sent to a specific person by email and '
      'linked to a chosen roster entry. The recipient opens the link, '
      'verifies their email, and the account is bound to the right '
      'person in the team automatically. The link works once and is '
      'valid for 7 days. TeamZone e-mails the link to the address '
      "below, taken from the person's registered e-mail.",
    );
    expect(
      strings.feature(
        'Inga barn i truppen är markerade som i behov av '
        'vårdnadshavarkoppling än. Öppna barnets personuppgifter och slå '
        'på "Behöver vårdnadshavarkoppling" innan du fortsätter här.',
      ),
      'No children in the roster are marked as needing a guardian link '
      'yet. Open the child\'s details and turn on "Needs guardian '
      'link" before continuing here.',
    );
    expect(
      strings.feature(
        'En guardian-koppling länkar en vuxen som redan finns i laget '
        'till ett barn som är markerat som i behov av '
        'vårdnadshavarkoppling. Efter att koden använts kan '
        'vårdnadshavaren se information och svara på kallelser för '
        'barnets räkning.',
      ),
      'A guardian link connects an adult already in the team to a child '
      'marked as needing a guardian. Once the code is used, the '
      'guardian can see information and respond to callups on the '
      'child\'s behalf.',
    );
    expect(
      strings.feature(
        'En lagkod är en delbar kod som flera personer kan använda för '
        'att ansöka om en vald roll i laget. En behörig ledare granskar '
        'ändå varje ansökan innan personen läggs till. Koden är giltig i '
        '30 dagar och kan användas upp till 100 gånger.',
      ),
      'A team code is a shareable code several people can use to apply '
      'for a chosen role in the team. An authorized leader still '
      'reviews every application before the person is added. The '
      'code is valid for 30 days and can be used up to 100 times.',
    );
    expect(
      strings.feature(
        'Dela koden fritt — den kan användas flera gånger fram till '
        'utgångsdatumet.',
      ),
      'Share the code freely — it can be used several times until it '
      'expires.',
    );
    expect(
      strings.feature(
        'Dela koden med mottagaren. De klistrar in den under '
        'Min zon → Använd kod.',
      ),
      'Share the code with the recipient. They paste it under '
      'My zone → Use code.',
    );
  });
}

double _contrast(Color first, Color second) {
  final lighter = first.computeLuminance() > second.computeLuminance()
      ? first
      : second;
  final darker = identical(lighter, first) ? second : first;
  return (lighter.computeLuminance() + 0.05) /
      (darker.computeLuminance() + 0.05);
}

class _Identity implements IdentityServices {
  _Identity({required this.status});

  final SessionStatus status;

  @override
  SessionStatus get sessionStatus => status;

  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();

  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'accessibility-context',
      clubId: 'accessibility-club',
      clubName: 'Tillgänglighetsklubben',
      teamId: 'accessibility-team',
      teamName: 'Tillgänglighetslaget',
      rolePackage: 'leader',
      capabilities: {'team.read'},
    ),
  ];

  @override
  Future<TeamZoneProfile> getProfile() async => const TeamZoneProfile(
    id: 'accessibility-profile',
    displayName: 'Tillgänglighetstestare',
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
