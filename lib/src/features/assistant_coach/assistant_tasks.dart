import '../../core/localization/app_strings.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../app/product_route_contract.dart';
import '../../core/identity/identity_models.dart';
import '../calendar/calendar_models.dart';
import '../calendar/calendar_services.dart';
import '../calendar/callup_reminders.dart';
import 'assistant_inbox_tasks.dart';
import 'assistant_task_feedback.dart';
import 'assistant_preparation_checklist.dart';
import 'assistant_task_preferences.dart';
import '../overview/overview_models.dart';
import '../overview/overview_services.dart';
import '../roster/roster_models.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';

/// TeamZone Webtools, where the booking manager lives.
const webtoolsOrigin = String.fromEnvironment(
  'WEBTOOLS_ORIGIN',
  defaultValue:
      'https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app',
);

/// Page context is presentation only. Every read and action is authorized by
/// the existing domain endpoints, independently of the assistant signal gate.
String _localizedAssistantTitle(BuildContext context, AssistantTask item) {
  final title = switch (item.task.kind) {
    'unfinished_preparation' => 'Förberedelser återstår',
    'missing_attendance' => 'Närvaro saknas',
    'pending_callups' => 'Obesvarade kallelser',
    'team_representation_requests' => 'Representation att godkänna',
    'team_representation_available' => 'Spelare som kan representera laget',
    'team_contact_details' => 'Nya kontaktuppgifter',
    _ => null,
  };
  return title == null
      ? item.task.title
      : AppStrings.of(context).feature(title);
}

/// A task's title and explanation in the app's language, for Hem's Att göra
/// (UI step 6), which shows the assistant's tasks as rows.
String assistantTaskTitle(BuildContext context, AssistantTask item) =>
    _localizedAssistantTitle(context, item);
String assistantTaskExplanation(BuildContext context, AssistantTask item) =>
    _localizedAssistantExplanation(context, item);

String _localizedAssistantExplanation(
  BuildContext context,
  AssistantTask item,
) {
  if (AppStrings.of(context).isSwedish) return item.explanation;
  final count = item.task.count;
  return switch (item.task.kind) {
    'club_board_changes' => '$count board mandate changes await approval.',
    'club_economy_entries' => '$count financial entries await approval.',
    'club_applications' => '$count membership applications await a decision.',
    'club_team_requests' => '$count requests for new teams await a decision.',
    'club_team_page_requests' =>
      '$count teams are waiting for the club to approve a public page.',
    'club_booking_requests' =>
      '$count bookings await your approval in the Booking manager.',
    'module_tdp_checkins' =>
      '$count team goals in Season planning await a check-in.',
    'club_referee_control' =>
      'The referee assigner asks whether ${item.task.title} refereed the match. Answer Yes or No under Referees on the match Info tab.',
    'team_representation_requests' =>
      '$count representations await your answer: other teams want to use your players or offer their players to you. A representation applies only once your team approves it.',
    'team_representation_available' =>
      '$count players in the club\'s other teams were made available to represent other teams in the last 14 days. Add them under New if your team wants to use them; their own team then approves.',
    'team_contact_details' =>
      count == 1
          ? 'Someone sent their contact details through the team\'s contact update page. Add them to the squad or update an existing person.'
          : '$count people sent their contact details through the team\'s contact update page. Add them to the squad or update an existing person.',
    'inbox_messages' =>
      'An unread message or announcement in your inbox. It is marked read when you open it.',
    'inbox_notices' =>
      'An unread notice in your inbox, such as news, a result or a changed time. It is marked read when you open it.',
    'personal_calendar_conflict' =>
      'Your invitations across teams overlap within the next seven days. Two accepted invitations mean a double booking; an unanswered invitation means a possible conflict. This comparison is private and is not shared with team coaches.',
    'calendar_conflict' =>
      'Two visible team events overlap within the next seven days. This may be intentional. Check the times; no events are changed automatically.',
    'unfinished_preparation' =>
      '$count equipment or task items have not been marked complete for an event within 48 hours. Invitations are shown separately. An empty list does not mean all preparations are complete.',
    'missing_match_result' =>
      'The match ended within the last seven days, but no final score is recorded. First check that the match was played.',
    'missing_match_report' =>
      'The match has a final score but no written report. Applies to matches ending within the last seven days. The report can be saved as a draft.',
    'missing_attendance' =>
      '$count accepted participants have no attendance record. Applies to events ending within the last seven days.',
    'missing_callups' =>
      'The event starts within 48 hours, requires invitations and none have been sent. The task disappears when invitations are sent or the requirement is disabled on the Info tab.',
    _ =>
      '$count invitations are unanswered for an upcoming event. Review recipients before sending. Expired invitations and people outside your permissions are excluded.',
  };
}

class AssistantPageContext {
  const AssistantPageContext(this.location);
  final String location;

  Uri? get _uri =>
      Uri.tryParse(ProductRouteContract.canonicalizeLocation(location));
  String get path => _uri?.path ?? location;

  String? get eventId {
    final segments = _uri?.pathSegments ?? const <String>[];
    return segments.length == 3 &&
            segments[0] == 'calendar' &&
            segments[1] == 'event' &&
            segments[2].isNotEmpty
        ? segments[2]
        : null;
  }

  String get label {
    if (eventId != null) return 'Den här aktiviteten';
    if (path.startsWith('${ProductRouteContract.team}/member/')) return 'Laget';
    return switch (path) {
      '/home' => 'Överblick',
      '/calendar' => 'Kalendern',
      '/team' => 'Laget',
      '/statistics' => 'Statistik',
      '/inbox' => 'Inkorgen',
      _ => 'Aktuellt lag',
    };
  }

  bool get isHome => path == ProductRouteContract.home;

  bool isRelevant(AssistantTask task) {
    final currentEventId = eventId;
    if (currentEventId != null) {
      return task.eventId == currentEventId ||
          task.overlappingEvent?.id == currentEventId;
    }
    return switch (path) {
      ProductRouteContract.calendar => !task.isInbox,
      ProductRouteContract.inbox => task.isInbox,
      ProductRouteContract.team => {
        'pending_callups',
        'missing_callups',
        'missing_attendance',
        'team_representation_requests',
        'team_representation_available',
        'team_contact_details',
      }.contains(task.task.kind),
      _ when path.startsWith('${ProductRouteContract.team}/member/') => {
        'pending_callups',
        'missing_callups',
        'missing_attendance',
      }.contains(task.task.kind),
      ProductRouteContract.statistics => {
        'missing_attendance',
        'missing_match_result',
        'missing_match_report',
      }.contains(task.task.kind),
      _ => false,
    };
  }
}

class AssistantTask {
  const AssistantTask({
    required this.context,
    required this.task,
    required this.eventId,
    required this.generatedAt,
    required this.stale,
    this.eventTitle,
    this.startsAt,
    this.endsAt,
    this.overlappingEvent,
    this.eventDetails,
    this.overlappingContext,
    this.response,
    this.overlappingResponse,
  });
  final TeamZoneContext context;
  final LeaderHomeTask task;
  final String eventId;
  final DateTime generatedAt;
  final bool stale;
  final String? eventTitle;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final EventDetails? overlappingEvent;
  final EventDetails? eventDetails;
  final TeamZoneContext? overlappingContext;
  final String? response, overlappingResponse;
  bool get isPersonalConflict => task.kind == 'personal_calendar_conflict';

