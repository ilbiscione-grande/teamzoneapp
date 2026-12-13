import 'package:teamzone_app/src/features/calendar/booking_management_services.dart';
import '../features/calendar/event_identity.dart';
import 'package:teamzone_app/src/features/calendar/event_booking_management.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/account_presence.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/offline/offline_reads.dart';
import 'package:teamzone_app/src/core/offline/offline_strip.dart';
import 'package:teamzone_app/src/core/identity/auth_entry_services.dart';
import 'package:teamzone_app/src/core/identity/session_persistence.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/localization/board_strings.dart';
import 'package:teamzone_app/src/core/localization/economy_strings.dart';
import 'package:teamzone_app/src/core/localization/swedish_genitive.dart';
import 'package:teamzone_app/src/core/preferences/calendar_preferences.dart';
import 'package:teamzone_app/src/core/preferences/language_preferences.dart';
import 'package:teamzone_app/src/core/preferences/navigation_preferences.dart';
import 'package:teamzone_app/src/core/supabase/measured_rpc.dart';
import 'package:teamzone_app/src/core/push/push_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/app/product_route_contract.dart';
// attendance-export:hook (temporary laget.se export)
import 'package:teamzone_app/src/features/attendance_export/attendance_export.dart';
import 'package:teamzone_app/src/features/calendar/calendar_models.dart';
import 'package:teamzone_app/src/features/calendar/calendar_services.dart';
import 'package:teamzone_app/src/features/calendar/callup_reminders.dart';
import 'package:teamzone_app/src/features/messaging/contact_threads.dart';
import 'package:teamzone_app/src/features/messaging/match_pool.dart';
import 'package:teamzone_app/src/features/calendar/event_referees.dart';
import 'package:teamzone_app/src/features/calendar/referee_home.dart';
import 'package:teamzone_app/src/features/calendar/club_referees.dart';
import 'package:teamzone_app/src/features/calendar/followup_models.dart';
import 'package:teamzone_app/src/features/calendar/preparation_models.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_identity.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_tasks.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_task_preferences.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_task_feedback.dart';
import 'package:teamzone_app/src/features/support/support_club_services.dart';
import 'package:teamzone_app/src/features/support/support_admin_services.dart';
import 'package:teamzone_app/src/features/support/support_admins_tab.dart';
import 'package:teamzone_app/src/features/support/support_clubs_tab.dart';
import 'package:teamzone_app/src/features/support/support_usage_services.dart';
import 'package:teamzone_app/src/features/support/support_cases_layout.dart';
import 'package:teamzone_app/src/features/support/support_log_services.dart';
import 'package:teamzone_app/src/features/support/support_log_tab.dart';
import 'package:teamzone_app/src/core/localization/support_log_strings.dart';
import 'package:teamzone_app/src/features/support/support_tacticsboard_services.dart';
import 'package:teamzone_app/src/features/support/support_tacticsboard_tab.dart';
import 'package:teamzone_app/src/features/support/support_usage_tab.dart';
import 'package:teamzone_app/src/core/localization/support_tacticsboard_strings.dart';
import 'package:teamzone_app/src/core/localization/support_strings.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_task_badge.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_queue.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_presentation.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_policy.dart';
import 'package:teamzone_app/src/features/assistant_coach/assistant_specialist_registry.dart';
import 'package:teamzone_app/src/features/billing/billing_models.dart';
import 'package:teamzone_app/src/features/billing/billing_services.dart';
import 'package:teamzone_app/src/features/board/board_models.dart';
import 'package:teamzone_app/src/features/board/board_services.dart';
import 'package:teamzone_app/src/features/leader_groups/leader_group_models.dart';
import 'package:teamzone_app/src/features/leader_groups/leader_group_services.dart';
import 'package:teamzone_app/src/features/workspaces/module_services.dart';
import 'package:teamzone_app/src/features/team_development/team_development_services.dart';
import 'package:teamzone_app/src/features/team_development/session_effort_services.dart';
import 'package:teamzone_app/src/features/team_development/team_survey_services.dart';
import 'package:teamzone_app/src/features/team_development/survey_delete_confirm.dart';
import 'package:teamzone_app/src/features/team_development/player_talk_page.dart';
import 'package:teamzone_app/src/features/team_development/player_talks_view.dart';
import 'package:teamzone_app/src/features/team_development/player_development_services.dart';
import 'package:teamzone_app/src/core/handoff/webtools_handoff.dart';
import 'package:teamzone_app/src/core/share/system_share.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/roster/player_attributes_services.dart';
import 'package:teamzone_app/src/features/match_workspace/lineup_suggestion_services.dart';
import 'package:teamzone_app/src/features/match_workspace/match_plan_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/reporting_queue.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_profile.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_response_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/report_strip.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_review.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_summary.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review_pdf.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_windows.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_play_idea.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_guide.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/tactics_board_thumbnail.dart';
import 'package:teamzone_app/src/features/training/training_services.dart';
import 'package:teamzone_app/src/features/economy/economy_models.dart';
import 'package:teamzone_app/src/features/economy/economy_services.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart';
import 'package:teamzone_app/src/features/economy/travel_claims_page.dart';
import 'package:teamzone_app/src/features/economy/club_packages.dart';
import 'package:teamzone_app/src/features/contracts/contract_commitments_card.dart';
import 'package:teamzone_app/src/features/contracts/contracts_page.dart';
import 'package:teamzone_app/src/features/contracts/my_contracts_page.dart';
import 'package:teamzone_app/src/features/overview/overview_models.dart';
import 'package:teamzone_app/src/features/overview/overview_services.dart';
import 'package:teamzone_app/src/features/overview/club_support_actions.dart';
import 'package:teamzone_app/src/features/overview/booking_approvals_sheet.dart';
import 'package:teamzone_app/src/features/tournaments/tournaments.dart';
import 'package:teamzone_app/src/features/publication/editorial_models.dart';
import 'package:teamzone_app/src/features/publication/editorial_services.dart';
import 'package:teamzone_app/src/features/messaging/messaging_models.dart';
import 'package:teamzone_app/src/features/messaging/messaging_services.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match/match_services.dart';
import 'package:teamzone_app/src/features/membership/club_fees.dart';
import 'package:teamzone_app/src/features/membership/club_register.dart';
import 'package:teamzone_app/src/features/membership/club_register_add.dart';
import 'package:teamzone_app/src/features/membership/membership_models.dart';
import 'package:teamzone_app/src/features/membership/membership_services.dart';
import 'package:teamzone_app/src/features/legal/legal_models.dart';
import 'package:teamzone_app/src/features/legal/legal_services.dart';
import 'package:teamzone_app/src/features/account/profile_models.dart';
import 'package:teamzone_app/src/features/account/profile_services.dart';
import 'package:teamzone_app/src/features/roster/roster_models.dart';
import 'package:teamzone_app/src/features/roster/roster_services.dart';
import 'package:teamzone_app/src/shared/layout/app_breakpoints.dart';
import 'package:teamzone_app/src/shared/async/async_data_controller.dart';
import 'package:teamzone_app/src/shared/connectivity/browser_online_signals.dart';
import 'package:teamzone_app/src/shared/forms/app_form_controller.dart';
import 'package:teamzone_app/src/shared/lists/app_list_controller.dart';
import 'package:teamzone_app/src/shared/theme/app_theme.dart';
import 'package:teamzone_app/src/shared/widgets/app_states.dart';
import 'package:teamzone_app/src/shared/widgets/dialog_controllers.dart';
import 'package:teamzone_app/src/shared/widgets/browser_offline_notice.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';

