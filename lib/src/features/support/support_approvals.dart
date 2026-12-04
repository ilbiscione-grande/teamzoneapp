import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/localization/board_strings.dart';
import 'package:teamzone_app/src/core/localization/support_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/support/support_clubs_tab.dart'
    show supportDate;

/// Two support administrators (decision package 14, ROL-10): a new support
/// administrator and a board change applied without the board's approvals
/// wait until another support administrator approves. The one who asked
/// may withdraw.
abstract interface class SupportApprovalServices {
  Future<List<SupportApproval>> listSupportApprovals();

  /// [decision] is 'approve', 'decline' or 'withdraw'.
  Future<void> decideSupportApproval({
    required String requestId,
    required String decision,
  });
}

class SupportApproval {
  const SupportApproval({
    required this.id,
    required this.kind,
    required this.reason,
    required this.requestedAt,
    required this.requestedBy,
    required this.mine,
    this.clubName,
    this.targetName,
    this.targetEmail,
    this.office,
    this.action,
  });

  factory SupportApproval.fromJson(Map<String, dynamic> json) =>
      SupportApproval(
        id: json['id'] as String,
        kind: json['kind'] as String? ?? '',
        reason: json['reason'] as String? ?? '',
        requestedAt: DateTime.parse(json['requested_at'] as String),
        requestedBy: json['requested_by'] as String? ?? '',
        mine: json['mine'] == true,
        clubName: json['club_name'] as String?,
        targetName: json['target_name'] as String?,
        targetEmail: json['target_email'] as String?,
        office: json['office'] as String?,
        action: json['action'] as String?,
      );

  final String id;

  /// 'grant_support_admin' or 'apply_board_change'.
  final String kind;
  final String reason;
  final DateTime requestedAt;
  final String requestedBy;

  /// Asked by you: you may withdraw it, not approve it.
  final bool mine;
  final String? clubName;
  final String? targetName;
  final String? targetEmail;
  final String? office;

  /// The board change's action, 'grant' or 'revoke'.
  final String? action;
}

Future<List<SupportApproval>> fetchSupportApprovals(
  SupabaseClient client,
) async {
  final value = await client
      .schema('api')
      .rpc<Object?>('list_support_approvals');
  if (value is! List) {
    throw const FormatException('Invalid support approval list.');
  }
  return value
      .whereType<Map<String, dynamic>>()
      .map(SupportApproval.fromJson)
      .toList(growable: false);
}

Future<void> sendDecideSupportApproval(
  SupabaseClient client,
  String requestId,
  String decision,
) => client
    .schema('api')
    .rpc<Object?>(
      'decide_support_approval',
      params: {'target_request_id': requestId, 'decision': decision},
    );

String? supportApprovalRefusal(Object error) {
  final text = error is PostgrestException ? error.message : '$error';
  for (final code in const [
    'second_admin_required',
    'approval_not_pending',
    'not_requester',
    'already_support_admin',
    'board_change_not_pending',
    'mandate_target_inactive',
    'mandate_overlap',
    'invalid_state',
  ]) {
    if (text.contains(code)) return code;
  }
  return null;
}

/// What waits for a second support administrator, above the admin list.
/// Shows nothing when nothing waits.
class SupportApprovalsSection extends StatefulWidget {
  const SupportApprovalsSection({
    super.key,
    required this.services,
    required this.onDecided,
  });
  final SupportApprovalServices services;

  /// Called after a decision, so the admin list can reload.
  final VoidCallback onDecided;

  @override
  State<SupportApprovalsSection> createState() =>
      _SupportApprovalsSectionState();
}

class _SupportApprovalsSectionState extends State<SupportApprovalsSection> {
  late Future<List<SupportApproval>> _approvals = _load();
  bool _saving = false;

  Future<List<SupportApproval>> _load() => widget.services
      .listSupportApprovals()
      .timeout(const Duration(seconds: 15));

  Future<void> _decide(SupportApproval approval, String decision) async {
    final strings = SupportStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await widget.services.decideSupportApproval(
        requestId: approval.id,
        decision: decision,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(strings.approvalDecided(decision))),
      );
      widget.onDecided();
    } catch (error) {
      final code = supportApprovalRefusal(error);
      if (code == null) AppErrors.caught('support_approvals.decide', error);
      messenger.showSnackBar(SnackBar(content: Text(strings.refusal(code))));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _approvals = _load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SupportStrings.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<List<SupportApproval>>(
      future: _approvals,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          AppErrors.caught('support_approvals.load', snapshot.error!);
          return Text(strings.approvalsFailed);
        }
        final approvals = snapshot.data ?? const <SupportApproval>[];
        if (approvals.isEmpty) return const SizedBox.shrink();
        return Column(
          key: const ValueKey('support-approvals'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.approvalsTitle, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(strings.approvalsIntro),
            for (final approval in approvals)
              Card(
                key: ValueKey('support-approval-${approval.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        approval.kind == 'grant_support_admin'
                            ? strings.approvalNewAdmin(
                                approval.targetName?.trim().isNotEmpty == true
                                    ? approval.targetName!
                                    : approval.targetEmail ?? '',
                              )
                            : '${approval.clubName ?? ''}: ${strings.change(approval.action ?? 'grant', BoardStrings.of(context).office(approval.office ?? ''), approval.targetName ?? '')}',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        strings.approvalAsked(
                          approval.mine ? strings.you : approval.requestedBy,
                          supportDate(approval.requestedAt),
                        ),
                      ),
                      Text('${strings.reasonLabel}: ${approval.reason}'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: approval.mine
                            ? [
                                TextButton(
                                  key: ValueKey(
                                    'support-approval-withdraw-${approval.id}',
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () => _decide(approval, 'withdraw'),
                                  child: Text(strings.withdraw),
                                ),
                              ]
                            : [
                                FilledButton(
                                  key: ValueKey(
                                    'support-approval-approve-${approval.id}',
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () => _decide(approval, 'approve'),
                                  child: Text(strings.approve),
                                ),
                                TextButton(
                                  key: ValueKey(
                                    'support-approval-decline-${approval.id}',
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () => _decide(approval, 'decline'),
                                  child: Text(strings.decline),
                                ),
                              ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}