  /// DR-01: a task of your club role (board, economy, applications), not
  /// of an activity. It opens its page; it has no snooze or archive.
  // A module's reminders are duties too: no snooze or archive. So are a
  // team's roster questions (representation) and your unread inbox: they
  // go away when handled or read.
  bool get isClubDuty =>
      task.kind.startsWith('club_') ||
      task.kind.startsWith('module_') ||
      task.kind.startsWith('team_') ||
      isInbox;
  bool get isInbox => isAssistantInboxKind(task.kind);
  bool get isImportant {
    if (task.kind == 'calendar_conflict' || isPersonalConflict) return true;
    if (!{
      'pending_callups',
      'missing_callups',
      'unfinished_preparation',
    }.contains(task.kind)) {
      return false;
    }
    final start = startsAt;
    return start != null &&
        !start.isBefore(generatedAt) &&
        !start.isAfter(generatedAt.add(const Duration(days: 1)));
  }

  bool inCategory(String category) => switch (category) {
    'important' => isImportant,
    'preparation' => task.kind == 'unfinished_preparation',
    'matches' =>
      isMatchFollowup ||
          eventDetails?.type == 'match' ||
          overlappingEvent?.type == 'match',
    'training' =>
      eventDetails?.type == 'training' || overlappingEvent?.type == 'training',
    'other' =>
      !isMatchFollowup &&
          !{
            eventDetails?.type,
            overlappingEvent?.type,
          }.any((t) => t == 'match' || t == 'training'),
    _ => true,
  };
  TeamZoneContext contextForEvent(String id) =>
      id == overlappingEvent?.id ? overlappingContext ?? context : context;
  String eventContextLabel(String id) {
    final value = contextForEvent(id);
    return '${value.clubName} · ${value.teamName}';
  }

  // A duty about one match (a referee control question) is one per match.
  String get key => isClubDuty
      ? '${context.clubId}:${eventId.isEmpty ? '' : '$eventId:'}${task.kind}'
      : '${context.clubId}:$eventId:${task.kind}'
            '${overlappingEvent == null ? '' : ':${overlappingEvent!.id}'}';
  String get route => isClubDuty
      ? task.route
      : Uri(
          path: ProductRouteContract.calendarEvent(eventId),
          queryParameters: {
            'context': context.id,
            'tab': task.kind == 'unfinished_preparation'
                ? 'preparation'
                : isMatchFollowup || task.kind == 'calendar_conflict'
                ? 'info'
                : 'participants',
          },
        ).toString();
  bool get isMatchFollowup =>
      task.kind == 'missing_match_result' ||
      task.kind == 'missing_match_report';
  String get actionLabel => switch (task.kind) {
    'club_board_changes' => 'Öppna Styrelse',
    'club_economy_entries' => 'Öppna Ekonomi',
    'club_applications' => 'Granska ansökningar',
    'club_team_requests' => 'Granska förfrågningar',
    'club_team_page_requests' => 'Granska ansökningar om lagsida',
    'club_booking_requests' => 'Granska bokningar',
    'club_referee_control' => 'Svara på kontrollfrågan',
    'module_tdp_checkins' => 'Stäm av lagets mål',
    'team_representation_requests' => 'Granska representationer',
    'team_representation_available' => 'Visa representationer',
    'team_contact_details' => 'Granska kontaktuppgifter',
    'inbox_messages' || 'inbox_notices' => 'Läs',
    'personal_calendar_conflict' => 'Öppna aktivitet och hantera krock',
    'calendar_conflict' => 'Välj aktivitet och ändra tid',
    'unfinished_preparation' => 'Öppna förberedelser',
    'missing_match_result' => 'Registrera resultat',
    'missing_match_report' => 'Skriv matchrapport',
    'pending_callups' => 'Granska och påminn',
    'missing_attendance' => 'Registrera närvaro',
    'missing_callups' => 'Förbered kallelser',
    _ => 'Öppna kallelser',
  };
  String get explanation => switch (task.kind) {
    'club_board_changes' =>
      '${task.count} ändringar av styrelsemandat väntar på godkännande.',
    'club_economy_entries' => '${task.count} ekonomiposter väntar på attest.',
    'club_applications' => '${task.count} medlemsansökningar väntar på beslut.',
    'club_team_requests' =>
      '${task.count} förfrågningar om nya lag väntar på beslut.',
    'club_team_page_requests' =>
      '${task.count} lag vill ha en publik sida och väntar på klubbens beslut.',
    'club_booking_requests' =>
      '${task.count} bokningar väntar på ditt godkännande i Bokningshanteraren.',
    'module_tdp_checkins' =>
      task.count == 1
          ? 'Ett av lagets mål i Säsongsplaneringen väntar på avstämning.'
          : '${task.count} av lagets mål i Säsongsplaneringen väntar på avstämning.',
    'club_referee_control' =>
      'Domaransvarig undrar om ${task.title} dömde matchen. Svara Ja eller Nej under Domare på matchens Info-flik.',
    'team_representation_requests' =>
      task.count == 1
          ? 'En representation väntar på ert svar: ett annat lag vill använda en av era spelare, eller erbjuder en av sina spelare till er. Den gäller först när ni godkänner den.'
          : '${task.count} representationer väntar på ert svar: andra lag vill använda era spelare eller erbjuder sina spelare till er. De gäller först när ni godkänner dem.',
    'team_representation_available' =>
      task.count == 1
          ? 'En spelare i ett annat lag i klubben har de senaste 14 dagarna markerats som tillgänglig att representera andra lag. Lägg till spelaren under Ny om laget vill använda spelaren; spelarens lag godkänner sedan.'
          : '${task.count} spelare i klubbens andra lag har de senaste 14 dagarna markerats som tillgängliga att representera andra lag. Lägg till dem under Ny om laget vill använda dem; spelarnas lag godkänner sedan.',
    'team_contact_details' =>
      task.count == 1
          ? 'Någon har skickat in sina kontaktuppgifter via lagets sida för kontaktuppgifter. Lägg till personen i truppen eller uppdatera en befintlig person.'
          : '${task.count} personer har skickat in sina kontaktuppgifter via lagets sida för kontaktuppgifter. Lägg till dem i truppen eller uppdatera befintliga personer.',
    'inbox_messages' =>
      'Ett oläst meddelande eller anslag i din inkorg. Det markeras som läst när du öppnar det.',
    'inbox_notices' =>
      'En oläst notis i din inkorg, till exempel en nyhet, ett resultat eller en ändrad tid. Den markeras som läst när du öppnar den.',
    'personal_calendar_conflict' =>
      'Dina egna kallelser i olika lag överlappar under kommande sju dagar. '
          'Två ja-svar innebär dubbelbokning; ett obesvarat svar innebär en möjlig krock. '
          'Den här jämförelsen är privat för dig och delas inte med lagens ledare.',
    'calendar_conflict' =>
      'Två synliga aktiviteter i laget överlappar i tid under kommande sju dagar. '
          'Det kan vara avsiktligt. Kontrollera tiderna; inga aktiviteter ändras automatiskt.',
    'unfinished_preparation' =>
      '${task.count} befintliga material- eller uppgiftspunkter är inte markerade som klara '
          'inför en aktivitet inom 48 timmar. Kallelser visas separat. '
          'En tom lista betyder inte att alla förberedelser är klara.',
    'missing_match_result' =>
      'Matchens sluttid har passerat under de senaste sju dagarna, men inget '
          'slutresultat är registrerat. Kontrollera först att matchen spelades.',
    'missing_match_report' =>
      'Matchen har ett registrerat slutresultat men saknar skriven matchrapport. '
          'Gäller matcher som slutade under de senaste sju dagarna. Rapporten kan sparas som utkast.',
    'missing_attendance' =>
      '${task.count} accepterade deltagare saknar registrerad närvaro. '
          'Gäller aktiviteter som slutade under de senaste sju dagarna.',
    'missing_callups' =>
      'Aktiviteten börjar inom 48 timmar, är markerad med '
          '”Kallelse behövs” och inga kallelser har skickats. '
          'Uppgiften försvinner när kallelser skickas eller kallelsebehovet stängs av på Info-fliken.',
    _ =>
      '${task.count} kallelser är obesvarade inför en kommande aktivitet. '
          'Granska mottagarna innan du skickar. Utgångna kallelser och personer '
          'som påmints de senaste sex timmarna undantas från utskicket.',
  };