part 'product_shell.dart';
part 'product_routes.dart';
part 'navigation_panel.dart';
part '../features/account/profile_settings_surface.dart';
part '../features/account/my_zone_page.dart';
part '../features/account/my_profile.dart';
part '../features/account/contact_change_requests.dart';
part '../features/account/address_privacy_settings.dart';
part '../features/account/member_contact.dart';
part '../features/account/member_card.dart';
part '../features/account/club_colors.dart';
part '../features/account/person_statistics.dart';
part '../features/publication/team_event_visibility_surface.dart';
part '../features/assistant_coach/assistant_coach_entry.dart';
part '../features/assistant_coach/assistant_event_time_dialog.dart';
part '../features/auth/auth_surfaces.dart';
part '../features/auth/auth_style.dart';
part '../features/auth/invitation_flow.dart';
part '../features/auth/support_admin_surface.dart';
part '../features/support/support_site.dart';
part '../features/legal/legal_acceptance_surface.dart';
part '../features/billing/billing_surface.dart';
part '../features/board/board_surface.dart';
part '../features/leader_groups/leader_groups_surface.dart';
part '../features/leader_groups/leader_group_meetings.dart';
part '../features/calendar/calendar_surface.dart';
part '../features/calendar/calendar_agenda.dart';
part '../features/calendar/calendar_month.dart';
part '../features/calendar/calendar_week.dart';
part '../features/calendar/calendar_day.dart';
part '../features/calendar/event_details_page.dart';
part '../features/calendar/event_details_cards.dart';
part '../features/calendar/event_followup.dart';
part '../features/calendar/event_participants.dart';
part '../features/calendar/event_preparation.dart';
part '../features/economy/economy_surface.dart';
part '../features/match/match_mode_page.dart';
part '../features/roster/team_roles.dart';
part '../features/roster/team_settings_tab.dart';
part '../features/roster/leader_permissions.dart';
part '../features/roster/roster_access_badges.dart';
part '../features/roster/team_person_details.dart';
part '../features/roster/intake_surface.dart';
part '../features/roster/invitation_admin_sheet.dart';
part '../features/match/match_result_card.dart';
part '../features/match/written_report_card.dart';
part '../features/messaging/inbox_surface.dart';
part '../features/messaging/inbox_cards.dart';
part '../features/overview/overview_surface.dart';
part '../features/overview/club_home_surface.dart';
part '../features/overview/club_admin_surface.dart';
part '../features/overview/club_register_surface.dart';
part '../features/overview/club_register_roles.dart';
part '../features/overview/club_register_add_person.dart';
part '../features/overview/club_codes_surface.dart';
part '../features/overview/club_fees_surface.dart';
part '../features/overview/club_fee_editor_surface.dart';
part '../features/overview/club_fee_payments_surface.dart';
part '../features/overview/my_club_fees_surface.dart';
part '../features/overview/club_families_surface.dart';
part '../features/overview/home_event_cards.dart';
part '../features/publication/editorial_surface.dart';
part '../features/publication/publication_management_surface.dart';
part '../features/publication/publication_self_service_surface.dart';
part '../features/publication/domain_management_surface.dart';
part '../features/roster/roster_surface.dart';
part '../features/roster/roster_age_filter.dart';
part '../features/roster/roster_position_groups.dart';
part '../features/roster/roster_player_menu.dart';
part '../features/roster/team_statistics_view.dart';
part '../features/roster/team_overview_cards.dart';
part '../features/roster/person_profile_cards.dart';
part '../features/workspaces/workspaces_surface.dart';
part '../features/workspaces/module_shell.dart';
part '../features/match_workspace/match_module.dart';
part '../features/team_development/team_development_module.dart';
part '../features/team_development/team_development_season.dart';
part '../features/team_development/team_development_seasons.dart';
part '../features/team_development/team_development_home.dart';
part '../features/team_development/team_development_planner.dart';
part '../features/team_development/team_development_plan_panel.dart';
part '../features/team_development/team_development_timeline.dart';
part '../features/team_development/season_calendar_row.dart';
part '../features/team_development/season_calendar_dialogs.dart';
part '../features/team_development/team_development_calendar.dart';
part '../features/team_development/team_development_calendar_days.dart';
part '../features/team_development/team_development_activities.dart';
part '../features/team_development/team_development_goals.dart';
part '../features/team_development/team_development_editors.dart';
part '../features/team_development/team_development_checkins.dart';
part '../features/team_development/team_development_play.dart';
part '../features/team_development/development_plan_head.dart';
part '../features/team_development/team_development_block_exercises.dart';
part '../features/team_development/team_development_load.dart';
part '../features/team_development/team_development_markdown.dart';
part '../features/team_development/session_effort_card.dart';
part '../features/roster/player_attributes_tab.dart';
part '../features/roster/player_foot_card.dart';
part '../features/roster/player_attribute_help.dart';
part '../features/match_workspace/match_lineup_suggestion.dart';
part '../features/team_development/team_development_injuries.dart';
part '../features/team_development/player_injury_card.dart';
part '../features/team_development/team_development_kpi_matches.dart';
part '../features/team_development/team_development_templates.dart';
part '../features/team_development/team_development_model_start.dart';
part '../features/team_development/team_development_sharing.dart';
part '../features/team_development/team_development_suggestion.dart';
part '../features/team_development/team_development_shared_view.dart';
part '../features/team_development/team_development_surveys.dart';
part '../features/team_development/team_survey_editor.dart';
part '../features/team_development/team_survey_sharing.dart';
part '../features/team_development/team_survey_results.dart';
part '../features/team_development/player_survey_answers.dart';
part '../features/team_development/team_survey_share_sheet.dart';
part '../features/team_development/team_survey_statistics.dart';
part '../features/team_development/my_team_surveys.dart';
part '../features/training/training_module.dart';
part '../features/team_development/player_development_module.dart';
part '../features/training/training_session_page.dart';
part '../features/training/training_block_players.dart';
part '../features/training/training_player_panel.dart';
part '../features/training/training_program.dart';
part '../features/training/training_guide.dart';
part '../features/training/training_pass_dialogs.dart';
part '../features/training/training_mobile.dart';
part '../features/training/training_exercise_mobile.dart';
part '../features/training/training_overview_mobile.dart';
part '../features/training/training_program_exercise.dart';
part '../features/training/training_program_preparation.dart';
part '../features/training/training_session_overview.dart';
part '../features/training/training_block_dialog.dart';
part '../features/training/training_summary.dart';
part '../features/training/training_evaluation.dart';
part '../features/training/training_season.dart';
part '../features/match_workspace/match_squad.dart';
part '../features/match_workspace/match_page.dart';
part '../features/match_workspace/match_lineup_editor.dart';
part '../features/match_workspace/match_lineup_parts.dart';
part '../features/match_workspace/match_pitch.dart';
part '../features/match_workspace/match_live_view.dart';
part '../features/match_workspace/match_live_parts.dart';
part '../features/match_workspace/match_live_sheet.dart';
part '../features/match_workspace/match_location_pitch.dart';
part '../features/match_workspace/match_live_counters.dart';
part '../features/match_workspace/match_live_counter_state.dart';
part '../features/match_workspace/match_live_queue.dart';
part '../features/match_workspace/match_live_pitch_mode.dart';
part '../features/match_workspace/match_analysis_view.dart';
part '../features/match_workspace/match_analysis_parts.dart';
part '../features/match_workspace/match_live_public.dart';
part '../features/match_workspace/analysis_live_phase.dart';
part '../features/match_workspace/analysis_live_view.dart';
part '../features/match_workspace/analysis_observe.dart';
part '../features/match_workspace/analysis_sheets.dart';
part '../features/match_workspace/analysis_log.dart';
part '../features/match_workspace/analysis_picture.dart';
part '../features/match_workspace/analysis_tactics.dart';
part '../features/match_workspace/analysis_response_editor.dart';
part '../features/match_workspace/analysis_adjustment_sheet.dart';
part '../features/match_workspace/analysis_adjustment_cards.dart';
part '../features/match_workspace/analysis_summary_view.dart';
part '../features/match_workspace/analysis_review_view.dart';
part '../features/match_workspace/analysis_window_view.dart';
part '../features/match_workspace/analysis_play_idea_view.dart';
part '../features/match_workspace/analysis_guide_view.dart';
part '../features/publication/team_live_reporting_tile.dart';
part '../features/roster/club_permissions_surface.dart';
part '../features/match_workspace/match_workspace_page.dart';
part '../features/match_workspace/match_plan_editor.dart';
part '../features/match_workspace/match_plan_summary.dart';
part '../features/match_workspace/match_plan_links.dart';
part '../features/match_workspace/match_plan_parts.dart';
part '../features/match_workspace/match_plan_section_card.dart';

