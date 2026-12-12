import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/roster/roster_models.dart';

/// Lets TeamZone mail a just-created targeted or guardian invitation
/// (invitation-email function). The code is sent once and never stored; the
/// function checks the right to invite and that [email] is the invitation's
/// address.
Future<InvitationEmailOutcome> sendInvitationEmailWith(
  SupabaseClient client, {
  required String token,
  required String email,
}) async {
  try {
    final response = await client.functions.invoke(
      'invitation-email',
      body: {'token': token, 'email': email.trim()},
    );
    final value = response.data;
    return response.status == 200 && value is Map && value['status'] == 'sent'
        ? InvitationEmailOutcome.sent
        : InvitationEmailOutcome.failed;
  } on FunctionException catch (error) {
    return error.status == 429
        ? InvitationEmailOutcome.tooMany
        : InvitationEmailOutcome.failed;
  }
}

/// Lets TeamZone make, issue and mail a targeted or guardian invitation
/// (invitation-email, mode issue). The leader never sees the code, so the
/// recipient can create an account from it without a verification e-mail.
/// [kind] is targeted or guardian; [childPersonId] only for guardian.
Future<InvitationEmailOutcome> issueMailedInvitationWith(
  SupabaseClient client, {
  required String kind,
  required String personId,
  String? childPersonId,
  required String email,
}) async {
  try {
    final response = await client.functions.invoke(
      'invitation-email',
      body: {
        'mode': 'issue',
        'kind': kind,
        'person_id': personId,
        'child_person_id': childPersonId,
        'email': email.trim(),
      },
    );
    final value = response.data;
    return response.status == 200 && value is Map && value['status'] == 'sent'
        ? InvitationEmailOutcome.sent
        : InvitationEmailOutcome.failed;
  } on FunctionException catch (error) {
    return error.status == 429
        ? InvitationEmailOutcome.tooMany
        : InvitationEmailOutcome.failed;
  }
}

/// Mails a reminder for a waiting targeted invitation (invitation-email,
/// mode remind): a new code to the same address. The server refuses it
/// within 24 hours of the invitation or the last mail.
Future<InvitationEmailOutcome> remindInvitationWith(
  SupabaseClient client, {
  required String inviteId,
}) async {
  try {
    final response = await client.functions.invoke(
      'invitation-email',
      body: {'mode': 'remind', 'invite_id': inviteId},
    );
    final value = response.data;
    return response.status == 200 && value is Map && value['status'] == 'sent'
        ? InvitationEmailOutcome.sent
        : InvitationEmailOutcome.failed;
  } on FunctionException catch (error) {
    return switch (error.status) {
      429 => InvitationEmailOutcome.tooMany,
      409 => InvitationEmailOutcome.tooSoon,
      _ => InvitationEmailOutcome.failed,
    };
  }
}