  AssistantTask get overlappingTask => AssistantTask(
    context: context,
    task: task,
    eventId: overlappingEvent!.id,
    generatedAt: generatedAt,
    stale: stale,
    eventTitle: overlappingEvent!.title,
    startsAt: overlappingEvent!.startsAt,
    endsAt: overlappingEvent!.endsAt,
    eventDetails: overlappingEvent,
  );
}

class AssistantTaskSnapshot {
  const AssistantTaskSnapshot(
    this.tasks,
    this.failedContexts, {
    this.personalFailed = false,
    this.settingsFailed = false,
    this.filtersActive = false,
    this.currentTeamOnly = false,
    this.preferences = const AssistantTaskPreferences(),
  });
  final List<AssistantTask> tasks;
  final List<TeamZoneContext> failedContexts;
  final bool personalFailed;
  final bool settingsFailed, filtersActive;
  final bool currentTeamOnly;
  final AssistantTaskPreferences preferences;
}

Future<AssistantTaskSnapshot> loadAssistantTasks({
  required List<TeamZoneContext> contexts,
  TeamZoneContext? activeContext,
  required OverviewServices overview,
  required Future<EventDetails> Function(String) loadEvent,
  // The roster's intake overview for a club, for new contact details.
  Future<IntakeOverview> Function(String clubId)? loadIntake,
}) async {
  var preferences = const AssistantTaskPreferences();
  if (overview is AssistantTaskPreferencesServices) {
    try {
      preferences = await (overview as AssistantTaskPreferencesServices)
          .loadAssistantTaskPreferences()
          .timeout(const Duration(seconds: 15));
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks', error);

      return const AssistantTaskSnapshot(
        [],
        [],
        settingsFailed: true,
        preferences: AssistantTaskPreferences(welcomeMessageVisible: false),
      );
    }
  }
  final tasks = <String, AssistantTask>{};
  final failed = <TeamZoneContext>[];
  final leaders = {
    for (final context in contexts)
      if (context.rolePackage == 'leader' &&
          context.teamId != null &&
          (!preferences.currentTeamOnly ||
              (activeContext?.teamId != null &&
                  context.clubId == activeContext!.clubId &&
                  context.teamId == activeContext.teamId)))
        context.id: context,
  };
  // Bound requests: teams are read in order and metadata is shared per event.
  final events = <String, EventDetails>{};
  bool personalFailed = false;
  for (final context in leaders.values) {
    try {
      final home =
          await (overview is FreshLeaderOverviewServices
                  ? (overview as FreshLeaderOverviewServices)
                        .loadFreshLeaderHome(context.id)
                  : overview.loadLeaderHome(context.id))
              .timeout(const Duration(seconds: 15));
      for (final task in home.tasks) {
        if (!preferences.shows(task.kind)) continue;
        final capability = switch (task.kind) {
          'pending_callups' || 'missing_callups' => 'event.squad.manage',
          'missing_attendance' => 'event.attendance.manage',
          'missing_match_result' || 'missing_match_report' => 'match.live',
          'calendar_conflict' => 'event.manage',
          'unfinished_preparation' => 'event.logistics',
          _ => null,
        };
        if (capability == null || !context.can(capability) || task.count <= 0) {
          continue;
        }
        final uri = Uri.tryParse(task.route);
        if (uri == null || uri.hasScheme || uri.hasAuthority) continue;
        final eventId = AssistantPageContext(task.route).eventId;
        if (eventId == null) continue;
        // Resolve the event label through the ordinary authorized event read.
        final event = events[eventId] ??= await loadEvent(
          eventId,
        ).timeout(const Duration(seconds: 15));
        if (event.state == 'cancelled' || event.archivedAt != null) continue;
        if (task.kind == 'missing_callups' && !event.callupsRequired) continue;
        if (task.kind == 'unfinished_preparation' &&
            event.state != 'scheduled') {
          continue;
        }
        EventDetails? overlapping;
        if (task.kind == 'calendar_conflict') {
          final otherId = uri.queryParameters['overlap'];
          if (otherId == null || otherId.isEmpty || otherId == eventId) {
            continue;
          }
          overlapping = events[otherId] ??= await loadEvent(
            otherId,
          ).timeout(const Duration(seconds: 15));
          // Recheck facts after the projection read; a leader may have moved
          // or cancelled either event in the meantime.
          if (event.state != 'scheduled' ||
              overlapping.state != 'scheduled' ||
              overlapping.archivedAt != null ||
              !event.endsAt.isAfter(home.generatedAt) ||
              !overlapping.endsAt.isAfter(home.generatedAt) ||
              !event.startsAt.isBefore(overlapping.endsAt) ||
              !overlapping.startsAt.isBefore(event.endsAt)) {
            continue;
          }
        }
        final item = AssistantTask(
          context: context,
          task: task,
          eventId: eventId,
          generatedAt: home.generatedAt,
          stale: home.isStale,
          eventTitle: event.title,
          startsAt: event.startsAt,
          endsAt: event.endsAt,
          overlappingEvent: overlapping,
          eventDetails: event,
        );
        tasks.putIfAbsent(item.key, () => item);
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks', error);

      // Do not retain a partially read team's tasks on permission/read errors.
      tasks.removeWhere((_, task) => task.context.id == context.id);
      failed.add(context);
    }
  }
  // DR-01: your club role reports too (board, economy, applications),
  // whichever context is active.
  if (overview is ClubHomeServices) {
    final clubs = [
      for (final context in contexts)
        if (context.teamId == null &&
            context.rolePackage == 'club_functionary' &&
            (!preferences.currentTeamOnly ||
                context.clubId == activeContext?.clubId))
          context,
    ];
    for (final club in clubs) {
      try {
        final home = await (overview as ClubHomeServices)
            .loadClubHome(club.id)
            .timeout(const Duration(seconds: 15));
        // Board and economy open in a context of the club that holds the
        // capability, the active one first: a club-wide right can sit on a
        // team role. The queues open in the club context.
        String route(String path, {String? capability}) {
          final target = capability == null
              ? club
              : [?activeContext, ...contexts]
                        .where(
                          (item) =>
                              item.clubId == club.clubId &&
                              item.can(capability),
                        )
                        .firstOrNull ??
                    club;
          return target.id == activeContext?.id
              ? path
              : Uri.parse(path)
                    .replace(
                      queryParameters: {
                        ...Uri.parse(path).queryParameters,
                        'context': target.id,
                      },
                    )
                    .toString();
        }

        final duties = <(String, String, int, String)>[
          if (home.board case final board? when board.pendingChanges > 0)
            (
              'club_board_changes',
              'Mandatändringar väntar',
              board.pendingChanges,
              route(ProductRouteContract.board, capability: 'board.read'),
            ),
          if (home.economy case final economy? when economy.pendingEntries > 0)
            (
              'club_economy_entries',
              'Poster väntar på attest',
              economy.pendingEntries,
              route(ProductRouteContract.economy, capability: 'economy.read'),
            ),
          if (home.members case final members?
              when members.pendingApplications > 0)
            (
              'club_applications',
              'Medlemsansökningar',
              members.pendingApplications,
              route(ProductRouteContract.teamApplications()),
            ),
          if (home.members case final members?
              when members.pendingTeamRequests > 0)
            (
              'club_team_requests',
              'Förfrågningar om nya lag',
              members.pendingTeamRequests,
              route('/team?action=team-requests'),
            ),
        ];
        for (final (kind, title, count, path) in duties) {
          if (!preferences.shows(kind)) continue;
          final item = AssistantTask(
            context: club,
            task: LeaderHomeTask(
              kind: kind,
              title: title,
              count: count,
              route: path,
              priority: 50,
            ),
            eventId: '',
            generatedAt: DateTime.now(),
            stale: false,
            eventTitle: club.clubName,
          );
          tasks[item.key] = item;
        }
      } catch (error) {
        AppErrors.caught('assistant_tasks.loadAssistantTasks.club', error);
        failed.add(club);
      }
    }
  }
  // Bookings to approve in Webtools, for organisations linked to one of
  // your clubs: shown under a context in that club, the active one first.
  if (overview is BookingApprovalServices &&
      preferences.shows('club_booking_requests')) {
    try {
      final approvals = await (overview as BookingApprovalServices)
          .listMyBookingApprovals()
          .timeout(const Duration(seconds: 15));
      for (final approval in approvals) {
        final clubId = approval.clubId;
        if (clubId == null || approval.pending <= 0) continue;
        if (preferences.currentTeamOnly && activeContext?.clubId != clubId) {
          continue;
        }
        final context = activeContext?.clubId == clubId
            ? activeContext!
            : contexts
                  .where((item) => item.clubId == clubId && item.teamId == null)
                  .followedBy(contexts.where((item) => item.clubId == clubId))
                  .firstOrNull;
        if (context == null) continue;
        final item = AssistantTask(
          context: context,
          task: LeaderHomeTask(
            kind: 'club_booking_requests',
            title: 'Bokningar att godkänna',
            count: approval.pending,
            route: '$webtoolsOrigin/bokningar/${approval.organizationId}',
            priority: 40,
          ),
          eventId: '',
          generatedAt: DateTime.now(),
          stale: false,
          eventTitle: approval.name,
        );
        tasks[item.key] = item;
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks.bookings', error);
    }
  }
  // Team page requests, for each club where you decide them: the decider is
  // often a leader without a club-level context there. Shown under a context
  // in that club, the active one first, and opened in it.
  if (overview is TeamPageRequestServices &&
      preferences.shows('club_team_page_requests')) {
    try {
      final requests = await (overview as TeamPageRequestServices)
          .listMyTeamPageRequests()
          .timeout(const Duration(seconds: 15));
      for (final MapEntry(key: clubId, value: pending) in requests.entries) {
        if (pending <= 0) continue;
        if (preferences.currentTeamOnly && activeContext?.clubId != clubId) {
          continue;
        }
        final context = activeContext?.clubId == clubId
            ? activeContext!
            : contexts
                  .where((item) => item.clubId == clubId && item.teamId == null)
                  .followedBy(contexts.where((item) => item.clubId == clubId))
                  .firstOrNull;
        if (context == null) continue;
        final item = AssistantTask(
          context: context,
          task: LeaderHomeTask(
            kind: 'club_team_page_requests',
            title: 'Ansökningar om lagsida',
            count: pending,
            route: Uri(
              path: ProductRouteContract.publication,
              queryParameters: {'context': context.id},
            ).toString(),
            priority: 50,
          ),
          eventId: '',
          generatedAt: DateTime.now(),
          stale: false,
          eventTitle: context.clubName,
        );
        tasks[item.key] = item;
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks.teamPages', error);
    }
  }
  // Team Development Plan: the team's goals due for a check-in, under the
  // team's context (the active one first), opening the module.
  if (overview is TeamDevelopmentDueServices &&
      preferences.shows('module_tdp_checkins')) {
    try {
      final dues = await (overview as TeamDevelopmentDueServices)
          .listMyTeamDevelopmentCheckinsDue()
          .timeout(const Duration(seconds: 15));
      for (final due in dues) {
        if (due.due <= 0) continue;
        bool inTeam(TeamZoneContext item) =>
            item.clubId == due.clubId && item.teamId == due.teamId;
        if (preferences.currentTeamOnly &&
            (activeContext == null || !inTeam(activeContext))) {
          continue;
        }
        final context = activeContext != null && inTeam(activeContext)
            ? activeContext
            : contexts
                  .where(
                    (item) => inTeam(item) && item.can('development.manage'),
                  )
                  .followedBy(contexts.where(inTeam))
                  .firstOrNull;
        if (context == null) continue;
        final item = AssistantTask(
          context: context,
          task: LeaderHomeTask(
            kind: 'module_tdp_checkins',
            title: 'Avstämning av lagets mål',
            count: due.due,
            route: Uri(
              path: ProductRouteContract.workspaces,
              queryParameters: {
                'module': 'team_development',
                'context': context.id,
              },
            ).toString(),
            priority: 60,
          ),
          eventId: due.teamId,
          generatedAt: DateTime.now(),
          stale: false,
          eventTitle: context.teamName ?? context.clubName,
        );
        tasks[item.key] = item;
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks.tdpCheckins', error);
    }
  }
  // Control questions about a referee, for the matches you manage: under
  // the team's context, the active one first, opening the match's Info tab.
  if (overview is RefereeControlServices &&
      preferences.shows('club_referee_control')) {
    try {
      final questions = await (overview as RefereeControlServices)
          .listMyRefereeControlQuestions()
          .timeout(const Duration(seconds: 15));
      for (final question in questions) {
        bool inTeam(TeamZoneContext item) =>
            item.clubId == question.clubId && item.teamId == question.teamId;
        if (preferences.currentTeamOnly &&
            (activeContext == null || !inTeam(activeContext))) {
          continue;
        }
        final context = activeContext != null && inTeam(activeContext)
            ? activeContext
            : contexts
                  .where((item) => inTeam(item) && item.rolePackage == 'leader')
                  .followedBy(contexts.where(inTeam))
                  .followedBy(
                    contexts.where((item) => item.clubId == question.clubId),
                  )
                  .firstOrNull;
        if (context == null) continue;
        final item = AssistantTask(
          context: context,
          task: LeaderHomeTask(
            kind: 'club_referee_control',
            title: question.name,
            count: question.count,
            route: Uri(
              path: ProductRouteContract.calendarEvent(question.eventId),
              queryParameters: {'context': context.id, 'tab': 'info'},
            ).toString(),
            priority: 30,
          ),
          eventId: question.eventId,
          generatedAt: DateTime.now(),
          stale: false,
          eventTitle: question.title,
        );
        tasks[item.key] = item;
      }
    } catch (error) {
      AppErrors.caught(
        'assistant_tasks.loadAssistantTasks.refereeControl',
        error,
      );
    }
  }
  if (overview is PersonalCalendarConflictServices &&
      preferences.shows('personal_calendar_conflict')) {
    final personal = <AssistantTask>[];
    try {
      final value = await (overview as PersonalCalendarConflictServices)
          .loadPersonalCalendarConflicts()
          .timeout(const Duration(seconds: 15));
      final generatedAt = DateTime.parse(value['generated_at'] as String);
      for (final row in (value['tasks'] as List)) {
        final first = Map<String, dynamic>.from(row['first_event'] as Map);
        final second = Map<String, dynamic>.from(row['second_event'] as Map);
        final firstContext = contexts
            .where((c) => c.id == first['context_id'])
            .firstOrNull;
        final secondContext = contexts
            .where((c) => c.id == second['context_id'])
            .firstOrNull;
        if (firstContext == null || secondContext == null) continue;
        if (preferences.currentTeamOnly &&
            !(activeContext?.teamId != null &&
                ((firstContext.clubId == activeContext!.clubId &&
                        firstContext.teamId == activeContext.teamId) ||
                    (secondContext.clubId == activeContext.clubId &&
                        secondContext.teamId == activeContext.teamId)))) {
          continue;
        }
        final a = events[first['event_id']] ??= await loadEvent(
          first['event_id'] as String,
        ).timeout(const Duration(seconds: 15));
        final b = events[second['event_id']] ??= await loadEvent(
          second['event_id'] as String,
        ).timeout(const Duration(seconds: 15));
        if (a.id == b.id ||
            a.state != 'scheduled' ||
            b.state != 'scheduled' ||
            a.archivedAt != null ||
            b.archivedAt != null ||
            !a.endsAt.isAfter(generatedAt) ||
            !b.endsAt.isAfter(generatedAt) ||
            !a.startsAt.isBefore(b.endsAt) ||
            !b.startsAt.isBefore(a.endsAt)) {
          continue;
        }
        personal.add(
          AssistantTask(
            context: firstContext,
            overlappingContext: secondContext,
            task: LeaderHomeTask.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
            eventId: a.id,
            generatedAt: generatedAt,
            stale: false,
            eventTitle: a.title,
            startsAt: a.startsAt,
            endsAt: a.endsAt,
            eventDetails: a,
            overlappingEvent: b,
            response: first['response'] as String,
            overlappingResponse: second['response'] as String,
          ),
        );
      }
      for (final item in personal) {
        tasks[item.key] = item;
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks.loadAssistantTasks', error);

      personalFailed = true;
    }
  }
  for (final item in [
    ...await loadAssistantRepresentationTasks(
      contexts: contexts,
      activeContext: activeContext,
      overview: overview,
      preferences: preferences,
    ),
    ...await loadAssistantIntakeTasks(
      contexts: contexts,
      activeContext: activeContext,
      loadIntake: loadIntake,
      preferences: preferences,
    ),
    ...await loadAssistantInboxTasks(
      contexts: contexts,
      activeContext: activeContext,
      overview: overview,
      preferences: preferences,
    ),
  ]) {
    tasks[item.key] = item;
  }
  final sorted = tasks.values.toList()
    ..sort((a, b) {
      int rank(AssistantTask item) => switch (item.task.kind) {
        _ when item.isImportant => 0,
        'missing_attendance' => 1,
        _ when item.isInbox => 3,
        _ => 2,
      };
      final kind = rank(a).compareTo(rank(b));
      if (kind != 0) return kind;
      // The inbox reads newest first.
      if (a.isInbox) return b.generatedAt.compareTo(a.generatedAt);
      final date = (a.startsAt ?? a.generatedAt).compareTo(
        b.startsAt ?? b.generatedAt,
      );
      return date != 0 ? date : a.key.compareTo(b.key);
    });
  return AssistantTaskSnapshot(
    sorted,
    failed,
    personalFailed: personalFailed,
    filtersActive:
        preferences.hiddenKinds.isNotEmpty || preferences.currentTeamOnly,
    currentTeamOnly: preferences.currentTeamOnly,
    preferences: preferences,
  );
}

class AssistantTaskSections extends StatefulWidget {
  const AssistantTaskSections({
    super.key,
    required this.contexts,
    required this.activeContext,
    required this.page,
    required this.overview,
    required this.loadEvent,
    required this.onOpen,
    this.preparation,
    this.calendar,
    this.loadIntake,
  });
  final List<TeamZoneContext> contexts;
  final TeamZoneContext activeContext;
  final AssistantPageContext page;
  final OverviewServices overview;
  final Future<EventDetails> Function(String) loadEvent;

  /// The roster's intake overview for a club, for new contact details.
  final Future<IntakeOverview> Function(String clubId)? loadIntake;
  final Future<void> Function(AssistantTask) onOpen;
  final EventPreparationServices? preparation;

  /// For "Påminn…" on unanswered callups: the review and the send happen
  /// over the card through the ordinary calendar commands.
  final CalendarServices? calendar;

  @override
  State<AssistantTaskSections> createState() => _AssistantTaskSectionsState();
}

class _AssistantTaskSectionsState extends State<AssistantTaskSections>
    with WidgetsBindingObserver {
  late Future<AssistantTaskSnapshot> _data;
  bool _opening = false;
  bool _welcomeDismissed = false;
  String _bucket = 'active';
  String _category = 'all';
  final _categoryScroll = ScrollController();
  String? _expandedKey;
  Timer? _wakeTimer;
  // One idempotency key per callup revision, reused if a send is retried.
  final Map<String, String> _reminderKeys = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _data = _load();
  }

  Future<AssistantTaskSnapshot> _load() async {
    final result = await loadAssistantTasks(
      contexts: widget.contexts,
      activeContext: widget.activeContext,
      overview: widget.overview,
      loadEvent: widget.loadEvent,
      loadIntake: widget.loadIntake,
    );
    if (mounted) {
      _wakeTimer?.cancel();
      final wakeTimes =
          result.tasks
              .map((t) => t.task.snoozedUntil)
              .whereType<DateTime>()
              .where((t) => t.isAfter(DateTime.now()))
              .toList()
            ..sort();
      if (wakeTimes.isNotEmpty) {
        _wakeTimer = Timer(
          wakeTimes.first.difference(DateTime.now()) +
              const Duration(seconds: 1),
          () {
            if (mounted) _refresh();
          },
        );
      }
    }
    return result;
  }

  void _refresh() => setState(() {
    _data = _load();
  });
  @override
  void didUpdateWidget(covariant AssistantTaskSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contexts != widget.contexts ||
        oldWidget.activeContext.id != widget.activeContext.id) {
      _data = _load();
    }
    if (oldWidget.page.location != widget.page.location) _expandedKey = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  @override
  void dispose() {
    _categoryScroll.dispose();
    _wakeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _setDisposition(
    AssistantTask item,
    String status, {
    int? minutes,
  }) async {
    final service = widget.overview;
    if (service is! AssistantTaskStateServices || _opening || item.stale) {
      return;
    }
    setState(() => _opening = true);
    try {
      await (service as AssistantTaskStateServices).setAssistantTaskState(
        contextId: item.context.id,
        kind: item.task.kind,
        route: item.task.route,
        status: status,
        snoozeMinutes: minutes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'archived'
                ? item.task.kind == 'calendar_conflict'
                      ? AppStrings.of(context).feature(
                          'Överlappningen är avfärdad i din lista. Aktiviteterna är oförändrade.',
                        )
                      : AppStrings.of(context).feature(
                          'Arkiverad i din lista. Aktiviteten är oförändrad.',
                        )
                : status == 'snoozed'
                ? AppStrings.of(
                    context,
                  ).feature('Uppgiften har skjutits upp i din lista.')
                : AppStrings.of(context).feature('Uppgiften är återställd.'),
          ),
          action: status == 'active'
              ? null
              : SnackBarAction(
                  label: AppStrings.of(context).feature('Ångra'),
                  onPressed: () => _setDisposition(item, 'active'),
                ),
        ),
      );
    } catch (error) {
      AppErrors.caught('assistant_tasks._setDisposition', error);

      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Valet kunde inte sparas. Uppdatera och försök igen.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
          _data = _load();
        });
      }
    }
  }

  /// "Inte till hjälp": a fixed reason, then the card is archived. A third
  /// "Visas för ofta" for the type within 30 days offers to hide the type.
  Future<void> _giveFeedback(AssistantTask item) async {
    final service = widget.overview;
    if (service is! AssistantTaskFeedbackServices || _opening || item.stale) {
      return;
    }
    final reason = await showAssistantFeedbackReasons(context);
    if (reason == null || !mounted) return;
    setState(() => _opening = true);
    var offerHide = false;
    try {
      offerHide = await (service as AssistantTaskFeedbackServices)
          .giveAssistantTaskFeedback(
            contextId: item.context.id,
            kind: item.task.kind,
            route: item.task.route,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(
              context,
            ).feature('Tack! Kortet är arkiverat i din lista.'),
          ),
          action: SnackBarAction(
            label: AppStrings.of(context).feature('Ångra'),
            onPressed: () => _setDisposition(item, 'active'),
          ),
        ),
      );
    } catch (error) {
      AppErrors.caught('assistant_tasks._giveFeedback', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Svaret kunde inte sparas. Försök igen.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
          _data = _load();
        });
      }
    }
    if (offerHide && mounted) await _offerHide(item.task.kind);
  }

  Future<void> _offerHide(String kind) async {
    final service = widget.overview;
    if (service is! AssistantTaskPreferencesServices) return;
    final label = assistantTaskTypes[kind] ?? 'den här typen';
    final hide = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.of(context).feature('Dölja den här typen?')),
        content: Text(
          'Du har sagt att "$label" visas för ofta. Vill du dölja typen i '
          'Min assistent? Du kan visa den igen i inställningarna.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppStrings.of(context).feature('Behåll')),
          ),
          FilledButton(
            key: const ValueKey('assistant-hide-kind'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppStrings.of(context).feature('Dölj typen')),
          ),
        ],
      ),
    );
    if (hide != true || !mounted) return;
    final preferences = service as AssistantTaskPreferencesServices;
    try {
      final current = await preferences.loadAssistantTaskPreferences();
      await preferences.saveAssistantTaskPreferences(
        {...current.hiddenKinds, kind},
        current.revision,
        currentTeamOnly: current.currentTeamOnly,
        welcomeMessageVisible: current.welcomeMessageVisible,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(
              context,
            ).feature('Typen är dold. Du kan visa den igen i inställningarna.'),
          ),
        ),
      );
      final next = _load();
      setState(() {
        _data = next;
      });
    } catch (error) {
      AppErrors.caught('assistant_tasks._offerHide', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Inställningen kunde inte sparas. Försök igen.'),
            ),
          ),
        );
      }
    }
  }

  /// Unanswered callups have "Påminn…": the same recipient review as on the
  /// participants tab opens over the card, and nothing is sent until Skicka.
  bool _remindsHere(AssistantTask item) =>
      item.task.kind == 'pending_callups' &&
      widget.calendar != null &&
      item.context.can('event.squad.manage');

  Future<void> _remind(AssistantTask item) async {
    final calendar = widget.calendar;
    if (calendar == null || _opening || item.stale) return;
    setState(() => _opening = true);
    try {
      final squad = await calendar
          .getEventSquad(item.eventId)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final eligible = squad.can('remind_callup')
          ? remindableCallups(squad, DateTime.now())
          : const <ReminderCandidate>[];
      if (eligible.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature(
                'Det finns ingen kallelse att påminna just nu. En ny påminnelse '
                'kan skickas sex timmar efter den förra.',
              ),
            ),
          ),
        );
        return;
      }
      final selected = await showCallupReminderReview(context, eligible);
      if (selected == null || !mounted) return;
      final result = await sendCallupReminders(
        calendar: calendar,
        chosen: [
          for (final candidate in eligible)
            if (selected.contains(candidate.callupId)) candidate,
        ],
        keys: _reminderKeys,
        newKey: _newKey,
        eventId: item.eventId,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(reminderResultText(result))));
      }
    } catch (error) {
      AppErrors.caught('assistant_tasks._remind', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Kallelserna kunde inte hämtas. Försök igen.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
          _data = _load();
        });
      }
    }
  }

  Future<void> _open(AssistantTask task) async {
    setState(() => _opening = true);
    try {
      // An inbox item opened here is read, as when opened in the inbox.
      if (task.isInbox && widget.overview is InboxAttentionServices) {
        try {
          await (widget.overview as InboxAttentionServices).markInboxItemRead(
            task.eventId,
            _newKey(),
          );
        } catch (error) {
          AppErrors.caught('assistant_tasks._open.markRead', error);
        }
      }
      await widget.onOpen(task);
    } catch (error) {
      AppErrors.caught('assistant_tasks._open', error);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Aktiviteten kunde inte öppnas. Försök igen.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
          _data = _load();
        });
      }
    }
  }

  Future<void> _dismissWelcome(AssistantTaskPreferences preferences) async {
    final service = widget.overview;
    if (service is! AssistantTaskPreferencesServices || _welcomeDismissed) {
      return;
    }
    final preferencesService = service as AssistantTaskPreferencesServices;
    setState(() => _welcomeDismissed = true);
    try {
      final saved = await preferencesService.saveAssistantTaskPreferences(
        preferences.hiddenKinds,
        preferences.revision,
        currentTeamOnly: preferences.currentTeamOnly,
        welcomeMessageVisible: false,
      );
      if (!saved.welcomeMessageVisible) return;
      throw StateError('welcome preference was not saved');
    } catch (error) {
      AppErrors.caught('assistant_tasks._dismissWelcome', error);

      if (!mounted) return;
      setState(() => _welcomeDismissed = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(
              context,
            ).feature('Välkomstmeddelandet kunde inte döljas. Försök igen.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder<AssistantTaskSnapshot>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Text(
              AppStrings.of(
                context,
              ).feature('Uppgifterna kunde inte hämtas. Försök uppdatera.'),
            );
          }
          final data = snapshot.requireData;
          final bucketTasks = data.tasks
              .where((t) => t.task.assistantStatus == _bucket)
              .toList();
          final categories = <String, String>{
            'all': 'Alla',
            'important': 'Viktigt',
            'preparation': 'Förberedelser',
            'matches': 'Matcher',
            'training': 'Träningar',
            'other': 'Övrigt',
          };
          final counts = {
            for (final key in categories.keys)
              key: bucketTasks.where((t) => t.inCategory(key)).length,
          };
          final selectedCategory = (counts[_category] ?? 0) > 0
              ? _category
              : 'all';
          final visible = bucketTasks
              .where((t) => t.inCategory(selectedCategory))
              .toList();
          final here = visible
              .where(
                (task) =>
                    _bucket == 'active' &&
                    !widget.page.isHome &&
                    ((task.context.clubId == widget.activeContext.clubId &&
                            task.context.teamId ==
                                widget.activeContext.teamId) ||
                        (task.overlappingContext?.clubId ==
                                widget.activeContext.clubId &&
                            task.overlappingContext?.teamId ==
                                widget.activeContext.teamId)) &&
                    widget.page.isRelevant(task),
              )
              .toList();
          final hereKeys = here.map((task) => task.key).toSet();
          final remaining = visible
              .where((task) => !hereKeys.contains(task.key))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.preferences.welcomeMessageVisible &&
                  !_welcomeDismissed) ...[
                Container(
                  key: const Key('assistant-welcome-message'),
                  padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.of(
                                context,
                              ).feature('Hej! Jag är din assistent.'),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppStrings.of(context).feature(
                                'Jag hjälper dig att hitta det som behöver göras och komma vidare.',
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('assistant-dismiss-welcome'),
                        tooltip: AppStrings.of(
                          context,
                        ).feature('Dölj välkomstmeddelandet'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _dismissWelcome(data.preferences),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final entry in const {
                    'active': ('Aktuellt', 'Uppgifter'),
                    'snoozed': ('Uppskjutet', 'Uppskjutna'),
                    'archived': ('Arkiverat', 'Arkiverade'),
                  }.entries)
                    Flexible(
                      child: SizedBox(
                        width: 96,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filledTonal(
                              key: ValueKey('assistant-filter-${entry.key}'),
                              tooltip:
                                  '${AppStrings.of(context).feature(entry.value.$1)} (${data.tasks.where((t) => t.task.assistantStatus == entry.key).length})',
                              style: IconButton.styleFrom(
                                fixedSize: const Size(52, 44),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: Icon(switch (entry.key) {
                                'snoozed' => Icons.snooze_outlined,
                                'archived' => Icons.archive_outlined,
                                _ => Icons.inbox_outlined,
                              }),
                              isSelected: _bucket == entry.key,
                              onPressed: () => setState(() {
                                _bucket = entry.key;
                                _category = 'all';
                                _expandedKey = null;
                              }),
                            ),
                            const SizedBox(height: 4),
                            ExcludeSemantics(
                              child: Text(
                                AppStrings.of(context).feature(entry.value.$2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontWeight: _bucket == entry.key
                                          ? FontWeight.w700
                                          : null,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (bucketTasks.isNotEmpty) ...[
                Scrollbar(
                  controller: _categoryScroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _categoryScroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        for (final category in categories.entries)
                          if (category.key == 'all' ||
                              counts[category.key]! > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                key: ValueKey(
                                  'assistant-category-${category.key}',
                                ),
                                label: Text(
                                  '${AppStrings.of(context).feature(category.value)} (${counts[category.key]})',
                                ),
                                selected: selectedCategory == category.key,
                                onSelected: (_) => setState(() {
                                  _category = category.key;
                                  _expandedKey = null;
                                }),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (data.currentTeamOnly) ...[
                Text(
                  widget.activeContext.teamId == null
                      ? AppStrings.of(context).feature(
                          'Välj ett lag i appen för att se dess uppgifter.',
                        )
                      : '${AppStrings.of(context).isSwedish ? 'Visar' : 'Showing'}: ${widget.activeContext.clubName} · ${widget.activeContext.teamName}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
              ],
              if (selectedCategory == 'important') ...[
                Text(
                  AppStrings.of(context).feature(
                    'Kalenderkrockar och uppgifter inför aktiviteter som börjar inom ett dygn.',
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (data.settingsFailed)
                Text(
                  AppStrings.of(context).feature(
                    'Dina visningsinställningar kunde inte hämtas. Försök uppdatera.',
                  ),
                ),
              if (data.personalFailed)
                Text(
                  AppStrings.of(context).feature(
                    'Dina personliga kalenderkrockar kunde inte kontrolleras. Försök uppdatera.',
                  ),
                ),
              if (data.failedContexts.isNotEmpty)
                Text(
                  'Kunde inte hämta aktuella uppgifter för: '
                  '${data.failedContexts.map((c) => '${c.clubName} · ${c.teamName}').join(', ')}. '
                  'Överblicken är ofullständig. Försök uppdatera.',
                  key: const Key('assistant-task-error'),
                ),
              if (here.isNotEmpty) ...[
                Text(
                  AppStrings.of(context).feature('Här och nu'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  '${AppStrings.of(context).feature(widget.page.label)} · ${widget.activeContext.teamName ?? widget.activeContext.clubName}',
                ),
                const SizedBox(height: 12),
                ..._cards(context, here),
                const SizedBox(height: 20),
              ],
              if (_bucket != 'active' && (remaining.isNotEmpty || here.isEmpty))
                Text(
                  _bucket == 'snoozed'
                      ? (AppStrings.of(context).isSwedish
                            ? 'Uppskjutna uppgifter'
                            : 'Snoozed tasks')
                      : (AppStrings.of(context).isSwedish
                            ? 'Arkiverade uppgifter'
                            : 'Archived tasks'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              if (_bucket != 'active') const SizedBox(height: 12),
              if (_bucket != 'active')
                Text(
                  AppStrings.of(context).feature(
                    'Visar uppgifter som fortfarande är relevanta och som du har behörighet att se.',
                  ),
                ),
              if (remaining.isEmpty && here.isEmpty)
                Text(
                  data.settingsFailed
                      ? AppStrings.of(context).feature(
                          'Uppgifterna visas när dina inställningar har hämtats.',
                        )
                      : data.failedContexts.isNotEmpty || data.personalFailed
                      ? AppStrings.of(
                          context,
                        ).feature('Alla lag kunde inte kontrolleras.')
                      : data.filtersActive
                      ? AppStrings.of(context).feature(
                          'Inga fler uppgifter att visa med dina inställningar.',
                        )
                      : here.isNotEmpty
                      ? AppStrings.of(
                          context,
                        ).feature('Övriga uppgifter är klara.')
                      : AppStrings.of(
                          context,
                        ).feature('Inga aktuella uppgifter att visa.'),
                ),
              ..._cards(context, remaining),
            ],
          );
        },
      ),
    ],
  );

  Iterable<Widget> _cards(
    BuildContext context,
    List<AssistantTask> tasks,
  ) sync* {
    final groups = <String, List<AssistantTask>>{};
    for (final task in tasks) {
      final groupKey = '${task.context.id}:${task.eventId}';
      (groups[groupKey] ??= []).add(task);
    }
    for (final group in groups.values) {
      yield group.length == 1
          ? _card(context, group.single)
          : _groupCard(context, group);
    }
  }

  /// Important tasks (today's callups and preparations, clashes) stand out
  /// from the general ones by an error-coloured frame and a label.
  BorderSide _taskBorder(BuildContext context, bool important) {
    final colors = Theme.of(context).colorScheme;
    return important
        ? BorderSide(color: colors.error, width: 1.5)
        : BorderSide(color: colors.outlineVariant);
  }

  Widget _importantLabel(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      key: const ValueKey('assistant-important-label'),
      children: [
        Icon(
          Icons.priority_high,
          size: 16,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(width: 4),
        Text(
          AppStrings.of(context).feature('Viktigt'),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _groupCard(BuildContext context, List<AssistantTask> items) {
    final item = items.first;
    final date = item.startsAt?.toLocal();
    final material = MaterialLocalizations.of(context);
    final important = items.any((task) => task.isImportant);
    return Card(
      key: ValueKey('assistant-task-group-${item.context.id}:${item.eventId}'),
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: _taskBorder(context, important),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: ValueKey(
              'assistant-group-header-${item.context.id}:${item.eventId}',
            ),
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            title: Text(
              [
                item.context.clubName,
                if (item.context.teamName != null) item.context.teamName!,
              ].join(' · '),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Text(
                  item.eventTitle ?? 'Aktivitet',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (date != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${material.formatShortDate(date)} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${items.length} saker att hantera',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (var index = 0; index < items.length; index++) ...[
            _card(context, items[index], grouped: true),
            if (index < items.length - 1)
              const Divider(height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context,
    AssistantTask item, {
    bool grouped = false,
  }) {
    final date = item.startsAt?.toLocal();
    final observed = item.generatedAt.toLocal();
    final material = MaterialLocalizations.of(context);
    final expanded = _expandedKey == item.key;
    final canOrganize =
        widget.overview is AssistantTaskStateServices &&
        !item.stale &&
        !item.isClubDuty &&
        !_opening;
    final title =
        item.task.kind == 'missing_callups' ||
            item.isMatchFollowup ||
            item.isInbox ||
            item.overlappingEvent != null
        ? item.task.title
        : '${_localizedAssistantTitle(context, item)} (${item.task.count})';
    return Card(
      margin: grouped ? EdgeInsets.zero : const EdgeInsets.only(bottom: 16),
      elevation: 0,
      color: grouped ? Colors.transparent : null,
      shape: grouped
          ? const RoundedRectangleBorder()
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: _taskBorder(context, item.isImportant),
            ),
      key: ValueKey('assistant-task-${item.key}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            key: ValueKey('assistant-expand-${item.key}'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            title: Padding(
              padding: EdgeInsets.only(bottom: grouped ? 0 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.isImportant) _importantLabel(context),
                  Semantics(
                    header: true,
                    child: Text(
                      grouped
                          ? title
                          : item.isInbox
                          ? AppStrings.of(context).feature('Inkorgen')
                          : [
                                  item.context.clubName,
                                  if (item.context.teamName != null)
                                    item.context.teamName!,
                                ].join(' · ') +
                                (item.isPersonalConflict
                                    ? '\n↔ ${item.eventContextLabel(item.overlappingEvent!.id)}'
                                    : ''),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: grouped ? FontWeight.w600 : FontWeight.bold,
                        color: grouped
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            subtitle: grouped
                ? item.overlappingEvent == null
                      ? null
                      : Text(
                          '↔ ${item.overlappingEvent!.title}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.eventTitle ?? 'Aktivitet',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.overlappingEvent != null)
                        Text(
                          '↔ ${item.overlappingEvent!.title}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (date != null) const SizedBox(height: 6),
                      if (date != null)
                        Text(
                          '${material.formatShortDate(date)} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                    ],
                  ),
            trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            onTap: () =>
                setState(() => _expandedKey = expanded ? null : item.key),
          ),
          if (item.stale)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                AppStrings.of(
                  context,
                ).feature('Sparade uppgifter – uppdatera före åtgärd.'),
              ),
            ),
          if (item.task.assistantStatus == 'snoozed' &&
              item.task.snoozedUntil != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '${AppStrings.of(context).isSwedish ? 'Uppskjutet till' : 'Snoozed until'} ${material.formatShortDate(item.task.snoozedUntil!.toLocal())} '
                '${material.formatTimeOfDay(TimeOfDay.fromDateTime(item.task.snoozedUntil!.toLocal()))}',
              ),
            ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.task.kind == 'unfinished_preparation' &&
                      widget.preparation != null)
                    AssistantPreparationChecklist(
                      key: ValueKey('assistant-checklist-${item.key}'),
                      eventId: item.eventId,
                      services: widget.preparation!,
                      loadEvent: widget.loadEvent,
                      allowEdit:
                          !item.stale &&
                          !_opening &&
                          item.context.can('event.logistics'),
                      onChanged: _refresh,
                    ),
                  Text(AppStrings.of(context).feature('Varför visas detta?')),
                  Text(_localizedAssistantExplanation(context, item)),
                  if (item.overlappingEvent == null &&
                      item.startsAt != null &&
                      item.endsAt != null)
                    Text(_eventInterval(context, item.startsAt!, item.endsAt!)),
                  if (item.overlappingEvent != null) ...[
                    for (final event in [
                      item.eventDetails,
                      item.overlappingEvent,
                    ].whereType<EventDetails>())
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(item.eventContextLabel(event.id)),
                            if (item.isPersonalConflict)
                              Text(
                                (event.id == item.eventId
                                            ? item.response
                                            : item.overlappingResponse) ==
                                        'accepted'
                                    ? 'Ditt svar: Kommer'
                                    : 'Ditt svar: Obesvarat',
                              ),
                            Text(
                              _eventInterval(
                                context,
                                event.startsAt,
                                event.endsAt,
                              ),
                            ),
                            Text(
                              [event.locationName, event.locationPitch]
                                      .whereType<String>()
                                      .where((s) => s.isNotEmpty)
                                      .join(' · ')
                                      .isEmpty
                                  ? 'Plats saknas'
                                  : [event.locationName, event.locationPitch]
                                        .whereType<String>()
                                        .where((s) => s.isNotEmpty)
                                        .join(' · '),
                            ),
                          ],
                        ),
                      ),
                    Text(
                      AppStrings.of(context).feature(
                        'Avsiktlig överlappning avfärdar bara detta aktivitetspar i din egen lista. Du kan återställa det under Arkiverat.',
                      ),
                    ),
                  ],
                  if (_remindsHere(item) ||
                      (item.task.assistantStatus == 'active' &&
                          widget.overview is AssistantTaskFeedbackServices))
                    Wrap(
                      spacing: 8,
                      children: [
                        if (_remindsHere(item))
                          TextButton(
                            onPressed: item.stale || _opening
                                ? null
                                : () => _open(item),
                            child: Text(
                              AppStrings.of(
                                context,
                              ).feature('Öppna aktiviteten'),
                            ),
                          ),
                        if (item.task.assistantStatus == 'active' &&
                            !item.isClubDuty &&
                            widget.overview is AssistantTaskFeedbackServices)
                          TextButton(
                            key: ValueKey('assistant-not-helpful-${item.key}'),
                            onPressed: canOrganize
                                ? () => _giveFeedback(item)
                                : null,
                            child: Text(
                              AppStrings.of(context).feature('Inte till hjälp'),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Text(
                    item.isInbox
                        ? '${AppStrings.of(context).isSwedish ? 'Källa: din inkorg.' : 'Source: your inbox.'} '
                              '${AppStrings.of(context).isSwedish ? 'Skickat' : 'Sent'} ${material.formatShortDate(observed)} '
                              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(observed))}.'
                        : item.task.kind.startsWith('team_representation')
                        ? '${AppStrings.of(context).isSwedish ? 'Källa: lagets trupp och representationer.' : 'Source: team roster and representations.'} '
                              '${AppStrings.of(context).isSwedish ? 'Hämtat' : 'Retrieved'} ${material.formatShortDate(observed)} '
                              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(observed))}.'
                        : item.isClubDuty
                        ? '${AppStrings.of(context).isSwedish ? 'Källa: klubbens styrelse, ekonomi och ansökningar.' : 'Source: club board, finances and applications.'} '
                              '${AppStrings.of(context).isSwedish ? 'Hämtat' : 'Retrieved'} ${material.formatShortDate(observed)} '
                              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(observed))}.'
                        : '${AppStrings.of(context).isSwedish ? 'Källa: lagets kalender, kallelser, förberedelselistor och uppföljning.' : 'Source: team calendar, invitations, preparation lists and follow-up.'} '
                              '${AppStrings.of(context).isSwedish ? 'Hämtat' : 'Retrieved'} ${material.formatShortDate(observed)} '
                              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(observed))}.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: AppStrings.of(context).feature(item.actionLabel),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: const Size(0, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: item.stale || _opening
                          ? null
                          : () {
                              if (item.task.kind == 'unfinished_preparation' &&
                                  widget.preparation != null &&
                                  !expanded) {
                                setState(() => _expandedKey = item.key);
                              } else if (_remindsHere(item)) {
                                _remind(item);
                              } else {
                                _open(item);
                              }
                            },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item.isPersonalConflict
                              ? AppStrings.of(context).feature('Hantera')
                              : item.overlappingEvent != null
                              ? AppStrings.of(context).feature('Ändra tid')
                              : _remindsHere(item)
                              ? AppStrings.of(context).feature('Påminn…')
                              : AppStrings.of(context).feature('Åtgärda'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ),
                if (item.task.assistantStatus == 'active' &&
                    !item.isClubDuty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: PopupMenuButton<int>(
                      tooltip: AppStrings.of(context).feature('Skjut upp'),
                      enabled: canOrganize,
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              AppStrings.of(context).feature('Skjut upp'),
                              style: TextStyle(
                                fontSize: 12,
                                color: canOrganize
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).disabledColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      onSelected: (minutes) =>
                          _setDisposition(item, 'snoozed', minutes: minutes),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 60,
                          child: Text(
                            AppStrings.of(context).feature('Om en timme'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 1440,
                          child: Text(
                            AppStrings.of(context).feature('Om ett dygn'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 10080,
                          child: Text(
                            AppStrings.of(context).feature('Om en vecka'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Tooltip(
                      message: item.overlappingEvent != null
                          ? AppStrings.of(
                              context,
                            ).feature('Avsiktlig överlappning')
                          : AppStrings.of(context).feature('Arkivera'),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: canOrganize
                            ? () => _setDisposition(item, 'archived')
                            : null,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            item.overlappingEvent != null
                                ? AppStrings.of(
                                    context,
                                  ).feature('Avsiktlig\növerlappning')
                                : AppStrings.of(context).feature('Arkivera'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextButton(
                      onPressed: canOrganize
                          ? () => _setDisposition(item, 'active')
                          : null,
                      child: Text(AppStrings.of(context).feature('Återställ')),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _eventInterval(BuildContext context, DateTime start, DateTime end) {
    final material = MaterialLocalizations.of(context);
    String stamp(DateTime value) =>
        '${material.formatShortDate(value.toLocal())} '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(value.toLocal()))}';
    return '${stamp(start)}–${stamp(end)}';
  }
}

String _newKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