class TeamZoneApp extends StatefulWidget {
  const TeamZoneApp({
    required this.environment,
    required this.services,
    this.locale,
    this.supportSite = false,
    super.key,
  });

  final AppEnvironment environment;
  final AppServices services;
  final Locale? locale;

  /// The support site (support.teamzoneapp.se): after sign-in only the
  /// support page, for support administrators.
  final bool supportSite;

  @override
  State<TeamZoneApp> createState() => _TeamZoneAppState();
}

class _TeamZoneAppState extends State<TeamZoneApp> {
  late SessionStatus _sessionStatus;
  StreamSubscription<SessionStatus>? _sessionSubscription;
  StreamSubscription<AuthEntryEvent>? _authEntrySubscription;
  StreamSubscription<Uri>? _invitationLinkSubscription;
  bool _recoveringPassword = false;
  bool _signingOut = false;
  bool _sessionEnded = false;
  String? _pendingInvitationToken;
  bool _showInvitationSignIn = false;
  // Who the invitation is for, so sign-in opens with the address filled in
  // and as create account when no account uses it.
  InvitationPreview? _invitationSignInFor;
  // The invitation is accepted by itself once signed in: the person started
  // signing in or creating an account from it, possibly in another tab
  // opened by the verification e-mail.
  bool _resumeInvitation = false;
  // Session status the automatic accept was last given for: once per sign-in.
  SessionStatus? _autoClaimGivenFor;
  static const _pendingInvitationKey = 'teamzone.pending_invitation';
  AppColorTheme _colorTheme = AppColorTheme.green;
  ThemeMode _themeMode = ThemeMode.system;
  FifthSlot? _fifthSlot;
  AppLanguage _language = AppLanguage.system;
  bool _languageChosen = false;
  bool _savingLanguage = false;

