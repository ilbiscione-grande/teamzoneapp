import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:teamzone_app/src/core/localization/support_strings.dart';
import 'package:teamzone_app/src/core/localization/tacticsboard_seat_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_seats.dart';

/// A club's Tacticsboard team seats in support's club view (decision package
/// 14, PRD-06): how many, which teams have one, and setting the number. Until
/// the price is set, support gives the seats.
class SupportClubSeatsSection extends StatefulWidget {
  const SupportClubSeatsSection({
    super.key,
    required this.clubId,
    required this.services,
  });
  final String clubId;
  final SupportTacticsboardSeatServices services;

  @override
  State<SupportClubSeatsSection> createState() =>
      _SupportClubSeatsSectionState();
}

class _SupportClubSeatsSectionState extends State<SupportClubSeatsSection> {
  late Future<TacticsboardSeats> _seats = widget.services
      .getClubTacticsboardSeats(widget.clubId);
  bool _saving = false;

  Future<void> _change(TacticsboardSeats current) async {
    final strings = TacticsboardSeatStrings.of(context);
    final support = SupportStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final input = await askTacticsboardSeats(context, current.supportSeats);
    if (input == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final next = await widget.services.setClubTacticsboardSeats(
        clubId: widget.clubId,
        seats: input.seats,
        reason: input.reason,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(strings.seatsSaved(next.seats))),
      );
      if (mounted) setState(() => _seats = Future.value(next));
    } catch (error) {
      final code = tacticsboardSeatRefusal(error);
      if (code == null) AppErrors.caught('support_seats.set', error);
      messenger.showSnackBar(SnackBar(content: Text(support.refusal(code))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = TacticsboardSeatStrings.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<TacticsboardSeats>(
      future: _seats,
      builder: (context, snapshot) {
        final children = <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Text(
              strings.supportHeading,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ];
        if (snapshot.connectionState != ConnectionState.done) {
          children.add(const LinearProgressIndicator());
        } else if (snapshot.hasError) {
          AppErrors.caught('support_seats.load', snapshot.error!);
          children.add(Text(strings.loadFailed));
        } else {
          final seats = snapshot.requireData;
          children.addAll([
            Text(
              strings.supportSeats(seats.seats, seats.used),
              key: const ValueKey('support-club-seats'),
            ),
            for (final team in seats.teams.where((team) => team.assigned))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  team.waiting ? Icons.hourglass_empty : Icons.draw_outlined,
                ),
                title: Text(team.name),
                subtitle: Text(
                  [
                    strings.leaders(team.leaders),
                    if (team.waiting) strings.waiting,
                  ].join(' · '),
                  style: team.overLimit
                      ? TextStyle(color: theme.colorScheme.error)
                      : null,
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('support-club-seats-change'),
                onPressed: _saving ? null : () => _change(seats),
                icon: const Icon(Icons.edit_outlined),
                label: Text(strings.changeSeats),
              ),
            ),
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      },
    );
  }
}

/// The number of seats support gives, and a reason (5–500 characters).
Future<({int seats, String reason})?> askTacticsboardSeats(
  BuildContext context,
  int current,
) {
  final strings = TacticsboardSeatStrings.of(context);
  final support = SupportStrings.of(context);
  final formKey = GlobalKey<FormState>();
  var seats = current;
  var reason = '';
  return showDialog<({int seats, String reason})>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(strings.changeSeats),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.seatsBody),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('support-seats-count'),
              initialValue: '$current',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: strings.seatCount),
              validator: (value) {
                final number = int.tryParse(value ?? '');
                return number == null || number > 500
                    ? strings.seatCountInvalid
                    : null;
              },
              onChanged: (value) => seats = int.tryParse(value) ?? seats,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('support-seats-reason'),
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: support.reasonLabel),
              validator: (value) => (value ?? '').trim().length < 5
                  ? support.reasonTooShort
                  : null,
              onChanged: (value) => reason = value.trim(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(support.cancel),
        ),
        FilledButton(
          key: const ValueKey('support-seats-save'),
          onPressed: () {
            if (formKey.currentState?.validate() != true) return;
            Navigator.pop(dialogContext, (seats: seats, reason: reason));
          },
          child: Text(strings.save),
        ),
      ],
    ),
  );
}

/// Lagplatser on support's Tacticsboard tab: every club with seats, and the
/// teams above the leader limit.
class SupportSeatClubsSection extends StatefulWidget {
  const SupportSeatClubsSection({super.key, required this.services});
  final SupportTacticsboardSeatServices services;

  @override
  State<SupportSeatClubsSection> createState() =>
      _SupportSeatClubsSectionState();
}

class _SupportSeatClubsSectionState extends State<SupportSeatClubsSection> {
  late final Future<List<TacticsboardSeatClub>> _clubs = widget.services
      .listTacticsboardSeatClubs();

  @override
  Widget build(BuildContext context) {
    final strings = TacticsboardSeatStrings.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<List<TacticsboardSeatClub>>(
      future: _clubs,
      builder: (context, snapshot) {
        final Widget body;
        if (snapshot.connectionState != ConnectionState.done) {
          body = const LinearProgressIndicator();
        } else if (snapshot.hasError) {
          AppErrors.caught('support_seat_clubs.load', snapshot.error!);
          body = Text(strings.loadFailed);
        } else {
          final clubs = snapshot.requireData;
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (clubs.isEmpty) Text(strings.seatClubsNone),
              for (final club in clubs)
                ListTile(
                  key: ValueKey('support-seat-club-${club.clubId}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    club.overLimit.isEmpty
                        ? Icons.draw_outlined
                        : Icons.warning_amber_outlined,
                    color: club.overLimit.isEmpty
                        ? null
                        : theme.colorScheme.error,
                  ),
                  title: Text(club.clubName),
                  subtitle: Text(
                    [
                      strings.seatClub(club.seats, club.used, club.waiting),
                      for (final team in club.overLimit)
                        strings.teamOverLimit(team.name, team.leaders),
                    ].join('\n'),
                  ),
                ),
            ],
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.seatClubsHeading,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                body,
              ],
            ),
          ),
        );
      },
    );
  }
}
