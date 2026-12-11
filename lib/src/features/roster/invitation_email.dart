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