  // Web: the root navigator keeps its key while the app key is the same, so
  // a theme or preference change does not rebuild the signed-in app from
  // scratch (which repeated the start-up checks). A new app key (sign-in,
  // sign-out, invitation) still starts over.
  GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
  String? _rootNavigatorKeyFor;

  @override
  void initState() {
    super.initState();
    _sessionStatus = widget.services.identity.sessionStatus;
    unawaited(_loadColorTheme());
    unawaited(_loadFifthSlot());
    unawaited(_loadLanguage());
    _pendingInvitationToken = invitationTokenFromUri(
      Uri.tryParse(WidgetsBinding.instance.platformDispatcher.defaultRouteName),
    );
    if (kIsWeb) {
      _pendingInvitationToken ??= invitationTokenFromUri(Uri.base);
    }
    if (_pendingInvitationToken == null) unawaited(_restoreInvitation());
    _sessionSubscription = widget.services.identity.sessionChanges.listen((
      status,
    ) {
      if (!mounted) return;
      setState(() {
        if (_sessionStatus == SessionStatus.authenticated &&
            status == SessionStatus.unauthenticated &&
            !_signingOut) {
          _sessionEnded = true;
        }
        _sessionStatus = status;
        if (status != SessionStatus.authenticated) _autoClaimGivenFor = null;
        if (status == SessionStatus.authenticated) _sessionEnded = false;
        if (status == SessionStatus.authenticated) {
          _showInvitationSignIn = false;
        }
      });
    });
    _authEntrySubscription = widget.services.authEntry.entryEvents.listen((
      event,
    ) {
      if (event == AuthEntryEvent.passwordRecovery && mounted) {
        setState(() => _recoveringPassword = true);
      }
    });
    _invitationLinkSubscription = AppLinks().uriLinkStream.listen((uri) {
      final token = invitationTokenFromUri(uri);
      if (token != null && mounted) {
        setState(() {
          _pendingInvitationToken = token;
          _showInvitationSignIn = false;
        });
      }
    }, onError: (_) {});
  }

