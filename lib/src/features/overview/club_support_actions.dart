import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/localization/board_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';

// Tacticsboard's team seats from decision package 14 (the Klubb page and the
// locked dialog), exported here so the parts of teamzone_app.dart see them.
export 'package:teamzone_app/src/features/tacticsboard_seats/club_tacticsboard_seats_page.dart';
export 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_seats.dart'
    show ClubTacticsboardSeatServices;
export 'package:teamzone_app/src/core/localization/tacticsboard_seat_strings.dart';
export 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_locked_dialog.dart';

/// Supportens åtgärder (decision package 14, ROL-10): what TeamZone's
/// support has done in the club, with the reason. Club admins also get a
/// notification for each. Not who in support did it.
abstract interface class ClubSupportActionServices {
  Future<List<ClubSupportAction>> listClubSupportActions(String clubId);
}

class ClubSupportAction {
  const ClubSupportAction({
    required this.id,
    required this.occurredAt,
    required this.action,
    this.reason,
    this.person,
    this.office,
    this.changeAction,
  });

  factory ClubSupportAction.fromJson(Map<String, dynamic> json) =>
      ClubSupportAction(
        id: json['id'] as String,
        occurredAt: DateTime.parse(json['occurred_at'] as String).toLocal(),
        action: json['action'] as String? ?? '',
        reason: json['reason'] as String?,
        person: json['person'] as String?,
        office: json['office'] as String?,
        changeAction: json['change_action'] as String?,
      );

  final String id;
  final DateTime occurredAt;

  /// club_admin_granted, club_admin_removed, board_change_applied or
  /// board_change_cancelled.
  final String action;
  final String? reason;
  final String? person;
  final String? office;

  /// The board change's own action, 'grant' or 'revoke'.
  final String? changeAction;
}

Future<List<ClubSupportAction>> fetchClubSupportActions(
  SupabaseClient client,
  String clubId,
) async {
  final value = await client
      .schema('api')
      .rpc<Object?>(
        'list_club_support_actions',
        params: {'target_club_id': clubId},
      )
      .timeout(const Duration(seconds: 15));
  if (value is! List) {
    throw const FormatException('Invalid club support actions.');
  }
  return value
      .whereType<Map<String, dynamic>>()
      .map(ClubSupportAction.fromJson)
      .toList(growable: false);
}

class ClubSupportActionsPage extends StatefulWidget {
  const ClubSupportActionsPage({
    super.key,
    required this.clubId,
    required this.services,
  });
  final String clubId;
  final ClubSupportActionServices services;

  @override
  State<ClubSupportActionsPage> createState() => _ClubSupportActionsPageState();
}

class _ClubSupportActionsPageState extends State<ClubSupportActionsPage> {
  late final Future<List<ClubSupportAction>> _actions = widget.services
      .listClubSupportActions(widget.clubId);

  String _title(ClubSupportAction item, AppStrings strings) {
    final board = BoardStrings.of(context);
    final person = item.person ?? '';
    final office = board.office(item.office ?? '');
    final what = switch (item.action) {
      'club_admin_granted' => strings.feature('Ny klubbadmin'),
      'club_admin_removed' => strings.feature('Klubbadmin borttagen'),
      'board_change_applied' => strings.feature('Styrelseändring genomförd'),
      _ => strings.feature('Styrelseändring avbruten'),
    };
    final who = item.action.startsWith('board_change')
        ? [
            if (item.changeAction == 'revoke')
              strings.feature('Ta bort')
            else
              strings.feature('Lägg till'),
            office,
            person,
          ].where((part) => part.trim().isNotEmpty).join(' ')
        : person;
    return who.isEmpty ? what : '$what: $who';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final locale = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.feature('Supportens åtgärder'))),
      body: FutureBuilder<List<ClubSupportAction>>(
        future: _actions,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            AppErrors.caught('club_support_actions.load', snapshot.error!);
            return Center(
              child: Text(
                strings.feature('Supportens åtgärder kunde inte hämtas.'),
              ),
            );
          }
          final actions = snapshot.data ?? const <ClubSupportAction>[];
          return ListView(
            key: const ValueKey('club-support-actions'),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                strings.feature(
                  'Här ser du vad TeamZones support har gjort i klubben och varför. Klubbadmins får en notis varje gång.',
                ),
              ),
              const SizedBox(height: 12),
              if (actions.isEmpty)
                Text(
                  strings.feature('Supporten har inte ändrat något i klubben.'),
                ),
              for (final item in actions)
                Card(
                  key: ValueKey('club-support-action-${item.id}'),
                  child: ListTile(
                    leading: const Icon(Icons.support_agent),
                    title: Text(_title(item, strings)),
                    subtitle: Text(
                      [
                        '${locale.formatMediumDate(item.occurredAt)} '
                            '${locale.formatTimeOfDay(TimeOfDay.fromDateTime(item.occurredAt))}',
                        if (item.reason?.trim().isNotEmpty == true)
                          '${strings.feature('Motivering')}: ${item.reason}',
                      ].join('\n'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
