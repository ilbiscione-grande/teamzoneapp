part of '../../app/teamzone_app.dart';

/// Small icons after a name in the squad, for leaders who may invite
/// (2026-12-12): an account of their own, or an invitation still waiting.
/// Hovering the invitation shows when it was sent; tapping it shows the
/// same and offers a reminder, 24 hours after the invitation or last mail.
class _RosterAccessBadges extends StatelessWidget {
  const _RosterAccessBadges({
    required this.access,
    required this.roster,
    required this.name,
    required this.onChanged,
  });

  final RosterMemberAccess? access;
  final RosterServices roster;
  final String name;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final access = this.access;
    if (access == null || !(access.accountLinked || access.invited)) {
      return const SizedBox.shrink();
    }
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (access.accountLinked) {
      final label = strings.feature('Har ett eget konto');
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Tooltip(
          message: label,
          child: Icon(
            Icons.verified_user_outlined,
            key: ValueKey('roster-account-${access.personId}'),
            size: 18,
            color: scheme.primary,
            semanticLabel: label,
          ),
        ),
      );
    }
    final sentAt = access.sentAt;
    final label = [
      strings.feature(
        access.expired ? 'Inbjudan har gått ut' : 'Inbjudan skickad',
      ),
      if (!access.expired && sentAt != null) _accessTime(context, sentAt),
    ].join(' ');
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Tooltip(
        message: label,
        child: InkResponse(
          key: ValueKey('roster-invited-${access.personId}'),
          radius: 18,
          onTap: () => _open(context, access),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(
              access.expired
                  ? Icons.unsubscribe_outlined
                  : Icons.mark_email_unread_outlined,
              size: 18,
              color: access.expired ? scheme.error : scheme.tertiary,
              semanticLabel: label,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, RosterMemberAccess access) async {
    final reminded = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _RosterInvitationDialog(access: access, roster: roster, name: name),
    );
    if (reminded == true) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature('Påminnelsen är skickad.'),
            ),
          ),
        );
      }
      onChanged();
    }
  }
}

/// "12 dec. 2026 10:23" in the app's language.
String _accessTime(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final material = MaterialLocalizations.of(context);
  return '${material.formatMediumDate(local)} '
      '${material.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: true)}';
}

class _RosterInvitationDialog extends StatefulWidget {
  const _RosterInvitationDialog({
    required this.access,
    required this.roster,
    required this.name,
  });

  final RosterMemberAccess access;
  final RosterServices roster;
  final String name;

  @override
  State<_RosterInvitationDialog> createState() =>
      _RosterInvitationDialogState();
}

class _RosterInvitationDialogState extends State<_RosterInvitationDialog> {
  bool _sending = false;
  String? _problem;

  Future<void> _remind() async {
    final inviteId = widget.access.inviteId;
    if (inviteId == null || _sending) return;
    setState(() {
      _sending = true;
      _problem = null;
    });
    final strings = AppStrings.of(context);
    var outcome = InvitationEmailOutcome.failed;
    try {
      outcome = await widget.roster.remindInvitation(inviteId: inviteId);
    } catch (error) {
      AppErrors.caught('roster_access_badges._remind', error);
    }
    if (!mounted) return;
    if (outcome == InvitationEmailOutcome.sent) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _sending = false;
      _problem = strings.feature(switch (outcome) {
        InvitationEmailOutcome.tooSoon =>
          'Du kan skicka en påminnelse tidigast 24 timmar efter den senaste.',
        InvitationEmailOutcome.tooMany =>
          'Inbjudan har redan mejlats flera gånger i dag. Försök igen i morgon.',
        _ => 'Påminnelsen kunde inte skickas. Försök igen.',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final access = widget.access;
    final invitedAt = access.invitedAt;
    final emailedAt = access.emailedAt;
    final expiresAt = access.expiresAt;
    final remindAfter = access.remindAfter;
    return AlertDialog(
      title: Text(widget.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (invitedAt != null)
            Text(
              '${strings.feature('Inbjudan skickad')} ${_accessTime(context, invitedAt)}',
            ),
          if (emailedAt != null && emailedAt.isAfter(invitedAt ?? emailedAt))
            Text(
              '${strings.feature('Senast mejlad')} ${_accessTime(context, emailedAt)}',
            ),
          if (expiresAt != null)
            Text(
              '${strings.feature(access.expired ? 'Gick ut' : 'Gäller till')} '
              '${_accessTime(context, expiresAt)}',
            ),
          const SizedBox(height: 12),
          if (!access.canRemind && remindAfter != null)
            Text(
              '${strings.feature('Du kan skicka en påminnelse från')} '
              '${_accessTime(context, remindAfter)}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (!access.canRemind && remindAfter == null)
            Text(
              strings.feature(
                'Inbjudan mejlades inte av TeamZone, så det går inte att skicka en påminnelse härifrån.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _problem!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.feature('Stäng')),
        ),
        FilledButton.icon(
          key: const ValueKey('roster-invitation-remind'),
          onPressed: access.canRemind && !_sending ? _remind : null,
          icon: _sending
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_outlined),
          label: Text(strings.feature('Skicka påminnelse')),
        ),
      ],
    );
  }
}