  Future<void> _loadColorTheme() async {
    final persistence = widget.services.themePersistence;
    final id = await persistence.readColorThemeId();
    final mode = await persistence.readBrightnessMode();
    if (!mounted) return;
    setState(() {
      _colorTheme = AppColorTheme.fromId(id);
      _themeMode = ThemeMode.values.firstWhere(
        (value) => value.name == mode,
        orElse: () => ThemeMode.system,
      );
    });
  }

  Future<void> _loadFifthSlot() async {
    final slot = await widget.services.navigationPreferences.readFifthSlot();
    if (mounted) setState(() => _fifthSlot = slot);
  }

  Future<void> _setFifthSlot(FifthSlot? slot) async {
    setState(() => _fifthSlot = slot);
    await widget.services.navigationPreferences.writeFifthSlot(slot);
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await widget.services.themePersistence.writeBrightnessMode(mode.name);
  }

  Future<void> _loadLanguage() async {
    try {
      final language = await widget.services.languagePreferences.readLanguage();
      if (mounted && !_languageChosen) setState(() => _language = language);
    } catch (error) {
      AppErrors.caught('teamzone_app.loadLanguage', error);
    }
  }

  Future<bool> _setLanguage(AppLanguage language) async {
    if (_savingLanguage) return true;
    setState(() {
      _languageChosen = true;
      _language = language;
      _savingLanguage = true;
    });
    try {
      await widget.services.languagePreferences.writeLanguage(language);
      return true;
    } catch (error) {
      AppErrors.caught('teamzone_app.saveLanguage', error);
      return false;
    } finally {
      if (mounted) setState(() => _savingLanguage = false);
    }
  }

  Future<void> _setColorTheme(AppColorTheme colorTheme) async {
    setState(() => _colorTheme = colorTheme);
    await widget.services.themePersistence.writeColorThemeId(colorTheme.id);
  }

  @override
  void dispose() {
    unawaited(_sessionSubscription?.cancel());
    unawaited(_authEntrySubscription?.cancel());
    unawaited(_invitationLinkSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.light(_colorTheme);
    final darkTheme = AppTheme.dark(_colorTheme);
    final invitationToken = _pendingInvitationToken;
    final root = _recoveringPassword
        ? _ResetPasswordScreen(
            authEntry: widget.services.authEntry,
            onComplete: () => setState(() => _recoveringPassword = false),
          )
        : invitationToken != null && !_showInvitationSignIn
        ? _InvitationFlow(
            token: invitationToken,
            authenticated: _sessionStatus == SessionStatus.authenticated,
            roster: widget.services.roster,
            takeAutoClaim: () {
              if (!_resumeInvitation ||
                  _sessionStatus != SessionStatus.authenticated ||
                  _autoClaimGivenFor == SessionStatus.authenticated) {
                return false;
              }
              _autoClaimGivenFor = SessionStatus.authenticated;
              return true;
            },
            onAuthenticate: (preview) {
              unawaited(_keepInvitation(invitationToken));
              setState(() {
                _showInvitationSignIn = true;
                _invitationSignInFor = preview;
                _resumeInvitation = true;
              });
            },
            onComplete: _endInvitation,
            onCancel: _endInvitation,
            onSignOut: _signOut,
          )
        : _sessionStatus == SessionStatus.authenticated
        ? _LegalBootstrap(
            legal: widget.services.legal,
            onSignOut: _signOut,
            child: widget.supportSite
                ? _SupportSiteShell(
                    services: widget.services,
                    onSignOut: _signOut,
                  )
                : _ContextBootstrap(
                    services: widget.services,
                    matchSpaceV2: widget.environment.matchSpaceV2,
                    onSignOut: _signOut,
                  ),
          )
        : _SignInScreen(
            identity: widget.services.identity,
            authEntry: widget.services.authEntry,
            environment: widget.environment,
            isConfigured: widget.services.isConfigured,
            sessionEnded: _sessionEnded,
            initialEmail: invitationToken != null && _showInvitationSignIn
                ? _invitationSignInFor?.recipientEmail
                : null,
            startCreatingAccount:
                invitationToken != null &&
                _showInvitationSignIn &&
                _invitationSignInFor?.recipientEmail != null &&
                _invitationSignInFor?.accountExists == false,
            invited: invitationToken != null && _showInvitationSignIn,
            invitationToken:
                invitationToken != null &&
                    _showInvitationSignIn &&
                    _invitationSignInFor?.verifiesEmail == true
                ? invitationToken
                : null,
          );

    final appKey = ValueKey(
      '${_sessionStatus.name}:$_recoveringPassword:'
      '${invitationToken != null}:$_showInvitationSignIn',
    );
    if (_rootNavigatorKeyFor != appKey.value) {
      _rootNavigatorKeyFor = appKey.value;
      _rootNavigatorKey = GlobalKey<NavigatorState>();
    }
    final materialApp = kIsWeb
        ? MaterialApp.router(
            key: appKey,
            routerDelegate: _StaticRootRouterDelegate(
              root,
              navigatorKey: _rootNavigatorKey,
            ),
            debugShowCheckedModeBanner: false,
            title: 'TeamZone',
            theme: theme,
            darkTheme: darkTheme,
            themeMode: _themeMode,
            supportedLocales: const [Locale('sv'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            locale: _language.locale ?? widget.locale,
            scrollBehavior: const _TeamZoneScrollBehavior(),
            builder: (_, child) => OfflineStrip(child: child),
          )
        : MaterialApp(
            key: appKey,
            debugShowCheckedModeBanner: false,
            title: 'TeamZone',
            theme: theme,
            darkTheme: darkTheme,
            themeMode: _themeMode,
            supportedLocales: const [Locale('sv'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            locale: _language.locale ?? widget.locale,
            scrollBehavior: const _TeamZoneScrollBehavior(),
            builder: (_, child) => OfflineStrip(child: child),
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => root),
          );
    return AppColorThemeScope(
      colorTheme: _colorTheme,
      onColorThemeChanged: _setColorTheme,
      themeMode: _themeMode,
      onThemeModeChanged: _setThemeMode,
      child: NavigationPreferenceScope(
        fifthSlot: _fifthSlot,
        onFifthSlotChanged: _setFifthSlot,
        child: LanguagePreferenceScope(
          language: _language,
          saving: _savingLanguage,
          onChanged: _setLanguage,
          child: materialApp,
        ),
      ),
    );
  }

  // The invitation survives the trip through the verification e-mail.
  Future<void> _keepInvitation(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pendingInvitationKey, token);
    } catch (error) {
      AppErrors.caught('teamzone_app._keepInvitation', error);
    }
  }

  Future<void> _restoreInvitation() async {
    String? token;
    try {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_pendingInvitationKey);
    } catch (error) {
      AppErrors.caught('teamzone_app._restoreInvitation', error);
    }
    if (token == null || !mounted || _pendingInvitationToken != null) return;
    setState(() {
      _pendingInvitationToken = token;
      _resumeInvitation = true;
    });
  }

  void _endInvitation() {
    setState(() {
      _pendingInvitationToken = null;
      _resumeInvitation = false;
      _invitationSignInFor = null;
    });
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.remove(_pendingInvitationKey))
          .catchError((Object error) {
            AppErrors.caught('teamzone_app._endInvitation', error);
            return false;
          }),
    );
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      try {
        await widget.services.push.unregister();
      } catch (error) {
        AppErrors.caught('teamzone_app._signOut.push', error);
      }
      try {
        // Tactical analysis waiting on this device belongs to this account.
        await clearAnalysisDeviceData();
      } catch (error) {
        AppErrors.caught('teamzone_app._signOut.analysis', error);
      }
      try {
        // So are the answers kept for starting offline.
        await OfflineReads.instance?.clear();
      } catch (error) {
        AppErrors.caught('teamzone_app._signOut.offline', error);
      }
      await widget.services.identity.signOut();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }
}

class _TeamZoneScrollBehavior extends MaterialScrollBehavior {
  const _TeamZoneScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.trackpad,
  };
}

class _StaticRootRouterDelegate extends RouterDelegate<Object>
    with ChangeNotifier {
  _StaticRootRouterDelegate(this.root, {required this.navigatorKey});

  final Widget root;

  /// Owned by the app state: a new delegate per build keeps the navigator.
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [MaterialPage<void>(key: const ValueKey('root'), child: root)],
    onDidRemovePage: (_) {},
  );

  @override
  Future<bool> popRoute() async => false;

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}

class _NotFoundSurface extends StatelessWidget {
  const _NotFoundSurface();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Center(
      child: _StateCard(
        icon: Icons.link_off,
        title: strings.pageNotFound,
        message: strings.linkNotAvailable,
      ),
    );
  }
}

class _StateCard extends AppStateCard {
  const _StateCard({
    required super.icon,
    required super.title,
    required super.message,
    super.action,
  });
}
