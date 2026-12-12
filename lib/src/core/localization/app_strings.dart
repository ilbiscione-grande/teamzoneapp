import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings._(this.isSwedish);

  final bool isSwedish;

  String shotMapSummary({
    required int shots,
    required int goals,
    required int onTarget,
    required int missed,
    required int blocked,
  }) {
    if (isSwedish) {
      return '$shots avslut · $goals mål · $onTarget på mål · $missed utanför · $blocked blockerade';
    }
    return '$shots ${shots == 1 ? 'shot' : 'shots'} · $goals ${goals == 1 ? 'goal' : 'goals'} · $onTarget on target · $missed off target · $blocked blocked';
  }

  static AppStrings of(BuildContext context) => AppStrings._(
    Localizations.localeOf(context).languageCode.toLowerCase() == 'sv',
  );

  String get signInTimeout => isSwedish
      ? 'Inloggningen tog för lång tid. Försök igen.'
      : 'Sign-in timed out. Please try again.';
  String get signInFailed => isSwedish
      ? 'Inloggningen misslyckades. Kontrollera uppgifterna.'
      : 'Sign-in failed. Check your details.';
  String get signInRateLimited => isSwedish
      ? 'För många misslyckade försök. Vänta 15 minuter och försök igen.'
      : 'Too many failed attempts. Wait 15 minutes and try again.';
  String environment(String name) =>
      isSwedish ? 'Miljö: $name' : 'Environment: $name';
  String get backendNotConnected =>
      isSwedish ? 'Backend är inte ansluten' : 'Backend is not connected';
  String get offlineNotice => isSwedish
      ? 'Du är offline. Nytt innehåll kan inte hämtas.'
      : 'You are offline. New content cannot be loaded.';
  String get backendInstructions => isSwedish
      ? 'Starta med SUPABASE_URL och SUPABASE_PUBLISHABLE_KEY. Secret- och service-role-nycklar får aldrig användas i klienten.'
      : 'Start with SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY. Secret and service-role keys must never be used in the client.';
  String get email => isSwedish ? 'E-post' : 'Email';
  String get password => isSwedish ? 'Lösenord' : 'Password';
  String get emailRequired =>
      isSwedish ? 'Ange din e-postadress.' : 'Enter your email address.';
  String get emailInvalid => isSwedish
      ? 'Ange en giltig e-postadress.'
      : 'Enter a valid email address.';
  String get passwordRequired =>
      isSwedish ? 'Ange ditt lösenord.' : 'Enter your password.';
  String get signIn => isSwedish ? 'Logga in' : 'Sign in';
  String get startupFailed =>
      isSwedish ? 'TeamZone kunde inte starta' : 'TeamZone could not start';
  String get retryProfile => isSwedish
      ? 'Din session är kvar. Försök att hämta profilen igen.'
      : 'Your session is still active. Try loading your profile again.';
  String get retry => isSwedish ? 'Försök igen' : 'Try again';
  String get loading => isSwedish ? 'Laddar' : 'Loading';
  String get cancel => isSwedish ? 'Avbryt' : 'Cancel';
  String get continueAction => isSwedish ? 'Fortsätt' : 'Continue';
  String get create => isSwedish ? 'Skapa' : 'Create';
  String get save => isSwedish ? 'Spara' : 'Save';
  String get close => isSwedish ? 'Stäng' : 'Close';
  String get reason => isSwedish ? 'Orsak' : 'Reason';
  String eligiblePlayersSaved(int count) => isSwedish
      ? '$count behöriga spelare sparades i truppen.'
      : '$count eligible players were saved to the squad.';
  String pricePerInterval(String price, bool monthly) => isSwedish
      ? '$price / ${monthly ? 'månad' : 'år'}'
      : '$price / ${monthly ? 'month' : 'year'}';
  String planCapacity(int teams, int? people) => isSwedish
      ? 'Upp till $teams lag och $people personer'
      : 'Up to $teams teams and $people people';
  String matchFinishedClock(String value) =>
      isSwedish ? 'Sluttid $value' : 'Full time $value';
  String peopleCount(int count) =>
      isSwedish ? '$count personer' : '$count people';
  String participantCount(int count) =>
      isSwedish ? 'Antal deltagare: $count' : 'Participants: $count';
  String calendarFrom(String period) =>
      isSwedish ? 'Från $period' : 'From $period';
  String contactPerson(String name) =>
      isSwedish ? 'Kontakta $name' : 'Contact $name';
  String contactRequestFrom(String name) =>
      isSwedish ? 'Kontaktförfrågan från $name' : 'Contact request from $name';
  String contactIssue(String reason) =>
      isSwedish ? 'Ärende: $reason' : 'Subject: $reason';
  String contactExpires(String date) =>
      isSwedish ? 'Gäller till $date' : 'Valid until $date';
  String contactReasonLabel(String code) => switch (code) {
    'match' => feature('Match'),
    'event' => feature('Event'),
    'transfer' => feature('Spelarövergång'),
    'club_business' => feature('Klubbärende'),
    'other' => feature('Annat'),
    _ => feature('Övrigt ärende'),
  };
  String selectedRecipients(int count) =>
      isSwedish ? 'Valda mottagare: $count' : 'Selected recipients: $count';
  String inboxGroupTitle(String title) => switch (title) {
    'Flera lag' || 'Övriga konversationer' || 'Flera klubbar' => feature(title),
    _ => title,
  };
  String movePlayersAction(int count) =>
      isSwedish ? 'Flytta $count spelare' : 'Move $count players';
  String playerMoveResult(int moved, int failed) {
    if (failed == 0) {
      if (moved == 1) return feature('Spelaren är flyttad.');
      return isSwedish
          ? '$moved spelare är flyttade.'
          : '$moved players have been moved.';
    }
    if (moved == 0) {
      return feature(
        'Ingen spelare kunde flyttas. Ladda om och kontrollera datum och lag.',
      );
    }
    return isSwedish
        ? '$moved spelare flyttades. $failed kunde inte flyttas.'
        : '$moved players were moved. $failed could not be moved.';
  }

  String eligibilityKind(String value) => switch (value) {
    'team_assignment' =>
      isSwedish ? 'Ordinarie lagtrupp' : 'Regular team roster',
    'development' => isSwedish ? 'Utvecklingsspelare' : 'Development player',
    'dispensation' => isSwedish ? 'Dispens' : 'Dispensation',
    'loan' => isSwedish ? 'Lån' : 'Loan',
    'guest' => isSwedish ? 'Gäst' : 'Guest',
    'cross_team' => isSwedish ? 'Annat lag' : 'Other team',
    _ => value,
  };
  String matchPausedClock(String value) =>
      isSwedish ? 'Pausad $value' : 'Paused $value';
  String startPeriod(int period) =>
      isSwedish ? 'Starta period $period' : 'Start period $period';
  String endPeriod(int period) =>
      isSwedish ? 'Avsluta period $period' : 'End period $period';
  String periodEnded(int period) =>
      isSwedish ? 'Period $period avslutad' : 'Period $period ended';
  String get statusLabel => isSwedish ? 'Status' : 'Status';
  String get revisionLabel => isSwedish ? 'revision' : 'revision';
  String get deliveryLabel => isSwedish ? 'leverans' : 'delivery';
  String get periodLabel => isSwedish ? 'Period' : 'Period';
  String domainValue(String value) => switch (value) {
    'draft' => isSwedish ? 'Utkast' : 'Draft',
    'scheduled' => isSwedish ? 'Planerad' : 'Scheduled',
    'active' => isSwedish ? 'Aktiv' : 'Active',
    'locked' => isSwedish ? 'Låst' : 'Locked',
    'pending' => isSwedish ? 'Väntar' : 'Pending',
    'in_review' => isSwedish ? 'Granskas' : 'In review',
    'resolved' => isSwedish ? 'Löst' : 'Resolved',
    'approved' => isSwedish ? 'Godkänd' : 'Approved',
    'rejected' => isSwedish ? 'Avslagen' : 'Rejected',
    'withdrawn' => isSwedish ? 'Återkallad' : 'Withdrawn',
    'issued' => isSwedish ? 'Utfärdad' : 'Issued',
    'revoked' => isSwedish ? 'Återkallad' : 'Revoked',
    'expired' => isSwedish ? 'Utgången' : 'Expired',
    'consumed' => isSwedish ? 'Använd' : 'Used',
    'accepted' => isSwedish ? 'Accepterad' : 'Accepted',
    'declined' => isSwedish ? 'Avböjd' : 'Declined',
    'cancelled' => isSwedish ? 'Inställd' : 'Cancelled',
    'completed' => isSwedish ? 'Genomförd' : 'Completed',
    'open' => isSwedish ? 'Öppen' : 'Open',
    'dismissed' => isSwedish ? 'Avfärdad' : 'Dismissed',
    'archived' => isSwedish ? 'Arkiverad' : 'Archived',
    'planning' => isSwedish ? 'Planering' : 'Planning',
    'live' => isSwedish ? 'Live' : 'Live',
    'published' => isSwedish ? 'Publicerad' : 'Published',
    'unpublished' => isSwedish ? 'Avpublicerad' : 'Unpublished',
    'present' => isSwedish ? 'Närvarande' : 'Present',
    'late' => isSwedish ? 'Sen' : 'Late',
    'partial' => isSwedish ? 'Delvis' : 'Partial',
    'absent' => isSwedish ? 'Frånvarande' : 'Absent',
    'unknown' => isSwedish ? 'Okänd' : 'Unknown',
    'sent' => isSwedish ? 'Skickad' : 'Sent',
    'delivered' => isSwedish ? 'Levererad' : 'Delivered',
    'failed' => isSwedish ? 'Misslyckad' : 'Failed',
    'team' => isSwedish ? 'Lag' : 'Team',
    'player' => isSwedish ? 'Spelare' : 'Player',
    'manual' => isSwedish ? 'Manuell' : 'Manual',
    'development' => isSwedish ? 'Utvecklingsspel' : 'Development play',
    'dispensation' => isSwedish ? 'Dispens' : 'Dispensation',
    'loan' => isSwedish ? 'Lån' : 'Loan',
    'guest' => isSwedish ? 'Gästspel' : 'Guest play',
    'season' => isSwedish ? 'Säsong' : 'Season',
    'fixed' => isSwedish ? 'Valt slutdatum' : 'Selected end date',
    'indefinite' => isSwedish ? 'Tills vidare' : 'Until further notice',
    'review_due' => isSwedish ? 'Granskning krävs' : 'Review required',
    'training' => isSwedish ? 'Träning' : 'Training',
    'match' => isSwedish ? 'Match' : 'Match',
    'meeting' => isSwedish ? 'Möte' : 'Meeting',
    'activity' => isSwedish ? 'Aktivitet' : 'Activity',
    'players' => isSwedish ? 'Spelare' : 'Players',
    'leaders' => isSwedish ? 'Ledare' : 'Leaders',
    'guardians' => isSwedish ? 'Vårdnadshavare' : 'Guardians',
    'leader' => isSwedish ? 'Ledare' : 'Leader',
    'guardian' => isSwedish ? 'Vårdnadshavare' : 'Guardian',
    'club_functionary' => isSwedish ? 'Klubbfunktionär' : 'Club official',
    'member' => isSwedish ? 'Medlem i klubben' : 'Club member',
    'referee' => isSwedish ? 'Domare' : 'Referee',
    'referee_assigner' => isSwedish ? 'Domartillsättare' : 'Referee assigner',
    'club' => isSwedish ? 'Hela klubben' : 'Entire club',
    _ => value.replaceAll('_', ' '),
  };

  String trainingExerciseCount(int count) => isSwedish
      ? '$count övningar'
      : '$count ${count == 1 ? 'exercise' : 'exercises'}';

  String trainingMinutes(int minutes, int length, {bool planned = false}) {
    if (length <= 0) return '$minutes min';
    return isSwedish
        ? '$minutes av $length min${planned ? ' planerade' : ''}'
        : '$minutes of $length min${planned ? ' planned' : ''}';
  }

  String trainingDaysAway(int days) =>
      isSwedish ? 'Om $days dagar' : 'In $days ${days == 1 ? 'day' : 'days'}';

  String trainingAttendance(int attended) =>
      isSwedish ? '$attended närvarade' : '$attended attended';

  String trainingCallupSummary(int called, int accepted) => isSwedish
      ? '$called kallade, $accepted tackade ja'
      : '$called called up, $accepted accepted';

  String trainingStarRating(int stars) =>
      isSwedish ? '$stars av 5' : '$stars out of 5';

  String moduleTitle(String key, String fallback) {
    if (isSwedish) return fallback;
    return switch (key) {
      'module.match_workspace' => 'Match',
      'module.team_development' => 'Season planning',
      'module.training' => 'Training',
      'module.player_development' => 'Player development',
      _ => fallback,
    };
  }

  String moduleDescription(String key, String fallback) {
    if (key == 'module.training') {
      return isSwedish
          ? 'Träningspass med övningar och utvärdering'
          : 'Training sessions with exercises and evaluation';
    }
    if (isSwedish) return fallback;
    return switch (key) {
      'module.match_workspace' =>
        'Match plan, pitch line-up, key metrics and match review',
      'module.team_development' =>
        'Season periods and blocks, breaks and holidays, and the team development plan with goals and playing philosophy',
      'module.player_development' =>
        'Player talks and player attributes; later individual goals and self-rating',
      _ => fallback,
    };
  }

  String get goalLabel => isSwedish ? 'Mål' : 'Goal';

  /// Inserts values once, without interpreting placeholders inside user text.
  String formatFeature(String template, Map<String, Object> values) {
    return feature(template).replaceAllMapped(
      RegExp(r'\{(\w+)\}'),
      (match) => values[match[1]]?.toString() ?? match[0]!,
    );
  }

  /// English copy for [swedish]. Missing entries fail tests and debug builds.
  /// Release builds fall back to Swedish so a missing label cannot crash a view.
  String feature(String swedish) {
    if (isSwedish) return swedish;
    final english = _featureEnglish[swedish];
    assert(english != null, 'Missing English feature copy: $swedish');
    return english ?? swedish;
  }

  static const Map<String, String> _featureEnglish = {
    'Har ett eget konto': 'Has an account of their own',
    'Inbjudan har gått ut': 'The invitation has expired',
    'Inbjudan skickad': 'Invitation sent',
    'Du kan skicka en påminnelse tidigast 24 timmar efter den senaste.':
        'You can send a reminder 24 hours after the last one at the earliest.',
    'Inbjudan har redan mejlats flera gånger i dag. Försök igen i morgon.':
        'The invitation has already been mailed several times today. Try again tomorrow.',
    'Påminnelsen kunde inte skickas. Försök igen.':
        'The reminder could not be sent. Try again.',
    'Senast mejlad': 'Last mailed',
    'Gick ut': 'Expired',
    'Du kan skicka en påminnelse från': 'You can send a reminder from',
    'Inbjudan mejlades inte av TeamZone, så det går inte att skicka en påminnelse härifrån.':
        'TeamZone did not mail the invitation, so no reminder can be sent from here.',
    'Skicka påminnelse': 'Send reminder',
    'Mina resor': 'My trips',
    'Kontrakt': 'Contracts',
    'Mina kontrakt': 'My contracts',
    'Dina avtal med klubben.': 'Your contracts with the club.',
    'Reseersättningar': 'Travel claims',
    'Dina resor till träningar, matcher och möten, och reseersättning från klubben.':
        'Your trips to trainings, matches and meetings, and travel reimbursement from the club.',
    'Från biblioteket': 'From the library',
    'Länka en tavla': 'Link a board',
    'Välj övningen vars tavla du vill länka.':
        'Choose the exercise whose board you want to link.',
    'Tom tavla': 'Empty board',
    'Tavlan {name} finns inte längre': 'The board {name} no longer exists',
    'Visa tavla': 'Show board',
    'Tavlan kunde inte öppnas.': 'The board could not be opened.',
    'Tavla: {name}': 'Board: {name}',
    'Länka tavla': 'Link board',
    'Byt tavla': 'Change board',
    'Spara och dela som pass': 'Save and share as a session plan',
    'Ange ett namn på passet.': 'Enter a name for the session plan.',
    'Passet kunde inte sparas som pass.':
        'The session could not be saved as a session plan.',
    'Passet sparas i ditt bibliotek i Tacticsboard, med en tavla per övning att rita på. Spelarna följer inte med.':
        'The session plan is saved in your Tacticsboard library, with a board per exercise to draw on. Players are not included.',
    'Sparat senast {date}. Sparar du igen uppdateras passet.':
        'Last saved {date}. Saving again updates the session plan.',
    'Namn på passet': 'Session plan name',
    'Dela med klubben': 'Share with the club',
    'Klubbens ledare hittar passet i klubbens bibliotek.':
        "The club's leaders find the session plan in the club's library.",
    'Dela med en länk': 'Share with a link',
    'Ledare i andra klubbar som har träningsmodulen kan öppna länken och spara en kopia.':
        'Leaders in other clubs with the Training module can open the link and save a copy.',
    'Sparat i ditt bibliotek': 'Saved in your library',
    'Delat med {club}': 'Shared with {club}',
    'Länk att skicka': 'Link to send',
    'Sluta dela länken': 'Stop sharing the link',
    '{count} övningar': '{count} exercises',
    'Mina pass': 'My session plans',
    'Klubbens': "The club's",
    'TeamZone': 'TeamZone',
    'Delad länk': 'Shared link',
    'Sök på namn eller tema': 'Search by name or theme',
    'Biblioteket kunde inte läsas.': 'The library could not be loaded.',
    'Inga pass än. Spara ett träningspass som pass, eller skapa ett i Tacticsboard.':
        'No session plans yet. Save a training session as a session plan, or create one in Tacticsboard.',
    'Inga pass hittades.': 'No session plans found.',
    'Lägg in övningen': 'Add the exercise',
    'Lägg in {count} övningar': 'Add {count} exercises',
    'Delat pass': 'Shared session plan',
    'Länken fungerar inte. Den kan vara borttagen, eller så leder du inget lag i en klubb med träningsmodulen.':
        'The link does not work. It may have been removed, or you do not lead a team in a club with the Training module.',
    'Lägg in det i en träning med Från biblioteket → Mina pass, eller rita på tavlorna i Tacticsboard.':
        'Add it to a training via From the library → My session plans, or draw on the boards in Tacticsboard.',
    'Spara i mitt bibliotek': 'Save in my library',
    'Passet rymmer högst {max} övningar. {count} lades in.':
        'A session holds at most {max} exercises. {count} were added.',
    '{count} övningar lades in. Spara passet för att behålla dem.':
        '{count} exercises were added. Save the session to keep them.',
    'Spara passet först.': 'Save the session first.',
    'Lägg till övningar först.': 'Add exercises first.',
    'Lägg till träningsfokus': 'Add a training focus',
    'Ingen beskrivning än.': 'No description yet.',
    'Övningsläget kommer snart': 'Running exercises is coming soon',
    'Starta övning': 'Start exercise',
    'Egna noter (valfritt)': 'Own notes (optional)',
    'Coachning': 'Coaching',
    'Valda spelare ({count})': 'Selected players ({count})',
    'Övriga ({count})': 'Others ({count})',
    'minuter': 'minutes',
    'övningar': 'exercises',
    'deltagare': 'participants',
    'Publicerad': 'Published',
    'Ingen plats angiven': 'No place set',
    '{count} objekt': '{count} items',
    'Träningsmål': 'Training goals',
    'Inga träningsmål än.': 'No training goals yet.',
    'Tidslinje – {minutes} minuter': 'Timeline – {minutes} minutes',
    'Tidsintervall': 'Time interval',
    'Zooma in': 'Zoom in',
    'Zooma ut': 'Zoom out',
    'Anpassa': 'Fit',
    'Sparad': 'Saved',
    'Senast {time}': 'Last {time}',
    'Byt övning': 'Change exercise',
    'Kopiera övning': 'Copy exercise',
    'Ta bort övning': 'Delete exercise',
    'Övningens namn': 'Exercise name',
    'Övningen togs bort.': 'The exercise was removed.',
    'Övningsbild kommer snart': 'Exercise diagram coming soon',
    'Formatering kommer snart': 'Formatting coming soon',
    'Punktlista': 'Bulleted list',
    'Numrerad lista': 'Numbered list',
    'Övningens syfte kan beskrivas här i en kommande version.':
        'The exercise purpose can be described here in a later version.',
    'Längd': 'Length',
    'Passets del': 'Session part',
    'Spelfas': 'Game phase',
    'Yta (meter)': 'Area (metres)',
    'Antal spelare': 'Number of players',
    'Kommer snart': 'Coming soon',
    'Räknas från spelarnas lagfärger.':
        "Counted from the players' team colours.",
    'Deltagare i passet ({selected}/{total})':
        'Players in the session ({selected}/{total})',
    'Valda': 'Selected',
    'Ej valda': 'Not selected',
    'Ingen': 'None',
    'Gul': 'Yellow',
    'Lägg till ospecificerad spelare': 'Add unnamed player',
    'Planerad tid': 'Planned time',
    'Synlighet': 'Visibility',
    'Bara ledarna ser passet': 'Only leaders see the session',
    '{count} spelare': '{count} players',
    'Mål och fokus': 'Goals and focus',
    'Markera spelare och välj lag/färg direkt för den här övningen.':
        'Select players and choose their team/colour directly for this exercise.',
    'Lägg till spelare i sessionstruppen på översikten.':
        'Add players to the session squad on the overview.',
    'Sessionstrupp': 'Session squad',
    'Accepterade kallelser är förvalda när sessionstruppen skapas. Sparade val ändras inte automatiskt.':
        'Accepted callups are selected when the session squad is created. Saved choices do not change automatically.',
    'Deltagare i sessionen': 'Session participants',
    'Välj vilka spelare som deltar i den här sessionen.':
        'Choose the players taking part in this session.',
    'Från sessionstruppen': 'From the session squad',
    'Ändra sessionstruppen': 'Manage session squad',
    'Ospecificerade spelare': 'Unnamed players',
    'Ta bort från sessionstruppen?': 'Remove from the session squad?',
    'Spelaren tas också bort från övningar där den används.':
        'The player will also be removed from exercises where they are assigned.',
    'Öppna planeringen': 'Open planning',
    'Eventets inställningar kunde inte hämtas. Försök igen.':
        'Could not load event settings. Try again.',
    'Kallelser används': 'Callups enabled',
    'Utan kallelser': 'No callups',
    'Träningsmålen visas under Förberedelser.':
        'Training goals are available under Preparation.',
    'Förberedelserna kunde inte hämtas. Försök igen.':
        'Could not load preparations. Try again.',

    'Kallade – accepterat': 'Called up – accepted',
    'Kallade – obesvarat': 'Called up – unanswered',
    'Kallade – nekat': 'Called up – declined',
    'Spelare i övningen': 'Players in this exercise',
    'Indelningen gäller bara den här övningen och ändrar inte kallelserna.':
        'These groups apply only to this exercise and do not change callups.',
    'Ospecificerad spelare': 'Unnamed player',
    'Truppen kunde inte hämtas. Försök igen.':
        'Could not load the squad. Try again.',
    'Spelare {number}': 'Player {number}',
    'Blått lag': 'Blue team',
    'Rött lag': 'Red team',
    'Grönt lag': 'Green team',
    'Gult lag': 'Yellow team',
    'Neutral': 'Neutral',
    'Ta bort spelare': 'Remove player',
    'Högst 80 spelare per övning.': 'Up to 80 players per exercise.',
    'Sök spelare': 'Search players',
    'Inga fler spelare att lägga till.': 'No more players to add.',
    'Ange ett namn på övningen.': 'Enter an exercise name.',
    'Ange 0–240 minuter.': 'Enter 0–240 minutes.',
    'Passdel': 'Session phase',
    'Egenskaper': 'Properties',
    'Guidad planering': 'Guided planning',
    'Osparade ändringar': 'Unsaved changes',
    'Sparat': 'Saved',
    'Passets delar': 'Session structure',
    'Tidslinje': 'Timeline',
    'Välj en övning i tidslinjen.': 'Select an exercise in the timeline.',
    'Redigera övning': 'Edit exercise',
    'Vad vill ni träna på?': 'What would you like to work on?',
    'Ge passets tre delar namn.': 'Name the three parts of your session.',
    'Du kan ändra namn, tider och innehåll efteråt. Utkastet sparas inte automatiskt.':
        'You can change names, timings and content afterwards. The draft is not saved automatically.',
    'Detta ersätter övningarna i ditt nuvarande utkast.':
        'This replaces the exercises in your current draft.',
    'Använd utkast': 'Use draft',
    'Nästa aktivitet': 'Next activity',
    'NÄSTA · {date} · {time}': 'NEXT · {date} · {time}',
    'IMORGON · {time}': 'TOMORROW · {time}',
    'SENARE IDAG · {time}': 'LATER TODAY · {time}',
    'PÅGÅR NU · SLUTAR {end}': 'HAPPENING NOW · ENDS {end}',
    'Ingen kommande aktivitet är planerad': 'No upcoming activity is planned',
    'Resten av idag': 'The rest of today',
    'Kommer du?': 'Are you coming?',
    'Huvudmeny': 'Main menu',
    'Verktyg': 'Tools',
    'Administration': 'Administration',
    'Ändra svar?': 'Change your answer?',
    'Ändra svar': 'Change answer',
    'Du har tackat ja. Vill du ändra ditt svar till nej?':
        'You have accepted. Do you want to change your answer to no?',
    'Du har tackat nej. Vill du ändra ditt svar till ja?':
        'You have declined. Do you want to change your answer to yes?',
    'Vägbeskrivning': 'Directions',
    'Snabbåtgärder': 'Quick actions',
    'Planering och administration': 'Planning and administration',
    'God kväll': 'Good evening',
    'God eftermiddag': 'Good afternoon',
    'God förmiddag': 'Good morning',
    'God morgon': 'Good morning',
    '{shots} avslut · {goals} mål · {target} på mål · {missed} utanför · {blocked} blockerade':
        '{shots} shots · {goals} goals · {target} on target · {missed} off target · {blocked} blocked',
    'Markera avslut och mål på planen så syns de här.':
        'Mark shots and goals on the pitch to show them here.',
    '{minutes} av {end} min · inbytt':
        '{minutes} of {end} min · substituted on',
    '{minutes} av {end} min': '{minutes} of {end} min',
    'Avslut ({count} på mål)': 'Shots ({count} on target)',
    'Bänken ({count})': 'Bench ({count})',
    'På planen ({count})': 'On the pitch ({count})',
    'Spara matchplanen': 'Save match plan',
    'Skapa matchplan': 'Create match plan',
    'Öppna matchplanen': 'Open match plan',
    'Spara uppställningen': 'Save line-up',
    'Inga planerade byten.': 'No planned substitutions.',
    'Välj startspelare och avbytare för att planera byten.':
        'Choose starters and substitutes to plan substitutions.',
    'Taktik': 'Tactics',
    'Standardsituationer': 'Set pieces',
    'Motståndaren och nyckelspelare': 'Opponent and key players',
    'Försvar:': 'Defence:',
    'Anfall:': 'Attack:',
    'Omställning:': 'Transition:',
    'Press:': 'Pressing:',
    'Hörnor för:': 'Corners for:',
    'Hörnor mot:': 'Corners against:',
    'Frisparkar:': 'Free kicks:',
    'Inkast:': 'Throw-ins:',
    'Straffar:': 'Penalties:',
    'Formation:': 'Formation:',
    'Styrkor:': 'Strengths:',
    'Svagheter:': 'Weaknesses:',
    'Nyckelspelare:': 'Key players:',
    'Foul': 'Foul',
    'Välj ett lag i appen för att se dess uppgifter.':
        'Choose a team in the app to see its tasks.',
    'Uppgifterna visas när dina inställningar har hämtats.':
        'Tasks are shown once your settings have loaded.',
    'Alla lag kunde inte kontrolleras.': 'Not all teams could be checked.',
    'Inga fler uppgifter att visa med dina inställningar.':
        'No more tasks to show with your settings.',
    'Övriga uppgifter är klara.': 'The other tasks are complete.',
    'Inga aktuella uppgifter att visa.': 'No current tasks to show.',
    'Den här aktiviteten': 'This event',
    'Överblick': 'Overview',
    'Kalendern': 'Calendar',
    'Utveckling': 'Development',
    'Inkorgen': 'Inbox',
    'Stämmer inte': 'Incorrect',
    'Redan hanterat': 'Already handled',
    'Inte mitt ansvar': 'Not my responsibility',
    'Visas för ofta': 'Shown too often',
    'Överlappningen är avfärdad i din lista. Aktiviteterna är oförändrade.':
        'The overlap is dismissed in your list. The events are unchanged.',
    'Arkiverad i din lista. Aktiviteten är oförändrad.':
        'Archived in your list. The event is unchanged.',
    'Uppgiften har skjutits upp i din lista.':
        'The task is snoozed in your list.',
    'Uppgiften är återställd.': 'The task has been restored.',
    'Standard': 'Default',
    'Kommunikation': 'Communication',
    'Inga fler kommande matcher.': 'No more upcoming matches.',
    'Inga spelade matcher.': 'No played matches.',
    'Inget mål satt': 'No target set',
    'Högre är bättre': 'Higher is better',
    'Lägre är bättre': 'Lower is better',
    'Markera som pågående': 'Mark as in progress',
    'Markera som uppnått': 'Mark as achieved',
    'Visas för spelarna': 'Shown to players',
    'Bara ledarna': 'Coaches only',
    'Dölj för spelarna': 'Hide from players',
    'Säsongen är sparad.': 'Season saved.',
    'Länken är tillagd.': 'Link added.',
    'Länken är borttagen.': 'Link deleted.',
    'Målet är borttaget.': 'Goal deleted.',
    'Målet är sparat.': 'Goal saved.',
    'Principen är borttagen.': 'Principle deleted.',
    'Principen är sparad.': 'Principle saved.',
    'Nyckeltalet är borttaget.': 'Metric deleted.',
    'Nyckeltalet är sparat.': 'Metric saved.',
    'Avstämningen är sparad.': 'Check-in saved.',
    'Värdet är sparat.': 'Value saved.',
    'Inga avstämningar än.': 'No check-ins yet.',
    'Inga mål': 'No goals',
    'Inte avstämt än': 'No check-in yet',
    'Ta bort målet?': 'Delete goal?',
    'Ta bort perioden?': 'Delete period?',
    'Ta bort principen?': 'Delete principle?',
    'Ta bort nyckeltalet?': 'Delete metric?',
    'Ta bort avstämningen?': 'Delete check-in?',
    'Vad ser ni, och vad gör ni härnäst?':
        'What do you see, and what will you do next?',
    'Till exempel vilken match': 'For example, which match',
    'Följ upp det laget arbetar med i siffror, till exempel avslut per match eller insläppta mål, och registrera värdena över säsongen.':
        'Track the team’s progress in numbers, such as shots per match or goals conceded, and record values throughout the season.',
    'Lägg till perioder, till exempel försäsong, tävling del 1, uppehåll och tävling del 2.':
        'Add periods, such as pre-season, competition part 1, a break and competition part 2.',
    'Grundspel och lagets spelidé, fysisk bas och att lära känna varandra.':
        'Basic play and team playing philosophy, physical foundations and getting to know one another.',
    'Spelprinciperna i match, matchförberedelse och återhämtning mellan matcherna.':
        'Playing principles in matches, match preparation and recovery between matches.',
    'Vila och lek, egen träning och en uppföljning av första delen.':
        'Rest and play, individual training and a review of the first part.',
    'Ändra mål': 'Edit goal',
    'Säsong': 'Season',
    'Säsongsplanering': 'Season planning',
    'Utvecklingsplan': 'Development plan',
    'Enkäter': 'Surveys',
    'Period': 'Period',
    'Lagplanering': 'Team planning',
    'Träningsstöd': 'Training support',
    'Individuell utveckling': 'Individual development',
    'Rehabstöd': 'Rehabilitation support',
    'Klubbadministration': 'Club administration',
    'Aktuell': 'Current',
    'Inaktuell': 'Outdated',
    'Användare': 'User',
    'Avsiktlig\növerlappning': 'Intentional\noverlap',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Inställningarna styr presentation och önskat leveransläge. De kan aldrig aktivera ett blockerat område.':
        'The settings control presentation and preferred delivery mode. They can never enable a blocked area.',
    'Min assistent är en digital funktion – inte en människa, vårdprofession eller legitimerad expert. Förslag bygger på verifierade TeamZone-data och kräver ditt beslut.':
        'My assistant is a digital feature, not a person, healthcare professional or licensed expert. Suggestions are based on verified TeamZone data and require your decision.',
    'Det diagnostiserar, ordinerar, riskrangordnar eller beslutar aldrig om återgång till spel.':
        'It never diagnoses, prescribes, ranks risks or decides on returning to play.',
    'Det finns ingen kallelse att påminna just nu. En ny påminnelse kan skickas sex timmar efter den förra.':
        'There is no invitation to send a reminder for right now. A new reminder can be sent six hours after the previous one.',
    'Kortet arkiveras i din lista. Svaret sparas utan namn och hjälper TeamZone att rätta regler som visar fel.':
        'The card is archived in your list. The response is saved without a name and helps TeamZone correct faulty rules.',
    'Stäng av en typ för alla om regeln visar fel. Feedback gäller de senaste 30 dagarna och visas utan namn.':
        'Disable a type for everyone if its rule is incorrect. Feedback covers the last 30 days and is shown without names.',
    'Planen kunde inte hämtas. Lagets plan sköts av ledare med behörighet för lagets utveckling.':
        'Could not load the plan. The team plan is managed by coaches with permission for team development.',
    'Sätt lagets långsiktiga mål för säsongen, dela upp den i perioder med ett eget fokus och tillfälliga mål, och lägg in kortsiktiga mål inför matcher eller träningsblock.':
        'Set long-term goals for the season, divide it into periods with a focus and temporary goals, and add short-term goals for matches or training blocks.',
    'Spelets fyra skeden, som fotbollsförbundet beskriver dem: med boll och motsatsen utan boll.':
        'The four stages of the game as described by the football association: in possession and the opposite out of possession.',
    'Räknare för det ni vill följa i varje match, t.ex. brytningar eller inlägg. De gäller hela laget.':
        'Counters for what you want to track in each match, such as interceptions or crosses. They apply to the whole team.',
    'Matchen eller laget är inte publicerat. Publicera laget under Publika sidor och matchen under Publicering för att kunna rapportera den live.':
        'The match or team is not published. Publish the team under Public pages and the match under Publishing to enable live reporting.',
    'Fler typer av förslag förbereds. Kallelser och närvarouppgifter visas redan från lagets översikt.':
        'More types of suggestions are being prepared. Invitations and attendance tasks are already shown from the team overview.',
    'Visar alltid vilken källa och tidpunkt ett förslag bygger på.':
        'Always shows the source and time a suggestion is based on.',
    'Öppnar rätt TeamZone-vy; ändringar kräver att du själv bekräftar dem.':
        'Opens the right TeamZone view; you must confirm changes yourself.',
    'Använder inga dolda riskpoäng, medicinska slutsatser eller personjämförelser.':
        'Uses no hidden risk scores, medical conclusions or comparisons between people.',
    'Avfärdade förslag kan visas och återställas utan att Inbox-historik ändras.':
        'Dismissed suggestions can be viewed and restored without changing Inbox history.',
    'Alla områden delar en kö och notifieringsbudget enligt dina kontoinställningar.':
        'All areas share a queue and notification budget according to your account settings.',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Vi': 'Us',
    'Utanför': 'Off target',
    'Blockerat': 'Blocked',
    'Ribba/stolpe': 'Woodwork',
    'Inget kort': 'No card',
    'Gult': 'Yellow',
    'Rött': 'Red',
    'Fällde': 'Committed foul',
    'Hörna': 'Corner',
    'Inlägg': 'Cross',
    'Rensad': 'Cleared',
    'Frispark': 'Free kick',
    'Straff': 'Penalty',
    'Räddad': 'Saved',
    'Miss': 'Missed',
    'Räddning': 'Save',
    'Periodslut': 'End of period',
    'Ställningen ändrad': 'Score adjusted',
    'Räknare (matchmål)': 'Counter (match goal)',
    'Publikt': 'Public',
    'Inte publicerad': 'Not published',
    'Live publikt': 'Public live reporting',
    'Inte publikt': 'Not public',
    'Mål: {value}': 'Target: {value}',
    'Minska {name}': 'Decrease {name}',
    'Öka {name}': 'Increase {name}',
    'Inga händelser markerades på planen.':
        'No events were marked on the pitch.',
    '{shown} av {total} händelser · tryck på en för att se den':
        '{shown} of {total} events · tap one to view it',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Förberedelser återstår': 'Preparations remaining',
    'Närvaro saknas': 'Attendance missing',
    'Obesvarade kallelser': 'Unanswered invitations',
    'Spara visningsinställningar': 'Save display settings',
    'Påminn…': 'Remind…',
    'Åtgärda': 'Take action',
    'Avsiktlig överlappning': 'Intentional overlap',
    'Öppna Styrelse': 'Open Board',
    'Öppna Ekonomi': 'Open Finance',
    'Granska ansökningar': 'Review applications',
    'Granska förfrågningar': 'Review requests',
    'Granska ansökningar om lagsida': 'Review team page applications',
    'Granska bokningar': 'Review bookings',
    'Svara på kontrollfrågan': 'Answer verification question',
    'Stäm av lagets mål': 'Review team goals',
    'Granska representationer': 'Review representations',
    'Visa representationer': 'Show representations',
    'Läs': 'Read',
    'Representationer att godkänna': 'Representations to approve',
    'Representation att godkänna': 'Representation to approve',
    'Spelare som kan representera laget': 'Players who can represent the team',
    'Olästa meddelanden och anslag': 'Unread messages and announcements',
    'Olästa notiser': 'Unread notices',
    'Öppna aktivitet och hantera krock': 'Open event and manage conflict',
    'Välj aktivitet och ändra tid': 'Choose event and change time',
    'Öppna förberedelser': 'Open preparations',
    'Registrera resultat': 'Record result',
    'Granska och påminn': 'Review and remind',
    'Förbered kallelser': 'Prepare invitations',
    'Öppna kallelser': 'Open invitations',
    '{count} aktuella uppgifter i assistenten':
        '{count} current assistant tasks',
    '{count} aktuella uppgifter i assistenten, {important} viktiga':
        '{count} current assistant tasks, {important} important',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Börjar om {days} dagar': 'Starts in {days} days',
    'Dag {day} av {total}': 'Day {day} of {total}',
    '{days} dagar kvar': '{days} days left',
    'Börjar {date}': 'Starts {date}',
    'minst {value}': 'at least {value}',
    'högst {value}': 'at most {value}',
    '{count} pers.': '{count} people',
    'Synlig för {count} valda personer': 'Visible to {count} selected people',
    'Vem ska se {name}?': 'Who should see {name}?',
    '{count} valda · ledare ser alltid filen':
        '{count} selected · coaches can always see the file',
    'Välj vilka som får se filen': 'Choose who can see the file',
    'Alla deltagare': 'All participants',
    'Alla som kan se eventet': 'Everyone who can see the event',
    'Endast ledare': 'Coaches only',
    'Ledare för eventets lag': 'Coaches of the event team',
    'Valda personer': 'Selected people',
    'Svar på kallelsen': 'Invitation responses',
    'Gjorda mål': 'Goals scored',
    'Insläppta mål': 'Goals conceded',
    'Hålla nollan': 'Clean sheet',
    'Skott': 'Shots',
    'Skott på mål': 'Shots on target',
    'Bollvinster på offensiv planhalva': 'Possession won in the attacking half',
    'Räddningsprocent': 'Save percentage',
    'Tekniska fel': 'Technical faults',
    'Alla spelade minst halva matchen':
        'Everyone played at least half the match',
    'Vågade spela ut från målvakten': 'Played out from the goalkeeper',
    'Träningens fokus uppnått': 'Training focus achieved',
    'Intensitet': 'Intensity',
    'Förberedelser kunde inte laddas': 'Could not load preparations',
    'Lägg till punkt': 'Add item',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Försäsong': 'Pre-season',
    'Tävling': 'Competition',
    'Uppehåll': 'Break',
    'Annan': 'Other',
    'Säsongsmål': 'Season goals',
    'Periodens mål': 'Period goals',
    'Blockets mål': 'Block goals',
    'Kortsiktigt mål': 'Short-term goal',
    'Uppnått': 'Achieved',
    'Släppt': 'Dropped',
    'På väg': 'On track',
    'I farozonen': 'At risk',
    'Inte på väg': 'Off track',
    'Kortsiktigt': 'Short term',
    'Med boll': 'In possession',
    'Utan boll': 'Out of possession',
    'Ingen period': 'No period',
    'Nu': 'Now',
    'Säsongen är slut': 'The season has ended',
    'Sista dagen': 'Last day',
    'Dela upp säsongen i perioder under Säsongen.':
        'Divide the season into periods under Season.',
    'Säsongens perioder är avslutade.': 'The season periods have ended.',
    'Inga säsongsmål än.': 'No season goals yet.',
    'Kommande kortsiktiga mål': 'Upcoming short-term goals',
    'Inga kortsiktiga mål framåt.': 'No upcoming short-term goals.',
    'Inga mål för perioden än.': 'No goals for this period yet.',
    'Långsiktiga mål för hela säsongen.':
        'Long-term goals for the whole season.',
    'Tillfälliga mål för perioden.': 'Temporary goals for the period.',
    'Kortsiktiga mål': 'Short-term goals',
    'Mål inför en viss match eller ett block av träningar.':
        'Goals for a specific match or a block of training sessions.',
    'Vilket lag ni vill vara': 'What kind of team you want to be',
    'Perioder och fokus': 'Periods and focus',
    'Vad laget arbetar med just nu': 'What the team is working on now',
    'Spelidén i spelets fyra skeden':
        'The playing philosophy across the four stages of the game',
    'Säsongs- och periodmål': 'Season and period goals',
    'Med de länkar ni visar för spelarna':
        'With the links you share with players',
    'Stäm av målet': 'Review goal',
    'Ändra perioden': 'Edit period',
    'Ändra principen': 'Edit principle',
    'Senast': 'Due by',
    'Mål för träningen': 'Training goals',
    'Mål för matchen': 'Match goals',
    'Anteckningar': 'Notes',
    'Material': 'Equipment',
    'Uppgifter': 'Tasks',
    'Filer': 'Files',
    'Lägg till material': 'Add equipment',
    'Lägg till uppgift': 'Add task',
    'Lägg till fil': 'Add file',
    'Redigera anteckningar': 'Edit notes',
    'Synlig för alla deltagare': 'Visible to all participants',
    'Syns för spelarna': 'Visible to players',
    'Fylls i efteråt': 'Entered afterwards',
    'Räknas automatiskt': 'Calculated automatically',
    'Min assistent': 'My assistant',
    'Öppna Min assistent': 'Open My assistant',
    'Uppskjutet': 'Snoozed',
    'Uppskjutna': 'Snoozed',
    'Arkiverat': 'Archived',
    'Mina personliga kalenderkrockar': 'My personal calendar conflicts',
    'Kalenderkrockar inom laget': 'Calendar conflicts within the team',
    'Obesvarade kallelser och påminnelser':
        'Unanswered invitations and reminders',
    'Kallelser som behöver skickas': 'Invitations to send',
    'Närvaro som behöver registreras': 'Attendance to record',
    'Matchresultat som saknas': 'Missing match results',
    'Matchrapporter som saknas': 'Missing match reports',
    'Återstående förberedelser': 'Remaining preparations',
    'Kvinna 1': 'Woman 1',
    'Kvinna 2': 'Woman 2',
    'Kvinna 3': 'Woman 3',
    'Man 1': 'Man 1',
    'Man 2': 'Man 2',
    'Man 3': 'Man 3',
    'Slutresultat': 'Final score',
    'Ställning just nu': 'Current score',
    'Avslut': 'Shots',
    'På mål': 'On target',
    'Hörnor': 'Corners',
    'Frisparkar': 'Free kicks',
    'Straffar': 'Penalties',
    'Straffmål': 'Penalty goals',
    'Självmål': 'Own goal',
    'Självmål av motståndaren': 'Opponent own goal',
    'Fälld spelare': 'Fouled player',
    'Andra gula kortet: det registreras som rött kort.':
        'Second yellow card: it is recorded as a red card.',
    'Rätta klockan': 'Correct the clock',
    'Fyll i efteråt': 'Fill in afterwards',
    'Hämta matchtruppen': 'Get the match squad',
    'Matchen registrerades inte live. Fyll i slutresultatet, så kan du sedan lägga till händelserna efteråt.':
        'The match was not recorded live. Enter the final result, and you can then add the events afterwards.',
    'Matchen är slut. Det du registrerar nu läggs in med den minut du väljer. Resultatet står kvar, och ett mål kopplas till ett av resultatets mål.':
        'The match is over. What you record now is added at the minute you choose. The result stands, and a goal is linked to one of the result\'s goals.',
    'Mål ({count} på straff)': 'Goals ({count} from penalties)',
    'Fouls': 'Fouls',
    'Gula kort': 'Yellow cards',
    'Röda kort': 'Red cards',
    'Räddningar': 'Saves',
    'Målvakter': 'Goalkeepers',
    'Nior': 'Back court players',
    'Kanter': 'Wings',
    'Utan position': 'No position',
    'Övriga positioner': 'Other positions',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Viktigt': 'Important',
    'Värde': 'Value',
    'Anteckning': 'Note',
    'Lägg till mål': 'Add goal',
    'Minut': 'Minute',
    'Text': 'Text',
    'Inga händelser registrerade i Live.': 'No events recorded in Live.',
    'Händelser på planen': 'Events on the pitch',
    'Hela': 'Full match',
    'Speltid och statistik': 'Playing time and statistics',
    'Ingen speltid än. Den räknas fram ur startelvan och bytena i Live.':
        'No playing time yet. It is calculated from the starting line-up and substitutions in Live.',
    'Skapa från händelserna': 'Generate from events',
    'Efteranalysen fylls i när matchen har spelats i Live. En match som inte registrerades live kan fyllas i efteråt där.':
        'Post-match analysis is completed after the match has been played in Live. A match that was not recorded live can be filled in afterwards there.',
    'Räknare': 'Counters',
    'Min vy': 'My view',
    'Välj vilka knappar du vill se under matchen. Valet gäller bara dig.':
        'Choose which buttons you want to see during the match. The choice applies only to you.',
    'Visa alla': 'Show all',
    'Egna knappar': 'Custom buttons',
    'Namn på knappen': 'Button name',
    'Lägg till knapp': 'Add button',
    'Period och slutsignal': 'Period and final whistle',
    'Inget registrerat än.': 'Nothing recorded yet.',
    'Flytta på planen': 'Move on pitch',
    'Skottkarta': 'Shot map',
    'Händelser': 'Events',
    'Planläge': 'Pitch mode',
    'Anfall →': 'Attack →',
    'Anfall ↑': 'Attack ↑',
    'Dubbeltryck där det händer': 'Double-tap where it happens',
    'Tryck där händelsen ska ligga': 'Tap where the event should be placed',
    'Ingen vald': 'None selected',
    'Ny händelse': 'New event',
    'En minut tidigare': 'One minute earlier',
    'En minut senare': 'One minute later',
    'Matchen och vyer': 'Match and views',
    'Valet kunde inte sparas.': 'Could not save your choice.',
    'Live på lagsidan': 'Live on the team page',
    'Kommentar (frivilligt)': 'Comment (optional)',
    'Rätta målet': 'Correct goal',
    'Uppdatera matchtruppen': 'Update match squad',
    'Rensa': 'Clear',
    'Vårt mål': 'Our goal',
    'Var avslutades det?': 'Where was the shot taken?',
    'Hoppa över': 'Skip',
    'Uppgift': 'Task',
    'Ansvarig': 'Assigned to',
    'Procent': 'Percent',
    // English acceptance follow-up: assistant, preparation, TDP and match.
    'Uppdatera uppgifter': 'Refresh tasks',
    'Assistentinställningar': 'Assistant settings',
    'Öppna mina uppgifter': 'Open my tasks',
    'Områdesinställningarna har sparats.': 'Area settings saved.',
    'Inställningarna kunde inte sparas. Försök igen.':
        'Could not save settings. Please try again.',
    'Assistentens namn har sparats.': 'Assistant name saved.',
    'Namnet kunde inte sparas. Försök igen.':
        'Could not save the name. Please try again.',
    'Assistentens profilbild har sparats.': 'Assistant profile picture saved.',
    'Profilbilden kunde inte sparas. Försök igen.':
        'Could not save the profile picture. Please try again.',
    'Visningsinställningar är inte tillgängliga just nu.':
        'Display settings are currently unavailable.',
    'Utseende och namn': 'Appearance and name',
    'Välj profilbild för din assistent. Valet följer ditt konto mellan enheter.':
        'Choose a profile picture for your assistant. Your choice follows your account across devices.',
    'Namnge min assistent': 'Name my assistant',
    'Om assistenten': 'About the assistant',
    'Ingen analys körs med AI och inga automatiska åtgärder utförs.':
        'No AI analysis is performed and no automatic actions are taken.',
    'Min kö': 'My queue',
    'Aktuellt': 'Current',
    'Historik': 'History',
    'Områdesinställningar': 'Area settings',
    'Visa i filter och historik': 'Show in filters and history',
    'Önskat leveransläge': 'Preferred delivery mode',
    'Sammanfattning': 'Summary',
    'Endast i Min assistent': 'Only in My assistant',
    'Namnet är personligt, synkas med ditt konto och visas bara för dig.':
        'The name is personal, synced with your account and visible only to you.',
    'Personligt namn': 'Personal name',
    'Undvik namn som kan förväxlas med TeamZone, support eller legitimerad vårdpersonal.':
        'Avoid names that could be confused with TeamZone, support or licensed healthcare professionals.',
    'Lämna fältet tomt för att återställa till Min assistent.':
        'Leave the field empty to restore My assistant.',
    'Tiderna visas i din lokala tidszon. Ändringen gäller bara detta tillfälle.':
        'Times are shown in your local time zone. The change applies only to this occurrence.',
    'Förberedelserna kunde inte hämtas.': 'Could not load preparations.',
    'Återstående punkter': 'Remaining items',
    'Förberedelserna är skrivskyddade.': 'Preparations are read-only.',
    'Inga återstående punkter i checklistan.': 'No remaining checklist items.',
    'Rehabstöd följer bara en beslutad plan':
        'Rehabilitation support follows an agreed plan only',
    'Valet kunde inte sparas. Uppdatera och försök igen.':
        'Could not save your choice. Refresh and try again.',
    'Tack! Kortet är arkiverat i din lista.':
        'Thank you! The card has been archived in your list.',
    'Svaret kunde inte sparas. Försök igen.':
        'Could not save your response. Please try again.',
    'Dölja den här typen?': 'Hide this type?',
    'Behåll': 'Keep',
    'Dölj typen': 'Hide type',
    'Typen är dold. Du kan visa den igen i inställningarna.':
        'This type is hidden. You can show it again in settings.',
    'Kallelserna kunde inte hämtas. Försök igen.':
        'Could not load invitations. Please try again.',
    'Aktiviteten kunde inte öppnas. Försök igen.':
        'Could not open the event. Please try again.',
    'Välkomstmeddelandet kunde inte döljas. Försök igen.':
        'Could not hide the welcome message. Please try again.',
    'Uppgifterna kunde inte hämtas. Försök uppdatera.':
        'Could not load tasks. Please refresh.',
    'Hej! Jag är din assistent.': 'Hi! I am your assistant.',
    'Jag hjälper dig att hitta det som behöver göras och komma vidare.':
        'I help you find what needs doing and take the next step.',
    'Dölj välkomstmeddelandet': 'Hide welcome message',
    'Kalenderkrockar och uppgifter inför aktiviteter som börjar inom ett dygn.':
        'Calendar conflicts and tasks for events starting within a day.',
    'Dina visningsinställningar kunde inte hämtas. Försök uppdatera.':
        'Could not load your display settings. Please refresh.',
    'Dina personliga kalenderkrockar kunde inte kontrolleras. Försök uppdatera.':
        'Could not check your personal calendar conflicts. Please refresh.',
    'Här och nu': 'Here and now',
    'Visar uppgifter som fortfarande är relevanta och som du har behörighet att se.':
        'Shows tasks that are still relevant and that you have permission to view.',
    'Sparade uppgifter – uppdatera före åtgärd.':
        'Saved tasks – refresh before taking action.',
    'Varför visas detta?': 'Why is this shown?',
    'Avsiktlig överlappning avfärdar bara detta aktivitetspar i din egen lista. Du kan återställa det under Arkiverat.':
        'Intentional overlap dismisses only this pair of events in your own list. You can restore it under Archived.',
    'Öppna aktiviteten': 'Open event',
    'Inte till hjälp': 'Not helpful',
    'Skjut upp': 'Snooze',
    'Om en timme': 'In one hour',
    'Om ett dygn': 'In one day',
    'Om en vecka': 'In one week',
    'Varför var detta inte till hjälp?': 'Why was this unhelpful?',
    'Skäl': 'Reason',
    'Ändringen kunde inte sparas. Försök igen.':
        'Could not save the change. Please try again.',
    'Uppgiftstyperna kunde inte hämtas.': 'Could not load task types.',
    'Dina visningsinställningar är sparade.':
        'Your display settings have been saved.',
    'Visa i min assistent': 'Show in my assistant',
    'Dina val följer kontot mellan enheter och gäller även räknaren på assistentknappen. Du ser bara uppgifter du har behörighet till.':
        'Your choices follow your account across devices and also apply to the assistant button count. You only see tasks you have permission to view.',
    'Visa välkomstmeddelande': 'Show welcome message',
    'Visar en kort introduktion ovanför assistentens statusknappar.':
        'Shows a short introduction above the assistant status buttons.',
    'Visa uppgifter från': 'Show tasks from',
    'Alla mina lag': 'All my teams',
    'Aktuellt lag': 'Current team',
    'Aktuellt lag följer ditt lagval i appen. Personliga kalenderkrockar visas när det valda laget ingår.':
        'The current team follows your team selection in the app. Personal calendar conflicts are shown when the selected team is involved.',
    'Typer av uppgifter': 'Task types',
    'Alla uppgiftstyper är avstängda. Assistentknappen finns kvar så att du kan aktivera dem igen.':
        'All task types are disabled. The assistant button remains available so you can enable them again.',
    'Hämta inställningarna igen': 'Reload settings',
    'Stäm av': 'Check in',
    'Ändra målet': 'Edit goal',
    'Avstämningar': 'Check-ins',
    'Ta bort avstämningen': 'Delete check-in',
    'En säsong är mellan fyra veckor och arton månader.':
        'A season lasts between four weeks and eighteen months.',
    'Inriktning': 'Vision',
    'Vilket lag vill ni vara när säsongen är slut?':
        'What kind of team do you want to be by the end of the season?',
    'Stäm av målen': 'Review goals',
    'Assistenten påminner när det är dags.':
        'The assistant reminds you when it is time.',
    'Var tredje vecka': 'Every three weeks',
    'Var fjärde vecka': 'Every four weeks',
    'Aldrig': 'Never',
    'Fas': 'Phase',
    'Vad laget arbetar med under perioden':
        'What the team works on during the period',
    'Använd förslag': 'Use suggestion',
    'Lägg till en period under Säsongen först.':
        'First add a period under Season.',
    'Hur ni vet att målet är nått': 'How you know the goal has been achieved',
    'Nytt mål': 'New goal',
    'Planen kunde inte sparas.': 'Could not save the plan.',
    'Säsongen kunde inte skapas.': 'Could not create the season.',
    'Planera säsongen': 'Plan the season',
    'Planera': 'Plan',
    'Skapa säsongsplan': 'Create season plan',
    'Klubben kan inte ändra planer i modulen just nu.':
        'The club cannot edit plans in this module right now.',
    'Säsonger': 'Seasons',
    'Ny säsong': 'New season',
    'Ny princip': 'New principle',
    'Nyckeltal': 'Metrics',
    'Nytt nyckeltal': 'New metric',
    'Lägg till princip': 'Add principle',
    'Inga principer än.': 'No principles yet.',
    'Inga värden än': 'No values yet',
    'Registrera värde': 'Record value',
    'Ändra nyckeltalet': 'Edit metric',
    'Värden': 'Values',
    'Inga värden än.': 'No values yet.',
    'Skede': 'Stage',
    'Princip': 'Principle',
    'Hur det ser ut på planen': 'What it looks like on the pitch',
    'Till exempel avslut per match': 'For example, shots per match',
    'Mål (valfritt)': 'Target (optional)',
    'Enhet': 'Unit',
    'Ny period': 'New period',
    'Ändra säsongen': 'Edit season',
    'Lagets plan': 'Team plan',
    'Delas med spelarna': 'Shared with players',
    'Ny länk': 'New link',
    'Till exempel en film eller en övning':
        'For example, a video or an exercise',
    'Syns när målen delas med spelarna.':
        'Visible when goals are shared with players.',
    'Filmer, övningar eller dokument som hör till målet.':
        'Videos, exercises or documents related to the goal.',
    'Ta bort länken': 'Delete link',
    'Ta bort mål?': 'Delete goal?',
    'Lägg till händelse': 'Add event',
    'Slutsignal?': 'Final whistle?',
    'Avsluta match': 'End match',
    'Matchläge': 'Match mode',
    'Matchinställningar': 'Match settings',
    'Korrigera tid': 'Correct time',
    'Uppdatera trupp från Deltagare': 'Update squad from Participants',
    'Matchen har inte startats.': 'The match has not started.',
    'Period och tid': 'Period and time',
    'Slutsignal': 'Final whistle',
    'Inga händelser ännu.': 'No events yet.',
    'Redigera händelse': 'Edit event',
    'Från Deltagare. Truppen låses när matchen startar.':
        'From Participants. The squad is locked when the match starts.',
    'Ingen har tackat ja eller registrerats som närvarande. Mål kan ändå registreras med okänd målskytt.':
        'No one has accepted or been marked present. Goals can still be recorded with an unknown scorer.',
    'Deltagare har ändrats – uppdatera trupp':
        'Participants have changed – update squad',
    'Sök spelare…': 'Search players…',
    'Matchtruppen saknar spelare.': 'The match squad has no players.',
    'Målskytt': 'Scorer',
    'Matchminut': 'Match minute',
    'Ange rätt matchtid just nu. Redan registrerade händelser behåller sina minuter.':
        'Enter the current match time. Events already recorded keep their minutes.',
    'Minuter per period': 'Minutes per period',
    'Vårt lag': 'Our team',
    'Anledning till rättelsen': 'Reason for correction',
    'Matchen markeras som avslutad. Tidigare matchhändelser behålls.':
        'The match is marked as completed. Previous match events are retained.',
    'Skriv matchrapport': 'Write match report',
    'Matchrapport': 'Match report',
    'Berätta kort om matchen…': 'Briefly describe the match…',
    'Inga förberedelser ännu.': 'No preparations yet.',
    'Fler val': 'More options',
    'Öppna matchläge': 'Open match mode',
    'Resultat, tidtagning och målhändelser': 'Score, timer and goal events',
    'Byt namn': 'Rename',
    'Ta bort fil?': 'Delete file?',
    'Tidigare använda': 'Previously used',
    'Din text finns kvar. Den sparade versionen har ändrats.':
        'Your text is retained. The saved version has changed.',
    'Målet kunde inte tas bort.': 'Could not delete the goal.',
    'Sätt mål som ni följer upp efteråt, till exempel närvaro eller skott på mål.':
        'Set goals to follow up afterwards, such as attendance or shots on target.',
    'Åtgärder för målet': 'Goal actions',
    'Eget nyckeltal': 'Custom metric',
    'Ja/nej': 'Yes/no',
    'Skala 1–5': 'Scale 1–5',
    'Räknas automatiskt av TeamZone.': 'Calculated automatically by TeamZone.',
    'Mål: ja': 'Target: yes',
    'Mål: nej': 'Target: no',
    'Minst': 'At least',
    'Högst': 'At most',
    'Visa målet för spelarna': 'Show goal to players',
    'Blir ett gemensamt lagmål på eventet.':
        'Becomes a shared team goal for the event.',
    'Spara mål': 'Save goal',
    'Värdet kunde inte sparas.': 'Could not save the value.',
    'Uppföljningen är klar': 'Follow-up complete',
    'Att göra': 'To do',
    'Registrera': 'Record',
    'Öppna matchläget': 'Open match mode',
    'Visa deltagare': 'Show participants',
    'Inga mål är satta. Lägg till mål under Förberedelser.':
        'No goals have been set. Add goals under Preparations.',
    'Utfall': 'Outcome',
    'Truppen': 'Squad',
    'Säsongen': 'Season',
    'Spelidé': 'Playing philosophy',
    'Språk': 'Language',
    'Enhetens språk': 'Device language',
    'Språkvalet sparas på den här enheten.':
        'The language choice is saved on this device.',
    'Språkvalet kunde inte sparas på enheten.':
        'The language choice could not be saved on this device.',
    // Module and training copy (2026-10-25 localization review).
    'Beta': 'Beta',
    'Ingår': 'Included',
    'Ingår inte': 'Not included',
    'Skrivskyddad': 'Read-only',
    'Ange en minut mellan 0 och 300.': 'Enter a minute between 0 and 300.',
    'Ansökningar om lagsida': 'Team page requests',
    'Anteckning (frivilligt)': 'Note (optional)',
    'Byggs nu.': 'Under development.',
    'Bytesplan': 'Substitution plan',
    'Bytesplanen ser bara ledarna.':
        'Only coaches can see the substitution plan.',
    'Efteranalys': 'Post-match analysis',
    'Formation': 'Formation',
    'Fyll i': 'Fill in',
    'Förberedelse': 'Preparation',
    'Föregående match': 'Previous match',
    'har inte svarat': 'have not responded',
    'In': 'On',
    'Inga fler spelare att välja.': 'No more players to choose from.',
    'Inga matchmål än. De sätts under Förberedelser i aktiviteten.':
        'No match goals yet. Set them under Preparation in the event.',
    'Ingen kommande match.': 'No upcoming match.',
    'Ingen kommande match. Matcher läggs in i kalendern i TeamZone.':
        'No upcoming match. Add matches in the TeamZone calendar.',
    'Ingen är kallad till nästa match än.':
        'No one has been called up for the next match yet.',
    'Inställd': 'Cancelled',
    'Klubbens roller': 'Club roles',
    'Lagens säsongsplanering': "The teams' season planning",
    'Supportens åtgärder': "Support's actions",
    'Vad TeamZones support har gjort i klubben, och varför.':
        'What TeamZone support has done in the club, and why.',
    'Supportens åtgärder kunde inte hämtas.':
        "Support's actions could not be loaded.",
    'Här ser du vad TeamZones support har gjort i klubben och varför. Klubbadmins får en notis varje gång.':
        'What TeamZone support has done in the club and why. Club admins get a notification each time.',
    'Supporten har inte ändrat något i klubben.':
        'Support has not changed anything in the club.',
    'Ny klubbadmin': 'New club admin',
    'Klubbadmin borttagen': 'Club admin removed',
    'Styrelseändring genomförd': 'Board change applied',
    'Styrelseändring avbruten': 'Board change cancelled',
    'Motivering': 'Reason',
    'Läs varje lags plan. Aktiviteterna och närvaron öppnar du i kalendern.':
        "Read each team's plan. Open the activities and attendance in the calendar.",
    // Klubb: the club administrator's page.
    'Att hantera': 'To handle',
    'Öppna kön': 'Open the queue',
    'Lag och uppdrag': 'Teams and roles',
    'lag': 'teams',
    'Klubbens utseende och status': "The club's look and status",
    'Klubbens abonnemang i TeamZone': "The club's TeamZone subscription",
    'Klubbsidan är för klubbens administratörer.':
        "The club page is for the club's administrators.",
    'Lag, behörigheter, klubbmärke, färger och verifiering':
        'Teams, permissions, badge, colours and verification',
    'Klubbadmin': 'Club admin',
    // Medlemsregister.
    'Barn och ungdom': 'Children and youth',
    'Vuxen': 'Adult',
    'Stödmedlem': 'Supporting member',
    'Okänd kategori': 'Unknown category',
    'Registret är exporterat.': 'The register has been exported.',
    'Registret kunde inte exporteras.': 'The register could not be exported.',
    'Medlemsregister': 'Member register',
    'Exportera som CSV': 'Export as CSV',
    'Sök på namn': 'Search by name',
    'Medlemmar': 'Members',
    'Ej medlemmar': 'Not members',
    'Utan lag': 'Without a team',
    'personer': 'people',
    'person': 'person',
    'medlem': 'member',
    'Ingen matchar sökningen.': 'No one matches the search.',
    'Klubbuppdrag': 'Club role',
    'Inget lag': 'No team',
    'Ej medlem': 'Not a member',
    'Via barnet': 'Through the child',
    // Avgifter och familjer.
    'Avgifter': 'Fees',
    'Medlemsavgifter och lagavgifter, med familjerabatt':
        'Membership and team fees, with a family discount',
    'Medlemsavgift': 'Membership fee',
    'Lagavgift': 'Team fee',
    'Ny avgiftsomgång': 'New fee round',
    'Ändra avgiftsomgång': 'Change fee round',
    'Avgiftsomgång': 'Fee round',
    'Familjer': 'Families',
    'Inga avgiftsomgångar än. Skapa till exempel årets medlemsavgift eller en lagavgift.':
        "No fee rounds yet. Create, for example, this year's membership fee or a team fee.",
    'förfaller': 'due',
    'avgift': 'fee',
    'avgifter': 'fees',
    'Skapa avgifterna?': 'Create the fees?',
    'Ta bort utkastet?': 'Delete the draft?',
    'Beloppen låses. Ingen får något meddelande än.':
        'The amounts are locked. No one gets a message yet.',
    'Utkastet tas bort.': 'The draft is deleted.',
    'Skapa avgifterna': 'Create the fees',
    'Avgifterna är skapade.': 'The fees have been created.',
    'Någon annan har ändrat omgången. Öppna den igen.':
        'Someone else has changed the round. Open it again.',
    'Det gick inte. Försök igen.': 'That did not work. Try again.',
    'att betala': 'to pay',
    'familjerabatt': 'family discount',
    'Utkast. Avgifterna räknas om tills de skapas. Ingen får något meddelande än.':
        'Draft. The fees are recalculated until they are created. No one gets a message yet.',
    'Får ingen avgift, kategori saknas (inget födelseår)':
        'Gets no fee, category missing (no year of birth)',
    'Ange kategori i medlemsregistret.':
        'Set the category in the member register.',
    'Ta bort utkastet': 'Delete the draft',
    'Omgången ger inga avgifter.': 'The round gives no fees.',
    'per spelare': 'per player',
    'rabatt från andra syskonet': 'discount from the second sibling',
    'högst': 'at most',
    'per familj': 'per family',
    'betalas av': 'paid by',
    'familj med': 'family with',
    'täcks av familjetaket': 'covered by the family cap',
    'rabatt': 'discount',
    'Skriv beloppen i kronor, till exempel 300.':
        'Enter the amounts in kronor, for example 300.',
    'Ange ett belopp för minst en kategori.':
        'Enter an amount for at least one category.',
    'Ange beloppet per spelare.': 'Enter the amount per player.',
    'Välj lag.': 'Choose a team.',
    'Syskonrabatten anges i procent, 1–100.':
        'The sibling discount is a percentage, 1–100.',
    'Skriv taket i kronor, till exempel 800.':
        'Enter the cap in kronor, for example 800.',
    'Omgången kunde inte sparas. Försök igen.':
        'The round could not be saved. Try again.',
    'För alla som är medlemmar, med belopp per kategori.':
        'For everyone who is a member, with an amount per category.',
    'För spelarna i ett lag, med samma belopp per spelare.':
        'For the players in a team, with the same amount per player.',
    'Sista betalningsdag': 'Last day to pay',
    'Belopp per kategori': 'Amount per category',
    'Familjerabatt': 'Family discount',
    'Valfritt. Den dyraste avgiften i en familj betalas hel, rabatten gäller syskonen. Taket begränsar familjens summa.':
        "Optional. The most expensive fee in a family is paid in full, the discount applies to the siblings. The cap limits the family's total.",
    'Rabatt från andra syskonet': 'Discount from the second sibling',
    'Högst per familj': 'At most per family',
    'Belopp per spelare': 'Amount per player',
    'Medlemmar med en gemensam vårdnadshavare blir en familj för familjerabatten. Ändra om det har blivit fel, till exempel när föräldrarna bor isär.':
        'Members with a shared guardian form one family for the family discount. Change it if it is wrong, for example when the parents live apart.',
    'Inga familjer med fler än en medlem.':
        'No families with more than one member.',
    'Ändrad för hand': 'Changed by hand',
    'Flytta ut': 'Move out',
    'Följ vårdnadshavarna igen': 'Follow the guardians again',
    'Lägg till i familjen': 'Add to the family',
    // Betalstatus.
    'Betald': 'Paid',
    'Täcks av familjetaket': 'Covered by the family cap',
    'Efterskänkt': 'Waived',
    'Makulerad': 'Cancelled',
    'Obetald': 'Unpaid',
    'Swish': 'Swish',
    'Bank': 'Bank',
    'Kontant': 'Cash',
    'Avgifterna är exporterade.': 'The fees have been exported.',
    'Avgifterna kunde inte exporteras.': 'The fees could not be exported.',
    'markerad som betald': 'marked as paid',
    'markerade som betalda': 'marked as paid',
    'Avgiften är efterskänkt.': 'The fee is waived.',
    'Avgiften är obetald igen.': 'The fee is unpaid again.',
    'Någon annan har ändrat avgiften. Listan är uppdaterad.':
        'Someone else has changed the fee. The list is updated.',
    'Betalt': 'Paid',
    'Obetalt': 'Unpaid',
    'Obetalda': 'Unpaid',
    'Betalda': 'Paid',
    'Efterskänkta': 'Waived',
    'Välj alla obetalda': 'Select all unpaid',
    'Markera betalda': 'Mark as paid',
    'Inga avgifter här.': 'No fees here.',
    'Betalas av': 'Paid by',
    'Markera betald': 'Mark as paid',
    'Efterskänk': 'Waive',
    'Ändra till obetald': 'Change to unpaid',
    'Betalningsdag': 'Payment day',
    'Anteckning (valfri)': 'Note (optional)',
    'Efterskänk avgiften?': 'Waive the fee?',
    'Anledning (valfri)': 'Reason (optional)',
    'obetalda': 'unpaid',
    'av': 'of',
    // E-mail in the register, Mina avgifter in settings (2026-11-11).
    'E-post för påminnelser': 'E-mail for reminders',
    'Personen har inget konto i TeamZone. Påminnelser om avgifter går hit, och för ett barn till vårdnadshavarnas adresser.':
        "The person has no TeamZone account. Fee reminders go here, and for a child to the guardians' addresses.",
    'Det ser inte ut som en e-postadress.':
        'That does not look like an e-mail address.',
    'Adressen kunde inte sparas. Försök igen.':
        'The address could not be saved. Try again.',
    'Medlems- och lagavgifter för dig och dina barn, och hur du betalar.':
        'Membership and team fees for you and your children, and how to pay.',
    // Fee reminders by e-mail (2026-11-11).
    'Personen och vårdnadshavarna får en notis i inkorgen och en push. Den som saknar konto får ett mejl om klubben har e-postadressen.':
        'The person and the guardians get a notification in the inbox and a push. Anyone without an account gets an e-mail if the club has their address.',
    'kan inte nås, de saknar både konto och e-postadress.':
        'cannot be reached, they have neither an account nor an e-mail address.',
    'i appen': 'in the app',
    'och': 'and',
    'mejl': 'e-mails',
    // Placing an applicant on approval (2026-11-11).
    'Placera i': 'Place in',
    'Där personen sökte': 'Where they applied',
    'Klubben, utan lag': 'The club, without a team',
    // Roles in the register's person card (2026-11-11).
    'Roller': 'Roles',
    'Klubben måste ha minst en klubbadmin.':
        'The club must have at least one club admin.',
    'Ta bort rollen': 'Remove the role',
    'Personen har ingen roll i klubben.': 'The person has no role in the club.',
    'Lägg till roll': 'Add a role',
    'Lagen kunde inte hämtas.': 'The teams could not be loaded.',
    'Klubbadmin och andra klubbuppdrag ger du under Klubbens roller.':
        'Club admin and the other club roles are given under Club roles.',
    'Du kan inte ta bort din egen roll som funktionär.':
        'You cannot remove your own functionary role.',
    'Du kan inte ta bort din egen ledarroll.':
        'You cannot remove your own leader role.',
    'Personen är redan spelare i ett annat lag.':
        'The person is already a player in another team.',
    'Rollen har ändrats av någon annan. Stäng och öppna igen.':
        'Someone else changed the role. Close and open again.',
    'Rollen kunde inte sparas. Försök igen.':
        'The role could not be saved. Try again.',
    'Styrelse och funktionärer hör till hela klubben. Personen läggs i klubben, inte i laget.':
        'The board and functionaries belong to the whole club. The person is placed in the club, not in the team.',
    // Applying to the club (2026-11-11).
    'Klubben': 'The club',
    'Klubben – medlem eller styrelse, utan lag':
        'The club – member or board, without a team',
    'Styrelse eller funktionär': 'Board or official',
    'Klubbadmin godkänner ansökan och ger sedan styrelseroll och behörigheter.':
        'The club admin approves the application and then gives the board role and permissions.',
    'Klubbkod': 'Club code',
    'Ansökan till klubben som medlem eller styrelse, utan lag':
        'Apply to the club as a member or board, without a team',
    'Koden kunde inte skapas.': 'The code could not be created.',
    'Koden kunde inte visas.': 'The code could not be shown.',
    'Den som får koden klistrar in den under "Har du fått en inbjudan?" eller Profil → Använd inbjudan eller lagkod. Du godkänner ansökan under Medlemsansökningar.':
        'Whoever gets the code pastes it under "Have you been invited?" or Profile → Use invitation or team code. You approve the application under Membership applications.',
    'En klubbkod låter någon ansöka till klubben utan att välja lag: som medlem i klubben (stödmedlem, förälder, ideell) eller som styrelse eller funktionär. Ansökan godkänns av klubbadmin. Styrelseroll och behörigheter ger du sedan under Klubbens roller.':
        "A club code lets someone apply to the club without choosing a team: as a member of the club (supporting member, parent, volunteer) or as board or official. The club admin approves the application. You then give the board role and permissions under Club roles.",
    'Ny kod': 'New code',
    'Aktiva koder': 'Active codes',
    'Inga aktiva klubbkoder.': 'No active club codes.',
    'använd': 'used',
    'Visa': 'Show',
    // Who is applying (2026-11-11).
    'Skriv ditt för- och efternamn.': 'Enter your first and last name.',
    'Vad heter du?': 'What is your name?',
    'Ledaren som godkänner dig ser ditt namn. Skriv det innan du går med i ett lag.':
        'The leader who approves you sees your name. Enter it before you join a team.',
    'För- och efternamn': 'First and last name',
    'Spara namn': 'Save name',
    'Med lagkod': 'With a team code',
    'Hittade laget själv': 'Found the team',
    'Ansökte': 'Applied',
    // A team code in the waiting room.
    'Ansökan är skickad till laget. Du kommer in när en ledare har godkänt den.':
        'Your request has been sent to the team. You get in once a leader has approved it.',
    // Påminnelser och Mina avgifter.
    'Påminn obetalda': 'Remind unpaid',
    'Påminn valda': 'Remind selected',
    'kan inte nås': 'cannot be reached',
    'påmind': 'reminded',
    'Skicka påminnelse?': 'Send a reminder?',
    'obetald avgift': 'unpaid fee',
    'obetalda avgifter': 'unpaid fees',
    'Personen och vårdnadshavarna får en notis i inkorgen och en push.':
        'The person and the guardians get a notification in the inbox and a push.',
    'kan inte nås, de saknar konto i TeamZone.':
        'cannot be reached, they have no TeamZone account.',
    'En avgift som påmints senaste dygnet hoppas över.':
        'A fee reminded in the last day is skipped.',
    'Påminnelse om': 'Reminder about',
    'till': 'to',
    'mottagare': 'recipients',
    'påmindes nyss och hoppades över.': 'were reminded recently and skipped.',
    'Kan inte nås': 'Cannot be reached',
    'Så betalar man': 'How to pay',
    'Inte angivet. Skriv till exempel Swish-nummer och vad betalningen ska märkas med.':
        'Not given. Enter, for example, the Swish number and what to mark the payment with.',
    'Swish 123 456 78 90. Märk betalningen med namn och avgift.':
        'Swish 123 456 78 90. Mark the payment with the name and fee.',
    'Mina avgifter': 'My fees',
    'Du har inga obetalda avgifter.': 'You have no unpaid fees.',
    'Att betala': 'To pay',
    'Så betalar du': 'How to pay',
    'Klubben markerar avgiften som betald när betalningen har kommit in.':
        'The club marks the fee as paid once the payment has arrived.',
    'Någon annan har ändrat personen. Stäng och öppna igen.':
        'Someone else has changed this person. Close and open again.',
    'Efter födelseår (okänt)': 'By year of birth (unknown)',
    'Efter födelseår': 'By year of birth',
    'Har konto i TeamZone': 'Has a TeamZone account',
    'Har inget konto i TeamZone': 'Has no TeamZone account',
    'Medlem i klubben': 'Member of the club',
    'Spelare, ledare och funktionärer är medlemmar om inget annat sägs.':
        'Players, leaders and officials are members unless stated otherwise.',
    'Medlemskategori': 'Membership category',
    'Alla i klubben, vem som är medlem och i vilken kategori':
        'Everyone in the club, who is a member and in which category',
    'Publicering': 'Publishing',
    'kommer': 'attending',
    'kommer inte': 'not attending',
    'Laget har inga spelare än.': 'The team has no players yet.',
    'Live': 'Live',
    'Lägg till avbytare': 'Add substitute',
    'Lägg till länk': 'Add link',
    'Länkar': 'Links',
    'Länken kunde inte läggas till. Den ska börja med https://.':
        'The link could not be added. It must start with https://.',
    'Länken kunde inte ändras.': 'The link could not be changed.',
    'Matcherna kunde inte hämtas.': 'Matches could not be loaded.',
    'Matchmål': 'Match goals',
    'Matchplan': 'Match plan',
    'Matchplanen kunde inte hämtas. Försök igen.':
        'The match plan could not be loaded. Try again.',
    'Matchplanen kunde inte sparas.': 'The match plan could not be saved.',
    'Matchplanen är sparad.': 'Match plan saved.',
    'Minut (frivilligt)': 'Minute (optional)',
    'Moduler': 'Modules',
    'Fler moduler': 'More modules',
    'Modulerna kunde inte hämtas.': 'Modules could not be loaded.',
    'Mot': 'Against',
    'Någon annan har ändrat matchplanen. Den senaste versionen visas nu.':
        'Someone else changed the match plan. The latest version is now shown.',
    'Någon annan har ändrat uppställningen. Den senaste versionen visas nu.':
        'Someone else changed the line-up. The latest version is now shown.',
    'Nästa match': 'Next match',
    'Planerat byte': 'Planned substitution',
    'Publicerad för spelarna': 'Published for players',
    'på planen': 'on the pitch',
    'Spelade': 'Played',
    'Spelar': 'Playing',
    'spelare': 'players',
    'Spelarna ser de delar som visas, när planen är publicerad.':
        'Players can see the visible sections once the plan is published.',
    'T.ex. vid trötthet eller om vi leder':
        'E.g. when tired or if we are ahead',
    'T.ex. video på motståndaren eller ett dokument om fasta situationer.':
        'E.g. opponent video or a document about set pieces.',
    'Tillbaka till TeamZone': 'Back to TeamZone',
    'tryck för att välja spelare, dra för att flytta':
        'tap to choose players, drag to move',
    'Uppställning': 'Line-up',
    'Uppställningen kunde inte hämtas. Försök igen.':
        'The line-up could not be loaded. Try again.',
    'Uppställningen kunde inte sparas.': 'The line-up could not be saved.',
    'Uppställningen är inte publicerad än.':
        'The line-up has not been published yet.',
    'Uppställningen är sparad.': 'Line-up saved.',
    'Ut': 'Off',
    'Klubbadmin, kansli, publicering, domare, trygghet och ekonomi':
        'Club admin, office, publishing, referees, safeguarding and economy',
    'Visa uppställningen för spelarna': 'Show the line-up to players',
    'Välj spelare': 'Choose players',
    'Ändras under Förberedelser i aktiviteten och följs upp efter matchen.':
        'Edit under Preparation in the event and review after the match.',
    'Öppna matchen': 'Open match',
    'Ny övning': 'New exercise',
    'Ändra övningen': 'Edit exercise',
    'Övning': 'Exercise',
    'Till exempel rondo 5 mot 2': 'For example, a 5v2 rondo',
    'Skede som tränas (valfritt)': 'Game phase to train (optional)',
    'Inget skede': 'No phase',
    'med boll': 'with the ball',
    'utan boll': 'without the ball',
    'Organisation': 'Organisation',
    'Yta, antal spelare, regler': 'Area, number of players, rules',
    'Coachpunkter': 'Coaching points',
    'Vad ledarna lyfter under övningen':
        'What coaches emphasise during the exercise',
    'Utvärdering': 'Evaluation',
    'Passet är inte utvärderat än.': 'The session has not been evaluated yet.',
    'Ändra utvärderingen': 'Edit evaluation',
    'Utvärdera passet': 'Evaluate session',
    'Ingen kallelse eller närvaro registrerad.':
        'No callups or attendance recorded.',
    'närvaron är inte registrerad': 'attendance has not been recorded',
    'Utvärderingen är sparad.': 'Evaluation saved.',
    'Utvärderingen har ändrats av någon annan. Stäng och öppna den igen.':
        'Someone else changed the evaluation. Close and reopen it.',
    'Utvärderingen kunde inte sparas.': 'The evaluation could not be saved.',
    'Hur gick passet?': 'How did the session go?',
    'Nådde ni målen för träningen?': 'Did you reach the training goals?',
    'Övningarna': 'Exercises',
    'Vad fungerade?': 'What worked?',
    'Det ni vill behålla': 'What you want to keep',
    'Vad gör ni annorlunda?': 'What would you do differently?',
    'Det som inte fungerade': 'What did not work',
    'Till nästa pass': 'For the next session',
    'Det ni tar med er': 'What you will take forward',
    'Ett tryck gör den till passets träningsfokus.':
        'Tap to use it as the session\'s training focus.',
    'Tips för perioden': 'Tips for this period',
    'Träningspass': 'Training session',
    'Publicerat för spelarna': 'Published for players',
    'Utkast, bara ledarna ser det': 'Draft, visible to coaches only',
    'Träningsfokus': 'Training focus',
    'Inget pass planerat än.': 'No session planned yet.',
    'Ändra i träningsmodulen': 'Edit in the Training module',
    'Planera passet': 'Plan session',
    'Öppna i träningsmodulen': 'Open in the Training module',
    'Passet är sparat och visas för spelarna.':
        'Session saved and visible to players.',
    'Passet är sparat. Bara ledarna ser det.':
        'Session saved. Only coaches can see it.',
    'Passet har ändrats av någon annan. Det senaste visas nu, gör dina ändringar igen.':
        'Someone else changed the session. The latest version is now shown; make your changes again.',
    'Passet kunde inte sparas.': 'The session could not be saved.',
    'Passet sparades inte: att länka en tavla kräver Tacticsboard. Ta bort den nya tavlan och spara igen.':
        'The session was not saved: linking a board needs Tacticsboard. Remove the new board and save again.',
    'Lämna utan att spara?': 'Leave without saving?',
    'Dina ändringar i passet sparas inte.':
        'Your changes to the session will not be saved.',
    'Stanna': 'Stay',
    'Lämna': 'Leave',
    'Passet kunde inte hämtas. Försök igen.':
        'The session could not be loaded. Try again.',
    'Ledarna har inte publicerat något pass för träningen än.':
        'The coaches have not published a session for this training yet.',
    'Till exempel press och återerövring':
        'For example, pressing and regaining possession',
    'Övningar': 'Exercises',
    'Träningsplanen från eventet': 'Training plan from the event',
    'Visa passet för spelarna': 'Show the session to players',
    'Spelarna ser övningarna, tiderna, organisationen och coachpunkterna.':
        'Players can see the exercises, timings, organisation and coaching points.',
    'Fokus, anteckningar, material, uppgifter och filer kunde inte hämtas. Försök igen.':
        'Focus, notes, equipment, tasks and files could not be loaded. Try again.',
    'Lägg till övning': 'Add exercise',
    'Inga övningar än.': 'No exercises yet.',
    'Flytta upp': 'Move up',
    'Flytta ned': 'Move down',
    'Träningarna kunde inte hämtas. Passen planeras av ledare med behörighet för träningsupplägg.':
        'Training sessions could not be loaded. Sessions are planned by coaches with training planning permission.',
    'Inga kommande träningar': 'No upcoming training sessions',
    'Lägg in träningar i kalendern, så planerar du passen här.':
        'Add training sessions to the calendar, then plan them here.',
    'Inga fler kommande träningar.': 'No more upcoming training sessions.',
    'Inga tidigare träningar.': 'No past training sessions.',
    'Träningarna kunde inte hämtas.': 'Training sessions could not be loaded.',
    'Ej utvärderad': 'Not evaluated',
    'Utvärderad': 'Evaluated',
    'Imorgon': 'Tomorrow',
    'Inget pass planerat än': 'No session planned yet',
    'Öppna passet': 'Open session',
    'Publicerat': 'Published',
    'Inget pass': 'No session',
    'Uppvärmning': 'Warm-up',
    'Huvuddel': 'Main part',
    'Avslutning': 'Cool-down',
    'Ja': 'Yes',
    'Delvis': 'Partly',
    'Nej': 'No',
    'Bra': 'Good',
    'Okej': 'Okay',
    'Mindre bra': 'Not so good',
    'Komma till avslut och göra mål': 'Creating chances and scoring',
    'Speluppbyggnad': 'Build-up play',
    'Kontring/omställning': 'Counter-attacking and transitions',
    'Anfallsspel': 'Attacking play',
    'Förhindra och rädda avslut': 'Preventing and saving shots',
    'Förhindra speluppbyggnad': 'Preventing build-up play',
    'Återerövring av boll': 'Regaining possession',
    'Försvarsspel': 'Defending',
    'Målet nått': 'Goal reached',
    'Senast ändrad av': 'Last changed by',
    'Senast ändrat av': 'Last changed by',
    'Från lagets plan': 'From the team plan',
    'Mål framåt': 'Upcoming goals',
    'Spelprinciper': 'Playing principles',
    // Copy that reached feature() without English (2026-10-11 review).
    'Ändra uppgifterna under Kontakt.': 'Change the details under Contact.',
    'Ändra adressen under Kontakt.': 'Change the address under Contact.',
    'Bilden kunde inte komprimeras till rätt storlek. Välj en annan bild.':
        'The image could not be compressed to the right size. Choose another image.',
    'Adresser': 'Addresses',
    'Hantera adresser och välj kontaktadress per klubb.':
        'Manage addresses and choose a contact address per club.',
    'Kontakt': 'Contact',
    'Roll/titel': 'Role/title',
    'Begär radering av mitt konto': 'Request deletion of my account',
    'TeamZone granskar begäran innan kontot tas bort. Verksamhetshistorik bevaras i anonymiserad form så att lagets event, närvaro och statistik fortsätter fungera.':
        'TeamZone reviews the request before the account is removed. Activity history is kept in anonymised form so the team\'s events, attendance and statistics keep working.',
    'Jag förstår att kontot inte kan återställas efter godkänd radering.':
        'I understand that the account cannot be restored once the deletion is approved.',
    'Skicka begäran': 'Send request',
    'Begäran är skickad': 'Request sent',
    'TeamZone granskar ärendet. Kontot fungerar tills begäran har godkänts och slutförts.':
        'TeamZone is reviewing the case. The account keeps working until the request has been approved and completed.',
    'Begäran kunde inte skickas': 'The request could not be sent',
    'Det kan redan finnas ett öppet ärende. Försök igen senare eller kontakta TeamZone.':
        'There may already be an open case. Try again later or contact TeamZone.',
    'Personligt': 'Personal',
    'Radera konto': 'Delete account',
    'Du kan begära global radering av din identitet. TeamZone granskar alltid begäran innan kontot tas bort.':
        'You can request global deletion of your identity. TeamZone always reviews the request before the account is removed.',
    'Ange minst 2 tecken.': 'Enter at least 2 characters.',
    'Beslutsmotivering': 'Reason for decision',
    'Verifieringen kunde inte uppdateras. Läs om kön och försök igen.':
        'The verification could not be updated. Reload the queue and try again.',
    'Kontot tas bort från Auth och kan inte längre användas för inloggning. Neutral historik och audit bevaras.':
        'The account is removed from Auth and can no longer be used to sign in. Neutral history and audit are kept.',
    'Personradering': 'Person deletion',
    'Åtgärden kunde inte slutföras. Ärendet ligger kvar för säkert återförsök.':
        'The action could not be completed. The case remains for a safe retry.',
    'Klubben och laget skapas eller kopplas till en befintlig officiell klubb. Sökanden blir klubbfunktionär och får administrativ behörighet.':
        'The club and team are created or linked to an existing official club. The applicant becomes a club functionary with administrative permissions.',
    'Klubbverifieringarna kunde inte laddas.':
        'The club verifications could not be loaded.',
    'Godkänn och radera': 'Approve and delete',
    'Godkänn och registrera': 'Approve and register',
    'Globala personraderingar': 'Global person deletions',
    'Endast separata support-admins kan granska. Godkännande tar bort användarens inloggningskonto.':
        'Only separate support admins can review. Approval removes the user\'s sign-in account.',
    'Inga globala raderingsärenden.': 'No global deletion cases.',
    'Motståndare': 'Opponent',
    'Matchplats': 'Venue',
    'Delningen kunde inte sparas. Ladda om och försök igen.':
        'The sharing could not be saved. Reload and try again.',
    'Kallelsen kunde inte ändras. Listan kan ha ändrats. Ladda om och försök igen.':
        'The callup could not be changed. The list may have changed. Reload and try again.',
    'Klubbens publika sida': 'The club\'s public page',
    'Vald publik lagsida': 'Selected public team page',
    'Visa på klubbens publika sida': 'Show on the club\'s public page',
    'Nyheten kan läsas utan inloggning.':
        'The news item can be read without signing in.',
    'Var ska nyheten visas?': 'Where should the news appear?',
    'Lagets publika sida är inte publicerad än. Nyheten syns där när den blir det.':
        "The team's public page is not published yet. The news appears there once it is.",
    'Visa på lagets publika sida och i följarnas flöde':
        'Show on the team\'s public page and in followers\' feeds',
    'Välj minst en publik klubb- eller lagsida.':
        'Choose at least one public club or team page.',
    'Nyheten visas på dessa publika sidor':
        'The news item is shown on these public pages',
    'Titel, tid och typ publiceras. Plats och slutresultat kräver separata val.':
        'Title, time and type are published. Place and final score need separate choices.',
    'Återaktiveringen kunde inte sparas. Personen kan redan vara aktiv i ett annat lag.':
        'The reactivation could not be saved. The person may already be active in another team.',
    'Välj en eller flera spelare. Tidigare lagtillhörighet och historik bevaras.':
        'Choose one or more players. Earlier team membership and history are kept.',
    'Personen kunde inte sparas. Kontrollera uppgifterna och ladda om innan du försöker igen.':
        'The person could not be saved. Check the details and reload before you try again.',
    'Nuvarande lagtillhörighet avslutas och historiken bevaras.':
        'The current team membership ends and the history is kept.',
    'Spelaren flyttas till Arkiverade. Namn, matcher, närvaro och annan historik bevaras.':
        'The player is moved to Archived. Name, matches, attendance and other history are kept.',
    'Din roll saknar behörighet att visa de här uppgifterna.':
        'Your role is not allowed to see these details.',
    'Åtgärden kunde inte sparas. Ladda om och försök igen.':
        'The action could not be saved. Reload and try again.',
    // Laget → Statistik, the fifth bottom-bar button and Arbetsytor.
    'Lagstatistik': 'Team statistics',
    'Turneringar': 'Tournaments',
    'Tröjnummer': 'Shirt number',
    'Lagkapten': 'Captain',
    'Kapten och spelarråd': 'Captain and player council',
    'Bara spelare i laget kan vara kapten eller med i spelarrådet.':
        'Only players in the team can be captain or in the player council.',
    'Vice kapten': 'Vice captain',
    'Spelarrådet': 'Player council',
    'Med i spelarrådet': 'In the player council',
    'Spelarrådet har en egen chatt, Spelarråd, tillsammans med lagets ledare.':
        "The player council has its own chat, Spelarråd, with the team's leaders.",
    'Laget har en lagkapten och en vice kapten. Har någon annan rollen flyttas den hit.':
        'A team has one captain and one vice captain. If someone else has the role, it moves here.',
    'Tröjnumret är ett heltal 0–999.':
        'The shirt number is a whole number 0–999.',
    'Tröjnumret används redan av en annan spelare i laget.':
        'Another player in the team already has that shirt number.',
    '30 dagar': '30 days',
    '90 dagar': '90 days',
    'I år': 'This year',
    'Inga aktiviteter under perioden': 'No activities in this period',
    'Statistiken visas när laget har genomfört aktiviteter.':
        'Statistics appear once the team has held activities.',
    'Svar på kallelser': 'Callup answers',
    'Sena ankomster': 'Late arrivals',
    'Närvaro per månad': 'Attendance per month',
    'Lägst närvaro': 'Lowest attendance',
    'Spelare med minst tre räknade aktiviteter.':
        'Players with at least three counted activities.',
    'Närvaron räknas på aktiviteter där personen var kallad (eller där aktiviteten saknade kallelser). Närvarande, sen och delvis räknas som närvaro. Närvaro utan kallelse visas separat och påverkar inte andelen. Oregistrerad närvaro räknas inte. Lagets andelar gäller spelarna. Tryck på en person för hens egen statistik.':
        'Attendance is counted for activities the person was called to (or that had no callups). Present, late and partial count as attended. Attendance without a callup is shown separately and does not affect the rate. Unregistered attendance is not counted. Team rates are about the players. Tap a person for their own statistics.',
    'Närvaro utan kallelse': 'Attendance without callup',
    'Kallelse (rättelse i efterhand)': 'Callup (correction after the fact)',
    'Markera som kallad': 'Mark as called',
    'Inte svarat': 'Not answered',
    'Ta bort kallelse': 'Remove callup',
    'Matchformat': 'Match format',
    'Få notiser om kallelser och meddelanden?':
        'Get notifications about callups and messages?',
    'TeamZone kan meddela dig när du får en kallelse, en påminnelse eller ett nytt meddelande. Notisen visar typ av aktivitet, lag och tid – aldrig namn eller meddelandetext. Du kan ändra det i Inställningar.':
        'TeamZone can tell you when you get a callup, a reminder or a new message. A notification shows the type of activity, the team and the time – never names or message text. You can change this in Settings.',
    'Tillåt notiser': 'Allow notifications',
    'Inte nu': 'Not now',
    'Samling': 'Assembly',
    'kl.': 'at',
    'Format': 'Format',
    'Perioder': 'Periods',
    'Min per period': 'Min per period',
    'Matchen har startat. Perioderna ändras i matchläget.':
        'The match has started. Change the periods in match mode.',
    'Speltid {minutes} min': 'Playing time {minutes} min',
    'Ange 1–120 minuter per period.': 'Enter 1–120 minutes per period.',
    'Matchen skapades men format och perioder kunde inte sparas. Ändra dem under Redigera event.':
        'The match was created but its format and periods could not be saved. Change them under Edit event.',
    'Format och perioder kunde inte sparas. Försök igen.':
        'Format and periods could not be saved. Try again.',
    'Ger nya matcher rätt längd i kalendern. Utan val gäller 11v11.':
        'Gives new matches the right length in the calendar. 11v11 unless chosen.',
    'Upprepas': 'Repeats',
    'Varje vecka': 'Every week',
    'Varannan vecka': 'Every other week',
    'Varje månad': 'Every month',
    'Serien ska ha 2–104 tillfällen. Ändra slutdatum eller intervall.':
        'The series must have 2–104 occurrences. Change the end date or interval.',
    'Information till deltagarna': 'Information for participants',
    'Lagen kan se eventet och får samma mottagare. Rättigheter ändras sedan under Dela event.':
        'The teams can see the event and get the same recipients. Change their rights later under Share event.',
    'Eventet skapades men kunde inte delas. Dela det från eventet.':
        'The event was created but could not be shared. Share it from the event.',
    'Ledarnas verktyg samlade på ett ställe. Fler arbetsytor kommer.':
        "The leaders' tools in one place. More workspaces are coming.",
    'Spelarnas utveckling och mål': "Players' development and goals",
    'Planerade arbetsytor': 'Planned workspaces',
    'Planering': 'Planning',
    'Träningsplanering och övningsbank': 'Training planning and drill library',
    'Matchförberedelser, statistik och analys':
        'Match preparation, statistics and analysis',
    'Säsong, perioder och fokusområden': 'Season, periods and focus areas',
    'Min profil och statistik': 'My profile and statistics',
    'Dina uppgifter, din närvaro och dina kallelser i laget.':
        'Your details, attendance and callups in the team.',
    'Femte knappen i menyn': 'Fifth menu button',
    'Hem, Laget, Kalender och Inkorg är alltid med. Den femte följer din roll om du inte väljer själv.':
        'Home, Team, Calendar and Inbox are always there. The fifth follows your role unless you choose.',
    'Automatiskt (efter roll)': 'Automatic (by role)',
    'Hantera din kalenderkrock': 'Manage your calendar conflict',
    'Öppna aktivitet och svara': 'Open activity and respond',
    'Ändra tid': 'Change time',
    'Vilken aktivitet vill du flytta?':
        'Which activity would you like to move?',
    'Tiden är sparad. Kalenderkrocken kontrolleras igen.':
        'Time saved. Checking the calendar conflict again.',
    'Återaktivera i laget': 'Reactivate in team',
    'Event': 'Event',
    'Spelarövergång': 'Player transfer',
    'Klubbärende': 'Club matter',
    'Övrigt ärende': 'Other matter',
    'Arkiverade': 'Archived',
    'Flytta till lag': 'Move to team',
    'Åtgärder': 'Actions',
    'Flytta till ett annat lag': 'Move to another team',
    'Medlemsuppgifter': 'Member details',
    'Medlemsdetaljen är inte tillgänglig': 'Member details are unavailable',
    'Spelaren är arkiverad.': 'The player is archived.',
    'Vald dag': 'Selected day',
    'Hela månaden': 'Entire month',
    'Inga event denna månad': 'No events this month',
    'Kommande event': 'Upcoming events',
    'Inga kommande event': 'No upcoming events',
    'Byt kalendervy': 'Change calendar view',
    'Välj datum': 'Select date',
    'Välj startdatum för agendan': 'Select agenda start date',
    'Träningstema': 'Training theme',
    'Träningsplan': 'Training plan',
    'Motståndare *': 'Opponent *',
    'Hemmaplan eller bortaplan': 'Home or away',
    'Hemma': 'Home',
    'Borta': 'Away',
    'Matchanteckningar': 'Match notes',
    'Syfte': 'Purpose',
    'Mötesagenda': 'Meeting agenda',
    'Typ av event': 'Event type',
    'Samling före start (minuter)': 'Meet before start (minutes)',
    'Serien börjar': 'Series starts',
    'Serien slutar': 'Series ends',
    'Hitta extern kontakt': 'Find external contact',
    'Ledare i andra klubbar': 'Leaders in other clubs',
    'Klubb, lag eller ledare': 'Club, team or leader',
    'Lämna tomt för att visa alla tillåtna kontakter.':
        'Leave blank to show all permitted contacts.',
    'Verifierade ledarkontakter': 'Verified leader contacts',
    'Anledning till kontakt': 'Reason for contact',
    'Ytterligare information (valfritt)': 'Additional information (optional)',
    'Beskriv kort vad du vill kontakta ledaren om.':
        'Briefly explain why you want to contact the leader.',
    'Verifierad ledare': 'Verified leader',
    'Ange en rubrik.': 'Enter a subject.',
    'Välj minst en mottagare.': 'Select at least one recipient.',
    'Flera lag': 'Multiple teams',
    'Övriga konversationer': 'Other conversations',
    'Byte av ordinarie lag': 'Change of regular team',
    'Åldersanpassning': 'Age-group adjustment',
    'Omorganisation inom klubben': 'Club reorganization',
    'Flytt beslutad av lagansvarig': 'Move decided by team manager',
    'Ingen spelare kunde flyttas. Ladda om och kontrollera datum och lag.':
        'No player could be moved. Reload and check the date and teams.',
    'Ansök': 'Apply',
    'Ansök som': 'Apply as',
    'Ange ett klubbnamn med 2–120 tecken.':
        'Enter a club name containing 2–120 characters.',
    'Ange ett lagnamn med 1–120 tecken.':
        'Enter a team name containing 1–120 characters.',
    'Ansökan kunde inte skickas.': 'The application could not be sent.',
    'Ansökan kunde inte återkallas.': 'The application could not be withdrawn.',
    'Du har redan en väntande ansökan för den rollen. Vänta på svar eller dra tillbaka ansökan.':
        'You already have a pending application for that role. Wait for a response or withdraw the application.',
    'Ansökningarna kunde inte hämtas.': 'The applications could not be loaded.',
    'Ansökningarna kunde inte hämtas': 'The applications could not be loaded',
    'Avslå': 'Reject',
    'Avslå medlemsansökan?': 'Reject membership application?',
    'Beslutet kunde inte sparas. Ladda om och försök igen.':
        'The decision could not be saved. Reload and try again.',
    'Godkänn medlemsansökan?': 'Approve membership application?',
    'Godkänn som': 'Approve as',
    'Ansökt som: {role}': 'Applied as: {role}',
    'Hitta klubb eller lag': 'Find a club or team',
    'Sök, ansök eller hantera väntande ansökningar.':
        'Search, apply, or manage pending applications.',
    'Hämtar medlemsansökningar': 'Loading membership applications',
    'Inga väntande medlemsansökningar': 'No pending membership applications',
    'Inofficiell klubb': 'Unofficial club',
    'Klubbverifiering': 'Club verification',
    'Se officiell status eller skicka underlag till TeamZone.':
        'View official status or submit evidence to TeamZone.',
    'Laddar klubbstatus': 'Loading club status',
    'Klubbstatus kunde inte laddas': 'Club status could not be loaded',
    'Försök igen om en stund.': 'Please try again shortly.',
    'Klubben är granskad och godkänd av TeamZone.':
        'The club has been reviewed and approved by TeamZone.',
    'Granskning pågår': 'Review in progress',
    'Gör klubben officiell': 'Make the club official',
    'Ansök hos TeamZone om att verifiera klubben.':
        'Apply to TeamZone to verify the club.',
    'TeamZone har tagit emot klubbens underlag.':
        'TeamZone has received the club evidence.',
    'Verifiering avslagen': 'Verification rejected',
    'Klubben är fortsatt inofficiell.': 'The club remains unofficial.',
    'Officiell status återkallad': 'Official status revoked',
    'Kontakta TeamZone om klubben ska granskas igen.':
        'Contact TeamZone if the club should be reviewed again.',
    'Klubben är ännu inte verifierad av TeamZone.':
        'The club has not yet been verified by TeamZone.',
    'Beskriv kopplingen till klubben med 20–1000 tecken.':
        'Describe your connection to the club using 20–1000 characters.',
    'Underlaget kunde inte skickas. Försök igen.':
        'The evidence could not be submitted. Please try again.',
    'Underlag för granskning': 'Evidence for review',
    'Beskriv din roll och hur TeamZone kan verifiera kopplingen till klubben.':
        'Describe your role and how TeamZone can verify your connection to the club.',
    'Skicka för granskning': 'Submit for review',
    'Namnet är skyddat eller används redan. Välj ett tydligt alternativt namn eller kontakta TeamZone för granskning.':
        'The name is protected or already in use. Choose a clearly different name or contact TeamZone for review.',
    'Kontakta TeamZone': 'Contact TeamZone',
    'Ärendet skickas till TeamZones supportadministratörer.':
        'The case is sent to TeamZone support administrators.',
    'Meddelande': 'Message',
    'Nytt anslag': 'New announcement',
    'Anslag': 'Announcement',
    'Behöver din uppmärksamhet': 'Needs your attention',
    'Viktigt anslag': 'Important announcement',
    'Information': 'Information',
    'Arkiverade anslag': 'Archived announcements',
    'Anslaget är avslutat och kan inte få fler meddelanden.':
        'The announcement is complete and cannot receive more messages.',
    'Skriv ett meddelande.': 'Write a message.',
    'Välj minst en målgrupp.': 'Select at least one audience.',
    'Målgrupp': 'Audience',
    'Omfattning': 'Scope',
    'Laget': 'The team',
    'Hela klubben': 'Entire club',
    'Anslaget skickas till laget.':
        'The announcement will be sent to the team.',
    'Det finns inga aktiva mottagare i den valda målgruppen.':
        'There are no active recipients in the selected audience.',
    'Du saknar behörighet att skicka anslaget i vald omfattning.':
        'You do not have permission to send the announcement to the selected scope.',
    'Kontrollera rubrik, meddelande och målgrupp och försök igen.':
        'Check the subject, message and audience and try again.',
    'Anslaget kunde inte skickas. Serverkod: {code}':
        'The announcement could not be sent. Server code: {code}',
    'Anslaget kunde inte skickas. Kontrollera anslutningen och försök igen.':
        'The announcement could not be sent. Check the connection and try again.',
    'Skicka': 'Send',
    'Ange ett meddelande med 20–1000 tecken.':
        'Enter a message containing 20–1000 characters.',
    'Skicka ärende': 'Submit case',
    'Ärendet kunde inte skickas. Försök igen.':
        'The case could not be submitted. Please try again.',
    'Ärendet är skickat. TeamZone granskar uppgifterna och återkommer i appen.':
        'The case has been submitted. TeamZone will review the details and respond in the app.',
    'Supportärenden': 'Support cases',
    'Mina supportärenden': 'My support cases',
    '{count} supportärenden': '{count} support cases',
    '{count} nya supportsvar': '{count} new support replies',
    'Supportkö': 'Support queue',
    'Ljust eller mörkt': 'Light or dark',
    'System': 'System',
    'Ljust': 'Light',
    'Mörkt': 'Dark',
    '{count} nya meddelanden från användare': '{count} new messages from users',
    'Verifieringar, skyddade namn och kontoärenden':
        'Verifications, protected names and account cases',
    'Nyheter': 'News',
    'Skriv och publicera nyheter på klubbens publika sida.':
        'Write and publish news on the club’s public site.',
    'Klubbens och lagens publika sidor och vad som visas.':
        'The club and team public pages and what they show.',
    'Du har inga supportärenden.': 'You have no support cases.',
    'Svara eller be om uppgifter': 'Reply or request details',
    'Visa meddelanden': 'View messages',
    'Sökandens ursprungliga meddelande': "Requester's original message",
    'Ditt ursprungliga meddelande': 'Your original message',
    'Skriv ett svar': 'Write a reply',
    'Meddelandet kunde inte skickas. Försök igen.':
        'The message could not be sent. Please try again.',
    'En bilaga får vara högst 10 MB.': 'An attachment may be at most 10 MB.',
    'Bilagan kunde inte laddas upp. Försök igen.':
        'The attachment could not be uploaded. Please try again.',
    'Ärendet är avslutat och kan inte få fler meddelanden.':
        'The case is closed and cannot receive more messages.',
    'Kontoradering · hög risk': 'Account erasure · high risk',
    'Skyddat klubbnamn': 'Protected club name',
    'Påbörja granskning': 'Start review',
    'Lös ärende': 'Resolve case',
    'Avslå ärende': 'Reject case',
    'Beslutsanteckning': 'Decision note',
    'Ange minst 5 tecken.': 'Enter at least 5 characters.',
    'Spara beslut': 'Save decision',
    'Ärendet kunde inte uppdateras. Läs om kön och försök igen.':
        'The case could not be updated. Reload the queue and try again.',
    'Supportkön är inte tillgänglig': 'The support queue is unavailable',
    'Du saknar supportbehörighet eller så kunde kön inte laddas.':
        'You do not have support access or the queue could not be loaded.',
    'Inga supportärenden i vald status.':
        'There are no support cases with the selected status.',
    'Kontot är raderat': 'The account has been deleted',
    'Du har loggats ut. Kontot och dina uppgifter är borttagna. Du kan skapa ett nytt konto om du vill börja om.':
        'You have been signed out. The account and your details are removed. You can create a new account if you want to start again.',
    'Inga klubbverifieringar i vald status.':
        'There are no club verifications with the selected status.',
    'Klubbnamnet kan inte användas. Kontrollera namnet och försök igen.':
        'The club name cannot be used. Check the name and try again.',
    'Villkor kunde inte kontrolleras': 'Terms could not be checked',
    'Ingen klubb- eller lagdata visas förrän kontrollen lyckas.':
        'No club or team data is shown until the check succeeds.',
    'Dokumentet kunde inte öppnas. Försök igen.':
        'The document could not be opened. Please try again.',
    'Godkännandet kunde inte sparas. Läs in den aktuella versionen och försök igen.':
        'The acceptance could not be saved. Load the current version and try again.',
    'Villkor och integritet': 'Terms and privacy',
    'Användarvillkor': 'Terms of service',
    'Integritetspolicy': 'Privacy policy',
    'Filtrera händelser': 'Filter events',
    'Alla händelser': 'All events',
    'Kommande händelser': 'Upcoming events',
    'Tidigare händelser': 'Previous events',
    'Resultat': 'Result',
    'Läs och godkänn för att fortsätta': 'Read and accept to continue',
    'Obligatoriska dokument är separerade från frivillig marknadsföring.':
        'Mandatory documents are separate from optional marketing.',
    'Jag godkänner användarvillkoren': 'I accept the terms of service',
    'Jag har läst integritetspolicyn': 'I have read the privacy policy',
    'Version {version}': 'Version {version}',
    'Öppna användarvillkor': 'Open terms of service',
    'Öppna integritetspolicy': 'Open privacy policy',
    'Jag vill få marknadsföring från TeamZone':
        'I want to receive marketing from TeamZone',
    'Frivilligt och kan återkallas när som helst.':
        'Optional and can be withdrawn at any time.',
    'Sparar…': 'Saving…',
    'Godkänn och fortsätt': 'Accept and continue',
    'Integritetsinställningar': 'Privacy settings',
    'Färgtema': 'Color theme',
    'Färgen är själva temat — resten av utseendet är samma '
            'oavsett vilken du väljer.':
        "The color is the theme — everything else looks the same no "
        'matter which you pick.',
    'Grön': 'Green',
    'Blå': 'Blue',
    'Röd': 'Red',
    'Orange': 'Orange',
    'Genvägar': 'Shortcuts',
    'Gör nu': 'Do now',
    'Gå till': 'Go to',
    'Fler genvägar': 'More shortcuts',
    'Ny träning': 'New training',
    'Ny match': 'New match',
    'Nytt informationsmeddelande': 'New announcement',
    'Planera aktivitet': 'Plan an activity',
    'Hantera laget': 'Manage the team',
    'Öppna inkorgen': 'Open the inbox',
    'Skapa nytt event': 'Create a new event',
    'Bjud in spelare': 'Invite a player',
    'Skicka meddelande': 'Send a message',
    'Inställningen kunde inte sparas. Försök igen.':
        'The setting could not be saved. Please try again.',
    'Inställningen kunde inte laddas': 'The setting could not be loaded',
    'Marknadsföring från TeamZone': 'Marketing from TeamZone',
    'Frivilligt. Avstängt påverkar inte appens funktioner.':
        'Optional. Turning it off does not affect app functionality.',
    'Lagets innehåll': 'Team content',
    'Översikt': 'Overview',
    'Kalender': 'Calendar',
    'Ingen lagbild': 'No team image',
    'Redigera lagprofil': 'Edit team profile',
    'Lagtyp': 'Team type',
    'Kort lagpresentation': 'Short team presentation',
    'Lagbild': 'Team image',
    'Välj lagbild': 'Choose team image',
    'Byt lagbild': 'Change team image',
    'Ta bort lagbild': 'Remove team image',
    'JPG, PNG eller WebP. Max 5 MB. Originalet lagras privat.':
        'JPG, PNG or WebP. Max 5 MB. The original is stored privately.',
    'Bilden måste vara högst 5 MB.': 'The image must be no larger than 5 MB.',
    'Lagbildens HTTPS-adress': 'Team image HTTPS address',
    'Säker bilduppladdning läggs till separat.':
        'Secure image upload will be added separately.',
    'Ange en giltig HTTPS-adress.': 'Enter a valid HTTPS address.',
    'Lagprofilen kunde inte laddas.': 'The team profile could not be loaded.',
    'Lagprofilen kunde inte sparas.': 'The team profile could not be saved.',
    'Lagets grundinformation och rollanpassade genvägar byggs vidare i TEAM-02.':
        'Team information and role-adapted shortcuts continue in TEAM-02.',
    'Laddar lagets kalender': 'Loading team calendar',
    'Lagets kalender kunde inte laddas':
        'The team calendar could not be loaded',
    'Alla': 'All',
    'Kanske': 'Maybe',
    'Kan inte': 'Cannot attend',
    'Kommer': 'Attending',
    'Obesvarad': 'Awaiting response',
    'Din kallelse': 'Your callup',
    'Svara': 'Respond',
    'Fortsätt': 'Continue',
    'Olästa meddelanden': 'Unread messages',
    'Öppna inkorgen för att läsa': 'Open the inbox to read',
    'Bekräfta': 'Confirm',
    'Läs alla': 'Read all',
    'Dölj konversation': 'Hide conversation',
    'Lämna konversation': 'Leave conversation',
    'Stäng för nya meddelanden': 'Close for new messages',
    'Historiken bevaras men ingen kan skicka nya meddelanden.':
        'History is preserved but no one can send new messages.',
    'Fler alternativ': 'More options',
    'Dölj för mig': 'Hide for me',
    'Dela med andra lag': 'Share with other teams',
    'Ägande lag': 'Owning team',
    'Ledargruppens möte': 'Leader group meeting',
    'Delat med detta lag': 'Shared with this team',
    'Ägande lag – eventet administreras härifrån':
        'Owning team – the event is managed from here',
    'Lag som eventet kan delas med': 'Teams this event can be shared with',
    'Du kan dela eventet med flera lag samtidigt.':
        'You can share the event with several teams at the same time.',
    'Delat event': 'Shared event',
    'Dela med laget': 'Share with this team',
    'Standard: Kan se': 'Default: Can view',
    'Rättighet': 'Permission',
    'Ta bort event': 'Delete event',
    'Arkivera event': 'Archive event',
    'Urval': 'Selection',
    'Deltagaruppgifter är inte tillgängliga':
        'Participant information is unavailable',
    'Förbered deltagare och kallelser': 'Prepare participants and call-ups',
    'Uppdatera eventinformation': 'Update event information',
    'Uppföljning': 'Follow-up',
    'Registrera och granska närvaro': 'Record and review attendance',
    'Följ upp matchen': 'Review the match',
    'Delningsinställningarna kunde inte laddas.':
        'Sharing settings could not be loaded.',
    'Dela event': 'Share event',
    'Det finns inga andra aktiva lag i klubben.':
        'There are no other active teams in the club.',
    'Ingen delning': 'No sharing',
    'Kan se': 'Can view',
    'Kan hantera deltagare': 'Can manage participants',
    'Kan samredigera eventet': 'Can co-edit the event',
    'Mottagare (ger endast synlighet)': 'Recipient (visibility only)',
    'Delningen har sparats.': 'Sharing has been saved.',
    'Ta bort eventet?': 'Delete the event?',
    'Eventet tas bort helt. Det går bara när inga kallelser har skickats. Åtgärden går inte att ångra.':
        'The event is deleted completely. This is only possible while no callups have been sent. It cannot be undone.',
    'Ta bort': 'Delete',
    'Eventet har tagits bort.': 'The event has been deleted.',
    'Eventet kan inte tas bort. Det kan ha ändrats eller fått kallelser.':
        'The event cannot be deleted. It may have changed or received callups.',
    'Arkivera': 'Archive',
    'Eventet har arkiverats.': 'The event has been archived.',
    'Eventet kunde inte arkiveras.': 'The event could not be archived.',
    'Behöriga deltagare kunde inte laddas.':
        'Eligible participants could not be loaded.',
    'Manuell': 'Manual',
    'Generator': 'Generator',
    'Spara draft': 'Save draft',
    'Nyhetsredaktion': 'Newsroom',
    'Redaktionen är inte tillgänglig': 'The newsroom is unavailable',
    'Ditt aktuella klubbmandat saknar publiceringsbehörighet.':
        'Your current club mandate does not include publishing access.',
    'Uppdatera': 'Refresh',
    'Ny artikel': 'New article',
    'Förhandsgranska utkast': 'Preview draft',
    'Föreslås från rubriken. Du kan ändra adressen.':
        'Suggested from the headline. You can change the address.',
    'Föreslå adress från rubriken': 'Suggest address from headline',
    'Endast förhandsgranskning i appen. Inget har sparats eller publicerats.':
        'Preview in the app only. Nothing has been saved or published.',
    'Rubrik saknas': 'Headline missing',
    'Artikeltext saknas': 'Article text missing',
    'Valda publiceringskanaler': 'Selected publishing channels',
    'Ingen kanal vald': 'No channel selected',
    'Saknas': 'Missing',
    'Utkastet kunde inte sparas. Försök igen eller kontakta support.':
        'The draft could not be saved. Try again or contact support.',
    'Klubbsidan är inte publicerad. Aktivera klubbens publika sida innan du publicerar nyheter.':
        'The club page is not published. Activate the public club page before publishing news.',
    'Publiceringen kunde inte genomföras. Ladda om och försök igen.':
        'Publishing could not be completed. Reload and try again.',
    'Spara ändringarna i utkastet innan du publicerar.':
        'Save your draft changes before publishing.',
    'Publicera nyheten?': 'Publish this article?',
    'Använd 2–100 tecken: små bokstäver, siffror och bindestreck.':
        'Use 2–100 characters: lowercase letters, numbers and hyphens.',
    'Redigera artikel': 'Edit article',
    'Laddar artiklar': 'Loading articles',
    'Artiklarna kunde inte laddas': 'Articles could not be loaded',
    'Inga artiklar ännu': 'No articles yet',
    'Skapa ett utkast och välj sedan när det ska publiceras.':
        'Create a draft and then choose when to publish it.',
    'Klubbkanal': 'Club channel',
    'Endast lagkanaler': 'Team channels only',
    'Artikelåtgärder': 'Article actions',
    'Schemalägg': 'Schedule',
    'Publicera nu': 'Publish now',
    'Avpublicera': 'Unpublish',
    'Adressnamn': 'URL slug',
    'Ingress': 'Summary',
    'Artikeltext': 'Article text',
    'Avsändare': 'Byline',
    'Visa i klubbkanalen': 'Show in the club channel',
    'Visa i lagkanalen': 'Show in the team channel',
    'Välj minst en klubb- eller lagkanal.':
        'Select at least one club or team channel.',
    'Spara utkast': 'Save draft',
    'Bilden bearbetas': 'Image is being processed',
    'Bild': 'Image',
    'Bilden kunde inte bearbetas': 'The image could not be processed',
    'Bilden godkändes inte': 'The image was not accepted',
    'Ingen bild vald': 'No image selected',
    'Bildbeskrivning': 'Image description',
    'Läses upp för den som inte kan se bilden.':
        'Read aloud to people who cannot see the image.',
    'Ta bort bilden': 'Remove image',
    'Bilden kunde inte öppnas.': 'The image could not be opened.',
    'Bilden stöds inte. Välj en JPEG-, PNG- eller WebP-bild under 10 MB.':
        'The image is not supported. Choose a JPEG, PNG or WebP image under 10 MB.',
    'Bilden skalas ner och platsuppgifter och annan metadata tas bort innan den publiceras.':
        'The image is scaled down and location data and other metadata are removed before it is published.',
    'Event och partners': 'Events and partners',
    'Förhandsgranska händelse': 'Preview event',
    'Publik titel': 'Public title',
    'Visa plats publikt': 'Show location publicly',
    'Gör privat': 'Make private',
    'Publicera': 'Publish',
    'Ny partner': 'New partner',
    'Redigera partner': 'Edit partner',
    'Namn': 'Name',
    'HTTPS-adress': 'HTTPS address',
    'Sortering': 'Sort order',
    'Partnerlogotyp kommer senare': 'Partner logo is coming later',
    'Säker mediaworker är ännu inte konfigurerad.':
        'The secure media worker is not configured yet.',
    'Publiceringsdata kunde inte laddas':
        'Publication data could not be loaded',
    'Publika händelser': 'Public events',
    'Endast titel, tid, typ och uttryckligt vald plats publiceras.':
        'Only title, time, type and an explicitly selected location are published.',
    'Inga publicerbara händelser': 'No publishable events',
    'Hantera publicering': 'Manage publication',
    'Partners': 'Partners',
    'Partnerhantering kräver klubbmandat.':
        'Partner management requires a club mandate.',
    'Domäner': 'Domains',
    'Anslut egen domän': 'Connect a custom domain',
    'Domännamn': 'Domain name',
    'Domänen aktiveras först efter betalningsgodkännande, DNS-verifiering och färdigt TLS-certifikat.':
        'The domain is activated only after payment approval, DNS verification and a ready TLS certificate.',
    'Skapa DNS-instruktion': 'Create DNS instructions',
    'DNS-instruktion': 'DNS instructions',
    'Token visas bara vid första begäran':
        'The token is only shown with the first request',
    'Klar': 'Done',
    'Egen domän': 'Custom domain',
    'Domänstatus kunde inte laddas': 'Domain status could not be loaded',
    'Kostnadsfri standardadress': 'Free standard address',
    'Publicera klubbsidan först': 'Publish the club page first',
    'Premiumsubdomän kommer senare': 'Premium subdomain is coming later',
    'Wildcard DNS, TLS och automatisk routing är ännu inte aktiverade.':
        'Wildcard DNS, TLS and automatic routing are not enabled yet.',
    'Använd standardadressen som huvudadress':
        'Use the standard address as the primary address',
    'Använd som huvudadress': 'Use as primary address',
    'Fältet krävs': 'This field is required',
    'Använd små bokstäver, siffror och bindestreck.':
        'Use lowercase letters, numbers and hyphens.',
    'Varför kan du inte delta?': 'Why can you not participate?',
    'Sjukdom': 'Illness',
    'Inte tillgänglig': 'Unavailable',
    'Transport': 'Transport',
    'Annat': 'Other',
    'Beskriv anledning': 'Describe the reason',
    'Skicka svar': 'Send response',
    'Registrera närvaro': 'Record attendance',
    'Närvarobehörigheten kunde inte kontrolleras.':
        'Attendance permission could not be checked.',
    'Sen närvarokorrigering kräver särskild behörighet.':
        'Late attendance correction requires additional permission.',
    'Du saknar behörighet att registrera närvaro.':
        'You do not have permission to record attendance.',
    'Okänd är neutralt och räknas aldrig som närvarande eller frånvarande.':
        'Unknown is neutral and is never counted as present or absent.',
    'Orsak till sen korrigering': 'Reason for late correction',
    'Minuter sen': 'Minutes late',
    'Deltagna minuter': 'Minutes participated',
    'Spara ändringar': 'Save changes',
    'Närvaron har sparats.': 'Attendance has been saved.',
    'Närvaron kunde inte sparas. Ladda om och försök igen.':
        'Attendance could not be saved. Reload and try again.',
    'Aktiva': 'Active',
    'Övriga': 'Other',
    'Truppen är inte tillgänglig': 'The roster is not available',
    'Du är inte kopplad till något lag': 'You are not connected to a team',
    'När du blir tillagd i ett lag visas lagets översikt, trupp och kalender här.':
        'When you are added to a team, its overview, roster and calendar will appear here.',
    'Din roll saknar behörighet att visa den här truppen.':
        'Your role does not have permission to view this roster.',
    'Välj en person': 'Select a person',
    'Medlemsdetaljer visas här utan att lämna truppen.':
        'Member details are shown here without leaving the roster.',
    'Laddar medlemsdetaljer': 'Loading member details',
    'Medlemsdetaljen kunde inte laddas':
        'The member details could not be loaded',
    'Kontrollera din behörighet och försök igen.':
        'Check your permission and try again.',
    'Lag': 'Team',
    'Åldersklass': 'Age group',
    'Födelseår': 'Birth year',
    'Födelsedatum': 'Date of birth',
    'Välj födelsedatum': 'Select date of birth',
    'Välj år, månad och dag': 'Select year, month and day',
    'Välj ett födelsedatum.': 'Select a date of birth.',
    'Välj ett födelseår.': 'Select a birth year.',
    'Lägg till fullständigt datum': 'Add full date of birth',
    'Ta bort exakt datum': 'Remove exact date',
    'Tillbaka till truppen': 'Back to roster',
    'Spelare från andra lag kunde inte laddas. Försök igen.':
        'Players from other teams could not be loaded. Try again.',
    'Det finns inga aktiva spelare i klubbens andra lag.':
        'There are no active players in the club’s other teams.',
    'Status': 'Status',
    'Administrativa uppgifter': 'Administrative details',
    'Ursprung': 'Source',
    'Startdatum': 'Start date',
    'Slutdatum': 'End date',
    'Lägg till person': 'Add person',
    'Skapa en klubbägd rosterprofil i det här laget.':
        'Create a club-owned roster profile in this team.',
    'Redigera person': 'Edit person',
    'Personen kunde inte redigeras': 'The person could not be edited',
    'Ladda om truppen och kontrollera din behörighet.':
        'Reload the roster and check your permission.',
    'Personen kunde inte sparas. Kontrollera dubbletter och ladda om innan du försöker igen.':
        'The person could not be saved. Check for duplicates and reload before trying again.',
    'Dina ändringar har inte sparats.': 'Your changes have not been saved.',
    'Uppgifterna tillhör klubben och ändrar inte användarens globala identitet.':
        "These details belong to the club and do not change the user's global identity.",
    'Visningsnamn': 'Display name',
    'Ange ett namn med 1–120 tecken.':
        'Enter a name containing 1–120 characters.',
    'Åldersklass (valfri)': 'Age group (optional)',
    'Ange högst 40 tecken.': 'Enter no more than 40 characters.',
    'Spara person': 'Save person',
    'Använd inbjudan eller lagkod': 'Use invitation or team code',
    'Lagkod': 'Team code',
    'Använd kod': 'Use code',
    'Mina lagkopplingar': 'My team connections',
    'Här ser du vilka lag och roller du är kopplad till, och kan lägga till en ny koppling med en inbjudan eller lagkod.':
        'Here you can see which teams and roles you are connected to, and add a new connection with an invitation or team code.',
    'Du har inga lagkopplingar ännu.': 'You have no team connections yet.',
    'Dina kopplingar': 'Your connections',
    'Medlemsansökan har skapats.':
        'The membership application has been created.',
    'Inbjudan eller lagkoden är ogiltig eller har gått ut.':
        'The invitation or team code is invalid or has expired.',
    'Inbjudningar och lagkoder': 'Invitations and team codes',
    'Skapa lagkod': 'Create team code',
    'Ansökningsroll': 'Application role',
    'Riktad inbjudan': 'Targeted invitation',
    'Mottagarens e-post': "Recipient's email",
    'Ange en giltig e-postadress.': 'Enter a valid email address.',
    'Guardian': 'Guardian',
    'Barn': 'Child',
    'Behöver vårdnadshavarkoppling': 'Needs a guardian connection',
    'Gör personen valbar som barn i en guardianinbjudan.':
        'Makes the person selectable as the child in a guardian invitation.',
    'Markera först ett barn som behöver vårdnadshavarkoppling.':
        'First mark a child as needing a guardian connection.',
    'Koden är skapad': 'The code has been created',
    'Visa kod': 'Show code',
    'Kopiera': 'Copy',
    'Lagkoden har kopierats.': 'The team code has been copied.',
    'Inbjudningskoden har kopierats.': 'The invitation code has been copied.',
    'Lagkoden kan inte visas. Återkalla den och skapa en ny kod.':
        'The team code cannot be shown. Revoke it and create a new code.',
    'Inbjudan kunde inte skapas.': 'The invitation could not be created.',
    'Inbjudan kunde inte återkallas.': 'The invitation could not be revoked.',
    'Koder visas bara en gång. Status och återkallelse finns kvar här.':
        'Codes are shown once. Status and revocation remain available here.',
    'Lagkoder kan visas och kopieras igen. Personliga koder visas bara en gång.':
        'Team codes can be shown and copied again. Personal codes are shown only once.',
    'Riktad': 'Targeted',
    'Laddar inbjudningar': 'Loading invitations',
    'Inbjudningarna kunde inte laddas': 'The invitations could not be loaded',
    'Inga inbjudningar': 'No invitations',
    'Skapa en riktad inbjudan, guardianinbjudan eller lagkod.':
        'Create a targeted invitation, guardian invitation or team code.',
    'Guardianrelationen kunde inte avslutas.':
        'The guardian relationship could not be ended.',
    'Avsluta': 'End',
    'Representation i andra lag': 'Representation in other teams',
    'Ny representation': 'New representation',
    'Person': 'Person',
    'Giltighet': 'Validity',
    'Granskas senast': 'Review by',
    'Gäller till': 'Valid until',
    'Beslutsunderlag': 'Decision basis',
    'Representationen kunde inte sparas. Kontrollera lag, period och överlapp.':
        'The representation could not be saved. Check the team, period and overlap.',
    'Ordinarie lag och historik ändras inte.':
        'The home team and history are not changed.',
    'Ny': 'New',
    'Laddar representationer': 'Loading representations',
    'Representationerna kunde inte laddas':
        'The representations could not be loaded',
    'Inga representationer': 'No representations',
    'Spelare kan få tidsbegränsad rätt att representera ett annat lag.':
        'Players can receive time-limited permission to represent another team.',
    'Matcher': 'Matches',
    'Träningar': 'Training sessions',
    'Möten': 'Meetings',
    'Kommande': 'Upcoming',
    'Tidigare': 'Previous',
    'Inga händelser': 'No events',
    'Laddar lagöversikt': 'Loading team overview',
    'Lagöversikten kunde inte laddas': 'The team overview could not be loaded',
    'Försök igen. Ingen administrativ information visas.':
        'Please try again. No administrative information is shown.',
    'Ingen laginformation har publicerats ännu.':
        'No team information has been published yet.',
    'Inga ledare visas ännu.': 'No coaches are shown yet.',
    'Öppna trupp': 'Open roster',
    'Öppna lagkalender': 'Open team calendar',
    'Öppna Inbox': 'Open Inbox',
    'Kräver åtgärd': 'Requires action',
    'Aktiva inbjudningar': 'Active invitations',
    'Tidigare inbjudningar': 'Previous invitations',
    'Väntande ansökningar': 'Pending applications',
    'Totalt {count} ärenden kräver åtgärd.':
        'A total of {count} items require action.',
    '{count} ärenden totalt': '{count} items in total',
    'Lagbild för {team}': 'Team image for {team}',
    'Klubb eller lag': 'Club or team',
    'TeamZone är inte öppet för nya klubbar än. Du kan gå med i en klubb när du blir inbjuden.':
        'TeamZone is not open for new clubs yet. You can join a club once you are invited.',
    'Klubben kunde inte skapas. Kontrollera namnen och försök igen.':
        'The club could not be created. Check the names and try again.',
    'Klubben skapas som inofficiell. Du blir klubbadministratör och väljer din roll i laget.':
        'The club is created as unofficial. You become club administrator and choose your role in the team.',
    'Vilken roll har du i laget?': 'What is your role in the team?',
    'Du blir klubbadministratör oavsett.':
        'You become club administrator either way.',
    'Ingen roll i laget': 'No role in the team',
    'Klubbnamn': 'Club name',
    'Lagnamn': 'Team name',
    'Laget har skapats.': 'The team has been created.',
    'Laget kunde inte skapas. Försök igen.':
        'The team could not be created. Please try again.',
    'Klubbfunktionär': 'Club official',
    'Ledare': 'Coach',
    'Mina ansökningar': 'My applications',
    'Medlemsansökningar': 'Membership applications',
    'Officiell klubb': 'Official club',
    'Skicka ansökan': 'Send application',
    'Skapa klubb och första lag': 'Create club and first team',
    'Skapa klubb och lag': 'Create club and team',
    'Skapa lag': 'Create team',
    'Skapa ytterligare lag': 'Create another team',
    'Aktivt lag': 'Active team',
    'Byt till': 'Switch to',
    'Lägg till ett nytt lag i klubben.': 'Add a new team to the club.',
    'Skicka en förfrågan till klubbens administratör.':
        'Send a request to the club administrator.',
    'Förfrågningar om nya lag': 'New team requests',
    'Förfrågan är skickad till klubbens administratör.':
        'The request was sent to the club administrator.',
    'Förfrågningarna kunde inte laddas.': 'The requests could not be loaded.',
    'Inga förfrågningar.': 'No requests.',
    'Första lagets namn': 'First team name',
    'Personen får den valda rollen i laget.':
        'The person receives the selected role in the team.',
    'Sökanden ser endast att ansökan har avslagits.':
        'The applicant only sees that the application was rejected.',
    'Sök med minst tre tecken. Endast grundläggande, offentlig organisationsinformation visas.':
        'Search using at least three characters. Only basic public organization information is shown.',
    'Sökningen kunde inte genomföras. Försök igen.':
        'The search could not be completed. Please try again.',
    'Vårdnadshavare': 'Guardian',
    'Styrelse och funktionärer': 'Board and officials',
    'Medlemmar i klubben': 'Members of the club',
    'Du är klubbens sista klubbadmin. Ge någon annan Klubbadmin under Klubbens roller innan du ber om att få kontot raderat.':
        'You are the club\'s last club admin. Give someone else Club admin under Club roles before asking to have your account erased.',
    'Klubben måste ha minst en klubbadmin. Ge först någon annan Klubbadmin under Klubbens roller.':
        'The club must keep at least one club admin. First give someone else Club admin under Club roles.',
    'Radera kontot för gott?': 'Erase the account for good?',
    'Det här går inte att ångra. {name} kan inte logga in igen, och kontot kan inte återställas.':
        'This cannot be undone. {name} can no longer sign in, and the account cannot be restored.',
    'Skriv {name} för att radera.': 'Type {name} to erase.',
    'Ja, radera kontot': 'Yes, erase the account',
    'Dra tillbaka ansökan': 'Withdraw application',
    'Acceptera som guardian': 'Accept as guardian',
    'Acceptera': 'Accept',
    'Avbryt': 'Cancel',
    'Stäng TeamZone?': 'Close TeamZone?',
    'Avvisa': 'Reject',
    'Blockera': 'Block',
    'Frys accepterad matchtrupp': 'Freeze accepted match squad',
    'Minst en accepterad kallelse krävs innan matchtruppen kan frysas.':
        'At least one accepted call-up is required before the match squad can be frozen.',
    'Förfrågningar': 'Requests',
    'Fler inkorgsåtgärder': 'More inbox actions',
    'Slå på notiser': 'Turn on notifications',
    'Försök igen med samma kommando': 'Retry the same command',
    'Försök igen': 'Try again',
    'Eventet kunde inte skapas.': 'The event could not be created.',
    'Aktiviteten har redan ägt rum. Kallelser kan inte skickas.':
        'The activity has already taken place. Callups cannot be sent.',
    'Deltagarlistan har ändrats. Granska urvalet och skicka igen.':
        'The participant list has changed. Review the selection and send again.',
    'Guardianinbjudan': 'Guardian invitation',
    'Hantera': 'Manage',
    'Inga kallelser skickade.': 'No call-ups sent.',
    'Inga matchhändelser registrerade.': 'No match events recorded.',
    'Kontaktförfrågningar': 'Contact requests',
    'Ledarkontakt': 'Coach contact',
    'Andra klubbar': 'Other clubs',
    'Uppdrag': 'Roles',
    'Ledargrupper': 'Leader groups',
    'Dina möten': 'Your meetings',
    'är tillagd.': 'has been added.',
    'Kommer mejlet inte fram kan du skicka koden själv. När personen har skapat ett konto med samma e-postadress anger hen koden under Min zon → Använd kod. Koden gäller i 14 dagar.':
        'If the e-mail does not arrive, you can send the code yourself. Once the person has an account with the same e-mail address, they enter the code under My zone → Use code. The code is valid for 14 days.',
    'E-post (valfritt)': 'E-mail (optional)',
    'Med e-post mejlar TeamZone en inbjudan, så att personen kan koppla sitt konto.':
        'With an e-mail address TeamZone mails an invitation, so the person can connect their account.',
    'I klubben': 'In the club',
    'Styrelseposten registreras sedan under Uppdrag → Styrelse.':
        'The board office is then registered under Roles → Board.',
    'Ledare i lag': 'Leader in teams',
    'Titel i laget': 'Title in the team',
    'Sektioner och grupper med ledare från flera lag':
        'Sections and groups with leaders from several teams',
    'Utseende och status': 'Look and status',
    'Ordförande, kassör och övriga mandat':
        'Chair, treasurer and other mandates',
    'Öppna laget': 'Open the team',
    'klubbsidan': 'the club page',
    'en lagsida': 'a team page',
    'Visas inte på någon sida': 'Not shown on any page',
    'Visas på': 'Shown on',
    'Inget att hantera just nu': 'Nothing to handle right now',
    'Kommande i klubben': 'Coming up in the club',
    'Meddelanden från de publika sidorna': 'Messages from the public pages',
    'att hantera': 'to handle',
    'Visa kalendern': 'Show the calendar',
    'Lås trupp': 'Lock squad',
    'Lås upp match': 'Unlock match',
    'Lås upp med orsak': 'Unlock with reason',
    'Lås upp': 'Unlock',
    'Lägg till åtgärd': 'Add action',
    'Lägg till': 'Add',
    'Markera genomfört': 'Mark completed',
    'Match': 'Match',
    'Matchen är inte förberedd ännu.': 'The match is not prepared yet.',
    'Mål motståndare': 'Opponent goal',
    'Mål vi': 'Our goal',
    'Minimal rosterprofil': 'Minimal roster profile',
    'Notiser': 'Notifications',
    'Ny lagplan': 'New team plan',
    'Ny åtgärd': 'New action',
    'Nytt event': 'New event',
    'Rapportera och blockera': 'Report and block',
    'Redigera event': 'Edit event',
    'Redigera': 'Edit',
    'Skapa event': 'Create event',
    'Skapa konto': 'Create account',
    'E-postkod/länk': 'Email code/link',
    'E-postkod': 'Email code',
    'Bekräfta lösenord': 'Confirm password',
    'Glömt lösenord?': 'Forgot password?',
    'Skicka e-postkod/länk': 'Send email code/link',
    'Verifiera kod': 'Verify code',
    'Skicka ny kod': 'Send a new code',
    'Skicka ny kod om {seconds} s': 'Send a new code in {seconds} s',
    'Nytt lösenord': 'New password',
    'Spara lösenord': 'Save password',
    'Lösenordet måste innehålla minst 8 tecken.':
        'The password must contain at least 8 characters.',
    'Lösenordet måste innehålla liten och stor bokstav, siffra och specialtecken, till exempel ! ? # %.':
        'The password must contain lower and upper case letters, a digit and a symbol, for example ! ? # %.',
    'Lösenorden måste vara identiska.': 'The passwords must match.',
    'Kontrollera din e-post och verifiera adressen innan du loggar in.':
        'Check your email and verify the address before signing in.',
    'Vi har skickat en e-postkod eller säker inloggningslänk.':
        'We sent an email code or secure sign-in link.',
    'Koden gäller i 10 minuter. Du kan också använda länken i mejlet.':
        'The code is valid for 10 minutes. You can also use the link in the email.',
    'Koden har gått ut.': 'The code has expired.',
    'Koden har gått ut. Skicka en ny kod.':
        'The code has expired. Send a new code.',
    'Om adressen är registrerad skickas instruktioner för att återställa lösenordet.':
        'If the address is registered, password reset instructions will be sent.',
    'Det gick inte att slutföra åtgärden. Kontrollera uppgifterna och försök igen.':
        'The action could not be completed. Check the details and try again.',
    'Lösenordet uppfyller inte säkerhetskraven. Välj ett längre och mindre vanligt lösenord.':
        'The password does not meet the security requirements. Choose a longer and less common password.',
    'För många försök har gjorts. Vänta en stund innan du försöker igen.':
        'Too many attempts have been made. Wait a while before trying again.',
    'E-postadressen kan inte användas. Kontrollera adressen eller använd en annan.':
        'The email address cannot be used. Check the address or use another one.',
    'Det gick inte att skapa kontot. Prova att logga in eller återställa lösenordet.':
        'The account could not be created. Try signing in or resetting the password.',
    'Det går inte att skapa konto med e-post just nu.':
        'Accounts cannot be created with email right now.',
    'Lösenordet kunde inte uppdateras. Begär en ny återställningslänk.':
        'The password could not be updated. Request a new recovery link.',
    'Skapa': 'Create',
    'Ny konversation': 'New conversation',
    'Direkt': 'Direct',
    'Grupp': 'Group',
    'Gruppnamn': 'Group name',
    'Info': 'Info',
    'Deltagare': 'Participants',
    'Förberedelser': 'Preparation',
    'Kallelser och svar': 'Call-ups and responses',
    'Din roll kan sakna åtkomst eller informationen kunde inte laddas.':
        'Your role may lack access, or the information could not be loaded.',
    'Rubrik': 'Subject',
    'Markera klubbens trådar som lästa': "Mark the club's threads as read",
    'Visa äldre meddelanden': 'Show older messages',
    'Försök skicka igen': 'Try sending again',
    'Meddelandet skickades inte eftersom du inte längre har tillgång till konversationen. Kopiera texten innan du stänger.':
        'The message was not sent because you no longer have access to this conversation. Copy the text before closing.',
    'Skickar…': 'Sending…',
    'Fästa': 'Pinned',
    'Inställningar': 'Settings',
    'Öppna menyn': 'Open menu',
    'Byt lag eller roll': 'Switch team or role',
    'Meddelandeinställningar': 'Message settings',
    'Frivilliga pushnotiser': 'Optional push notifications',
    'Av som standard. Låsskärmen visar bara att ett nytt meddelande finns.':
        'Off by default. The lock screen only shows that a new message exists.',
    'Inställningen sparades': 'Setting saved',
    'Fäst tråd': 'Pin thread',
    'Lossa tråd': 'Unpin thread',
    'Varför rapporterar du?': 'Why are you reporting this?',
    'Rapporten blockerar också avsändaren.':
        'The report also blocks the sender.',
    'Trakasserier': 'Harassment',
    'Sexuellt innehåll': 'Sexual content',
    'Hot': 'Threat',
    'Spam': 'Spam',
    'Endast information': 'Announcement only',
    'Bara avsändaren kan skriva i den här konversationen.':
        'Only the sender can post in this conversation.',
    'Lägg till deltagare': 'Add participants',
    'Deltagare tillagda': 'Participants added',
    'Skicka kallelser': 'Send call-ups',
    'Skicka sena kallelser': 'Send late call-ups',
    'Spara': 'Save',
    'Spara närvaro': 'Save attendance',
    'Aldrig kallad': 'Never called up',
    'Eventdetaljer kunde inte laddas': 'Event details could not load',
    'Fler åtgärder': 'More actions',
    'Åtgärder för eventet': 'Event actions',
    'Gäst': 'Guest',
    'Gästspelare': 'Guest players',
    'Kallade': 'Called up',
    'Kallade ledare': 'Called-up coaches',
    'Kallade spelare': 'Called-up players',
    'Kunde inte uppdatera. Försök igen.': 'Could not update. Try again.',
    'Obesvarade': 'Unanswered',
    'Okallade ledare': 'Not called-up coaches',
    'Okallade spelare': 'Players not called up',
    'Registrera eller granska närvaro': 'Record or review attendance',
    'Utkast': 'Draft',
    'Deltog': 'Attended',
    'Sparat.': 'Saved.',
    'Starta match': 'Start match',
    'Ställ in': 'Cancel event',
    'Stäng': 'Close',
    'Sök': 'Search',
    'Tillåtna verifierade ledare': 'Allowed verified coaches',
    'Trupp, kallelser och närvaro': 'Squad, call-ups and attendance',
    'Trupp': 'Squad',
    'Veckovis, fyra tillfällen': 'Weekly, four occurrences',
    'Verifierad ledarkontakt': 'Verified coach contact',
    'Återkalla meddelande': 'Recall message',
    'Beskrivning': 'Description',
    'Fokus': 'Focus',
    'Ledarnamn': 'Coach name',
    'Plats': 'Location',
    'Säker inbjudningskod': 'Secure invitation code',
    'Titel': 'Title',
    'T.ex. Årsmöte': 'E.g. Annual meeting',
    'T.ex. Lagfest': 'E.g. Team party',
    'Tom titel visas som Möte.': 'An empty title shows as Meeting.',
    'Tom titel visas som Aktivitet.': 'An empty title shows as Activity.',
    'Typ': 'Type',
    'Åtgärd': 'Action',
    'Ändra': 'Change',
    'Abonnemang hanteras av klubbadministratören på webben.':
        'Subscriptions are managed by the club administrator on the web.',
    'Du saknar behörighet att hantera klubbens abonnemang.':
        'You do not have permission to manage the club subscription.',
    'Försök igen.': 'Please try again.',
    'Försök igen. Inga råa backendfel visas.':
        'Please try again. No raw backend errors are shown.',
    'Rosterposter visas här när de har skapats.':
        'Roster entries appear here after they are created.',
    'Aktivitet': 'Activity',
    'Avböj': 'Decline',
    'Bara detta': 'This occurrence only',
    'Betalningen avbröts': 'The payment was cancelled',
    'Betalningen kunde inte startas. Försök igen.':
        'The payment could not be started. Please try again.',
    'Betalningen är mottagen': 'The payment was received',
    'Detta och framåt': 'This and following occurrences',
    'Eventdetaljer kunde inte laddas.': 'Event details could not be loaded.',
    'Eventet är inställt': 'The event is cancelled',
    'Information och historik finns kvar, men eventet genomförs inte.':
        'Information and history remain available, but the event will not take place.',
    'Eventet måste vara inställt eller genomfört innan det kan arkiveras.':
        'The event must be cancelled or completed before it can be archived.',
    'Arkiverade event': 'Archived events',
    'Visa arkiverade event': 'Show archived events',
    'Döljer aktiva event och visar den bevarade historiken.':
        'Hides active events and shows the retained history.',
    'Historiken är bevarad. Öppna ett event för att visa eller återställa det.':
        'The history is retained. Open an event to view or restore it.',
    'Inga arkiverade event': 'No archived events',
    'Arkiverade event för det valda laget visas här.':
        'Archived events for the selected team appear here.',
    'Arkiverad': 'Archived',
    'Eventet är arkiverat': 'The event is archived',
    'Eventet är skrivskyddat men historiken finns kvar.':
        'The event is read-only, but its history remains available.',
    'Återställ från arkiv': 'Restore from archive',
    'Eventet återgår till kalendern med samma status som före arkiveringen.':
        'The event returns to the calendar with the same status it had before archiving.',
    'Eventet har återställts.': 'The event has been restored.',
    'Eventet kunde inte återställas.': 'The event could not be restored.',
    'Välj behörighetsgrupp': 'Select eligibility group',
    'Generera deltagarurval': 'Generate participant selection',
    'Ordinarie spelare prioriteras och urvalet blir alltid reproducerbart.':
        'Regular players are prioritized and the selection is always reproducible.',
    'Använd urval': 'Use selection',
    'Alla behöriga': 'All eligible people',
    'Behörighetsgrupp': 'Eligibility group',
    'Skapa ett balanserat, reproducerbart urval':
        'Create a balanced, reproducible selection',
    'Deltagarurvalet kunde inte sparas. Ladda om och försök igen.':
        'The participant selection could not be saved. Reload and try again.',
    'Eventet kunde inte skapas. Försök igen.':
        'The event could not be created. Please try again.',
    'Frånvarande': 'Absent',
    'Guardianinbjudan är ogiltig eller har gått ut.':
        'The guardian invitation is invalid or has expired.',
    'Guardianrelationen är aktiverad.': 'The guardian relationship is active.',
    'Sessionen har avslutats': 'Your session has ended',
    'Logga in igen för att fortsätta. Ingen skyddad data visas.':
        'Sign in again to continue. No protected data is shown.',
    'Delad enhet': 'Shared device',
    'Spara inte inloggningen i den här webbläsaren.':
        'Do not save the sign-in in this browser.',
    'Inbjudan': 'Invitation',
    'Inbjudan är inte tillgänglig': 'Invitation is unavailable',
    'Länken är ogiltig, återkallad eller har gått ut.':
        'The link is invalid, revoked, or has expired.',
    'Manuell granskning krävs': 'Manual review is required',
    'Inbjudan gäller en annan e-postadress':
        'The invitation is for another e-mail address',
    'Inbjudan skickades till en annan e-postadress än den du är inloggad med. Logga ut och logga in, eller skapa ett konto, med adressen som inbjudan skickades till. Öppna sedan länken i mejlet igen.':
        'The invitation was sent to another e-mail address than the one you are signed in with. Sign out and sign in, or create an account, with the address the invitation was sent to. Then open the link in the e-mail again.',
    'Logga ut och byt konto': 'Sign out and switch account',
    'Mottagaren skapar sitt konto direkt från länken i mejlet.':
        'The recipient creates their account straight from the link in the e-mail.',
    'Visa en kod att dela själv': 'Show a code to share yourself',
    'För många felaktiga koder. Vänta en stund och försök igen.':
        'Too many wrong codes. Wait a while and try again.',
    'Koden finns inte eller har gått ut. Kontrollera den och försök igen.':
        'The code does not exist or has expired. Check it and try again.',
    'Ledaren tas bort ur laget och förlorar sin behörighet här. Historiken bevaras.':
        'The leader is removed from the team and loses their access here. History is kept.',
    'Ledaren är borttagen ur laget.':
        'The leader has been removed from the team.',
    'Det finns redan ett konto med adressen. Logga in med det.':
        'An account already uses the address. Sign in with it.',
    'Inbjudan är accepterad.': 'The invitation is accepted.',
    'Inbjudan skickades till en annan e-postadress än den du är inloggad med.':
        'The invitation was sent to another e-mail address than the one you are signed in with.',
    'Personen har redan ett konto': 'The person already has an account',
    'Personen i inbjudan är redan kopplad till ett annat konto. Kontakta lagets ledare om det är fel.':
        'The person in the invitation is already linked to another account. Contact the team leaders if this is wrong.',
    'Vi kunde inte koppla inbjudan automatiskt. TeamZone visar inga kontouppgifter medan ärendet granskas.':
        'We could not link the invitation automatically. TeamZone shows no account details while the case is reviewed.',
    'Klart': 'Done',
    'Du har blivit inbjuden': 'You have been invited',
    'Giltig till': 'Valid until',
    'Acceptera inbjudan': 'Accept invitation',
    'Logga in för att fortsätta': 'Sign in to continue',
    'Inbjudan kunde inte accepteras. Kontrollera att den fortfarande gäller.':
        'The invitation could not be accepted. Check that it is still valid.',
    'Hela serien': 'The entire series',
    'Inga notiser': 'No notifications',
    'Inga tillåtna träffar': 'No allowed matches',
    'Inga väntande förfrågningar': 'No pending requests',
    'Ingen trupp är uttagen.': 'No squad has been selected.',
    'Kalendern kunde inte uppdateras. Försök igen.':
        'The calendar could not be updated. Please try again.',
    'Kontaktförfrågan skickad.': 'Contact request sent.',
    'Månad': 'Month',
    'Agenda': 'Agenda',
    'Vecka': 'Week',
    'Dag': 'Day',
    'Alla lag': 'All teams',
    'Eventtyp': 'Event type',
    'Alla eventtyper': 'All event types',
    'Föregående period': 'Previous period',
    'Idag': 'Today',
    'Filtrera kalendern': 'Filter the calendar',
    'Veckonummer': 'Week number',
    'Visa veckonummer': 'Show week number',
    'Visa kvartsmarkeringar': 'Show quarter-hour marks',
    'Extra tunna linjer var 15:e minut i dagsvyn.':
        'Extra thin lines every 15 minutes in the day view.',
    'Nästa period': 'Next period',
    'Inga event i vald vy': 'No events in the selected view',
    'Byt datum eller justera filtren.':
        'Change the date or adjust the filters.',
    'Byt månad eller justera filtren.':
        'Change the month or adjust the filters.',
    'Inga event den här dagen.': 'No events on this day.',
    'Inga aktiviteter denna dag.': 'No activities this day.',
    'Inga aktiviteter idag': 'No activities today',
    'Inga aktiviteter': 'No activities',
    'Din kalender är tom den här dagen.': 'Your calendar is empty this day.',
    'medlemmar': 'members',
    'Snabbvägar': 'Shortcuts',
    'Alla lagets aktiviteter': "All the team's activities",
    'Närvaro och resultat': 'Attendance and results',
    'Meddelanden och utskick': 'Messages and mailings',
    'Snittnärvaro': 'Average attendance',
    'igår': 'yesterday',
    'Bilaga': 'Attachment',
    'Skriv ett meddelande …': 'Write a message …',
    'Ledarna får besked.': 'The leaders are told.',
    'Anmäl frånvaro': 'Report absence',
    'Öppna i karta': 'Open in maps',
    'Kommer inte': 'Not coming',
    'Spelarprofil': 'Player profile',
    'Ledarprofil': 'Leader profile',
    'Alla siffror': 'All figures',
    'Medlemskort': 'Member card',
    'Skapa ditt konto': 'Create your account',
    'Välkommen tillbaka': 'Welcome back',
    'Ett konto räcker för alla lag du är med i, som spelare, ledare eller förälder.':
        'One account covers every team you are part of, as a player, leader or parent.',
    'Logga in för att se kallelser, träningar och matcher för dina lag.':
        'Sign in to see callups, training sessions and matches for your teams.',
    'Har du redan ett konto?': 'Already have an account?',
    'Ny i TeamZone?': 'New to TeamZone?',
    'Logga in här': 'Sign in here',
    'Skapa ett konto': 'Create an account',
    'Skapa konto med': 'Create account with',
    'Logga in med': 'Sign in with',
    'Dölj lösenord': 'Hide password',
    'Visa lösenord': 'Show password',
    'Välj ett nytt lösenord': 'Choose a new password',
    'Minst 8 tecken med liten och stor bokstav, siffra och specialtecken. Välj ett lösenord du inte använder någon annanstans.':
        'At least 8 characters with lower and upper case letters, a digit and a symbol. Choose a password you do not use anywhere else.',
    'Har du fått en inbjudan?': 'Have you received an invitation?',
    'Klistra in koden från din ledare eller klubb.':
        'Paste the code from your leader or club.',
    'Kom igång på egen hand': 'Get started on your own',
    'Sök upp ditt lag och skicka en ansökan.':
        'Find your team and send a request.',
    'För dig som startar upp en ny klubb i TeamZone.':
        'For you who are starting a new club in TeamZone.',
    'Följ ärenden du har skickat till TeamZone.':
        'Follow cases you have sent to TeamZone.',
    'Heldag': 'All day',
    'Start': 'Start',
    'Slut': 'End',
    'Tidszon': 'Time zone',
    'Audience': 'Audience',
    'Återkommande serie': 'Recurring series',
    'Intervalltyp': 'Interval type',
    'Dagligen': 'Daily',
    'Veckovis': 'Weekly',
    'Varje': 'Every',
    'Antal': 'Count',
    'Kontrollera titel, tid, audience och serieinställningar.':
        'Check the title, time, audience and series settings.',
    'Publicera event': 'Publish event',
    'Återställ event': 'Restore event',
    'Möte': 'Meeting',
    'Närvarande': 'Present',
    'Okänd': 'Unknown',
    'Planen har skapats.': 'The plan was created.',
    'Planen kunde inte skapas. Försök igen.':
        'The plan could not be created. Please try again.',
    'Påminn': 'Remind',
    'Påmind': 'Reminded',
    'Avböjt': 'Declined',
    'Obesvarat': 'Unanswered',
    'svara gärna': 'please answer',
    'Avslutad': 'Finished',
    'Pågår': 'In progress',
    'Svara som vårdnadshavare': 'Respond as guardian',
    'Svara som ledare': 'Respond as leader',
    'Minuter': 'Minutes',
    'Påminnelsen är skickad.': 'The reminder has been sent.',
    'Kallelsen är återkallad.': 'The call-up has been withdrawn.',
    'Rosteråtgärder': 'Roster actions',
    'Truppen kunde inte laddas.': 'The squad could not be loaded.',
    'Träning': 'Training',
    'År': 'Year',
    'Återkalla': 'Recall',
    'Åtgärden har lagts till.': 'The action was added.',
    'Åtgärden kunde inte sparas. Försök igen.':
        'The action could not be saved. Please try again.',
    'Ändringen är sparad.': 'The change was saved.',
    'Ansökan är skickad till klubben och väntar på beslut.':
        'The request was sent to the club and is awaiting a decision.',
    'Ansökan är godkänd. Välj lagets synlighet för att publicera sidan.':
        'The request was approved. Select the team visibility to publish the page.',
    'Ansökan är avslagen.': 'The request was rejected.',
    'Abonnemang': 'Subscription',
    'Abonnemang kunde inte laddas': 'The subscription could not be loaded',
    'Inga event i perioden': 'No events in this period',
    'Inga utvecklingsplaner ännu': 'No development plans yet',
    'Ingen i truppen ännu': 'No one in the roster yet',
    'Kalendern kunde inte synkroniseras': 'The calendar could not be synced',
    'Återansluter kalendern': 'Reconnecting the calendar',
    'Kalendern visar sparad data': 'The calendar is showing saved data',
    'Sök i truppen': 'Search the roster',
    'Sök i inkorgen': 'Search the inbox',
    'Inga matchande personer': 'No matching people',
    'Inga matchande konversationer': 'No matching conversations',
    'Ändra sökningen eller rensa filtret.':
        'Change the search or clear the filter.',
    'Rensa sökning': 'Clear search',
    'Rensa filter': 'Clear filter',
    'Olästa': 'Unread',
    'Tystade': 'Muted',
    'Visa fler': 'Show more',
    'Kasta ändringar?': 'Discard changes?',
    'Dina osparade ändringar går förlorade.':
        'Your unsaved changes will be lost.',
    'Kasta': 'Discard',
    'Fortsätt redigera': 'Keep editing',
    'Truppen kunde inte laddas': 'The roster could not be loaded',
    'Utvecklingsplaner är inte tillgängliga':
        'Development plans are not available',
    'Bifoga fil': 'Attach file',
    'Ekonomi': 'Economy',
    'Hantera kallelse': 'Manage call-up',
    'Styrelse': 'Board',
    'Svara på kallelse': 'Respond to call-up',
    'Synkronisera': 'Sync',
    'Inbjudan är ogiltig eller har gått ut.':
        'The invitation is invalid or has expired.',
    'Skyddad minderårigdata visas inte i rosterprojektionen.':
        'Protected minor data is not shown in the roster projection.',
    'Skapa, invite, guardian och transfer körs som scopeade serverkommandon.':
        'Create, invite, guardian and transfer use scoped server commands.',
    'Flytta spelare': 'Move player',
    'Flytta inom klubben med bevarad historik.':
        'Move within the club while preserving history.',
    'Spelare': 'Player',
    'Nytt lag': 'New team',
    'Flyttdatum': 'Move date',
    'Anledning': 'Reason',
    'Det tidigare laget och all historik bevaras.':
        'The previous team and all history are preserved.',
    'Flytta': 'Move',
    'Spelaren är flyttad.': 'The player has been moved.',
    'Flytten kunde inte sparas. Ladda om och kontrollera datum och lag.':
        'The move could not be saved. Reload and check the date and teams.',
    'Laddar flyttunderlag': 'Loading move options',
    'Flyttunderlaget kunde inte laddas': 'Move options could not be loaded',
    'Flytten avslutar nuvarande lagtillhörighet och skapar en ny från valt datum.':
        'The move ends the current team assignment and creates a new one from the selected date.',
    'Ingen flytt är möjlig': 'No move is possible',
    'Det behövs en aktiv spelare och minst ett annat aktivt lag i klubben.':
        'An active player and at least one other active team in the club are required.',
    'Arkivering och personuppgifter': 'Archiving and personal data',
    'Avsluta en lagtillhörighet med namngiven historik eller begär skyddad anonymisering.':
        'End a team assignment with named history or request protected anonymization.',
    'Arkivera från laget': 'Archive from team',
    'Avsluta i laget': 'End team membership',
    'Personen flyttas till Tidigare. Historiska fakta bevaras.':
        'The person is moved to Previous. Historical facts are preserved.',
    'Personen flyttas till Arkiverade. Namn, matcher, närvaro och annan historik bevaras.':
        'The person is moved to Archived. Their name, matches, attendance and other history are preserved.',
    'Begär radering av klubbuppgifter': 'Request erasure of club data',
    'Begär anonymisering': 'Request anonymization',
    'En annan klubbansvarig måste godkänna. Namn och lokala personuppgifter anonymiseras, men verksamhetshistorik bevaras.':
        'Another club administrator must approve. The name and local personal data are anonymized, while operational history is preserved.',
    'Raderingsbegäran kunde inte skapas.':
        'The erasure request could not be created.',
    'Anonymiseringsbegäran kunde inte skapas. Kontrollera om det redan finns en väntande begäran för personen.':
        'The anonymization request could not be created. Check whether a pending request already exists for this person.',
    'Godkänn anonymisering': 'Approve anonymization',
    'Du måste vara en annan klubbansvarig än den som startade begäran. Åtgärden kan inte ångras i appen.':
        'You must be a different club administrator from the requester. The action cannot be undone in the app.',
    'Du måste vara en annan klubbansvarig än den som startade begäran. Namnet och personens egna rekord anonymiseras permanent. Lagets historiska fakta bevaras.':
        'You must be a different club administrator from the requester. The name and personal records are permanently anonymized. The team historical facts are preserved.',
    'Godkännandet nekades. Kontrollera behörighet och att initiatorn är en annan användare.':
        'Approval was denied. Check permission and that the requester is another user.',
    'Laddar livscykel': 'Loading lifecycle',
    'Livscykeln kunde inte laddas': 'The lifecycle could not be loaded',
    'Arkivering döljer inte historik. Personuppgiftsradering kräver två separata ansvariga. Global radering granskas alltid av TeamZone.':
        'Archiving does not hide history. Personal data erasure requires two separate administrators. Global erasure is always reviewed by TeamZone.',
    'Avsluta i laget bevarar namn och historik. Anonymisering tar bort identiteten och kräver två separata ansvariga. Global kontoradering granskas alltid av TeamZone.':
        'Ending team membership preserves the name and history. Anonymization removes the identity and requires two separate administrators. Global account erasure is always reviewed by TeamZone.',
    'Personer': 'People',
    'Raderingsbegäranden': 'Erasure requests',
    'Anonymiseringsbegäranden': 'Anonymization requests',
    'Inga pågående raderingsbegäranden.': 'No pending erasure requests.',
    'Inga pågående anonymiseringsbegäranden.':
        'No pending anonymization requests.',
    'Godkänn': 'Approve',
    'Matchöversikt': 'Match overview',
    'Välj alla behöriga': 'Select all eligible people',
    'Ny draft med alla behöriga': 'New draft with all eligible people',
    'Närvaro': 'Attendance',
    'Okänd och frånvarande är alltid separata statusar.':
        'Unknown and absent are always separate statuses.',
    'Truppen kunde inte sparas. Ladda om och försök igen.':
        'The squad could not be saved. Reload and try again.',
    'Ändringen kunde inte sparas. Ladda om och försök igen.':
        'The change could not be saved. Reload and try again.',
    'Eventet ändrades av någon annan. Ladda om och försök igen.':
        'The event was changed by someone else. Reload and try again.',
    'Kontrollera anslutningen och försök igen. Ingen gammal data visas som aktuell.':
        'Check your connection and try again. Stale data is not shown as current.',
    'Event från alla dina valda klubb- och lagkontexter visas här.':
        'Events from all selected club and team contexts appear here.',
    'Abonnemanget uppdateras när betalningen har bekräftats.':
        'The subscription updates after the payment is confirmed.',
    'Öppnar…': 'Opening…',
    'Välj plan': 'Choose plan',
    'Den här rollen saknar behörighet i aktuell lagkontext.':
        'This role lacks permission in the current team context.',
    'Grunden är klar. Nya planer skapas av behörig ledare.':
        'The foundation is ready. New plans are created by an authorized coach.',
    'Du saknar behörighet att utföra den här åtgärden.':
        'You do not have permission to perform this action.',
    'Kommandot kunde inte bekräftas. Kontrollera anslutningen.':
        'The command could not be confirmed. Check your connection.',
    'händelse': 'event',
    'Matchhändelser': 'Match events',
    'Dataminimerad leveranshistorik; meddelandetext visas inte här.':
        'Data-minimized delivery history; message text is not shown here.',
    'Kontaktförfrågan från TeamZone': 'Contact request from TeamZone',
    'Vid akut fara ring 112. Misstänkt brott: 114 14.':
        'In immediate danger, call 112. To report a suspected crime in Sweden, call 114 14.',
    'Ändrad i kalendern': 'Changed in calendar',
    'Pris enligt offert': 'Price by quote',
    'Kostnadsfri': 'Free',
    'Offert': 'Quote',
    'Starta andra halvlek': 'Start second half',
    'Halvtid': 'Half-time',
    'Kort': 'Card',
    'Kort passning': 'Short',
    'Byte': 'Substitution',
    'Skada': 'Injury',
    'Tillbaka': 'Back',
    'Nästa': 'Next',
    'Bekräfta och skapa': 'Confirm and create',
    'Bjud in spelare eller ledare': 'Invite player or leader',
    'Koppla vårdnadshavare': 'Link guardian',
    'Aktiva inbjudningar och koder': 'Active invitations and codes',
    'Vem gäller inbjudan?': 'Who is this invitation for?',
    'Välj vad du vill skapa. Nästa steg förklarar vad som händer '
            'innan något skapas.':
        'Choose what to create. The next step explains what happens '
        'before anything is created.',
    'TeamZone mejlar en personlig länk till en spelare eller ledare i laget.':
        'TeamZone e-mails a personal link to a player or leader in the team.',
    'En delbar kod som flera kan använda för att ansöka om en roll.':
        'A shareable code several people can use to apply for a role.',
    'En riktad inbjudan skickas till en specifik person via e-post och '
            'kopplas till en vald rosterpost. Mottagaren öppnar länken, '
            'verifierar sin e-post och kontot binds automatiskt till rätt '
            'person i laget. Länken fungerar en gång och är giltig i 7 dagar. '
            'TeamZone mejlar länken till adressen nedan, som hämtas från '
            'personens registrerade e-post.':
        'A targeted invitation is sent to a specific person by email and '
        'linked to a chosen roster entry. The recipient opens the link, '
        'verifies their email, and the account is bound to the right '
        'person in the team automatically. The link works once and is '
        'valid for 7 days. TeamZone e-mails the link to the address '
        'below, taken from the person\'s registered e-mail.',
    'Inga barn i truppen är markerade som i behov av '
            'vårdnadshavarkoppling än. Öppna barnets personuppgifter och slå '
            'på "Behöver vårdnadshavarkoppling" innan du fortsätter här.':
        'No children in the roster are marked as needing a guardian link '
        'yet. Open the child\'s details and turn on "Needs guardian '
        'link" before continuing here.',
    'En guardian-koppling länkar en vuxen som redan finns i laget '
            'till ett barn som är markerat som i behov av '
            'vårdnadshavarkoppling. Efter att koden använts kan '
            'vårdnadshavaren se information och svara på kallelser för '
            'barnets räkning.':
        'A guardian link connects an adult already in the team to a child '
        'marked as needing a guardian. Once the code is used, the '
        'guardian can see information and respond to callups on the '
        'child\'s behalf.',
    'En lagkod är en delbar kod som flera personer kan använda för '
            'att ansöka om en vald roll i laget. En behörig ledare granskar '
            'ändå varje ansökan innan personen läggs till. Koden är giltig i '
            '30 dagar och kan användas upp till 100 gånger.':
        'A team code is a shareable code several people can use to apply '
        'for a chosen role in the team. An authorized leader still '
        'reviews every application before the person is added. The '
        'code is valid for 30 days and can be used up to 100 times.',
    'Dela koden fritt — den kan användas flera gånger fram till '
            'utgångsdatumet.':
        'Share the code freely — it can be used several times until it '
        'expires.',
    'Dela koden med mottagaren. De klistrar in den under '
            'Min zon → Använd kod.':
        'Share the code with the recipient. They paste it under '
        'My zone → Use code.',
    'Kommer mejlet inte fram kan du dela koden själv. Mottagaren '
            'anger den under Min zon → Använd kod.':
        'If the e-mail does not arrive, you can share the code yourself. '
        'The recipient enters it under My zone → Use code.',
    'Mejlad': 'E-mailed',
    'Skicka igen': 'Send again',
    'Ingen e-post är registrerad för vårdnadshavaren. Du får en kod att dela själv.':
        'No e-mail is registered for the guardian. You get a code to share yourself.',
    'Inbjudan mejlas till': 'The invitation is e-mailed to',
    'Inbjudan är skickad': 'The invitation is sent',
    'TeamZone mejlar inbjudan till': 'TeamZone e-mails the invitation to',
    'Skapa och skicka': 'Create and send',
    'Skickar till': 'Sending to',
    'Mejlad till': 'E-mailed to',
    'Inbjudan har redan mejlats flera gånger. Dela koden själv.':
        'The invitation has already been e-mailed several times. Share the code yourself.',
    'Mejlet kunde inte skickas. Försök igen eller dela koden själv.':
        'The e-mail could not be sent. Try again or share the code yourself.',
    'Du bjuder in': 'You are inviting',
    'att gå med som': 'to join as',
    'Du kopplar': 'You are linking',
    'som vårdnadshavare till': 'as guardian to',
    'Du skapar en lagkod för rollen':
        'You are creating a team code for the role',
    'Publika sidor': 'Public pages',
    'Länka en vuxen till ett barn som redan finns i truppen.':
        'Link an adult to a child already in the roster.',
    'Alla aktiva personer i truppen har redan ett kopplat konto. '
            'Lägg till en ny person i truppen om du vill bjuda in någon '
            'ytterligare.':
        'Everyone active in the roster already has a linked account. Add '
        'a new person to the roster if you want to invite someone '
        'else.',
    'begärd av': 'requested by',
    'från': 'from',
    'Bjud in': 'Invite',
    'Skicka en inbjudan så personen kan koppla ett konto.':
        'Send an invitation so the person can link an account.',
    'Representation i annat lag': 'Representation on another team',
    'Föreslå personen för ett annat lag i klubben.':
        'Propose the person to another team in the club.',
    'Lagen kunde inte laddas. Försök igen.':
        'The teams could not be loaded. Try again.',
    'Förfrågan skickad. Det andra laget behöver godkänna den.':
        'Request sent. The other team needs to approve it.',
    'erbjuden till': 'offered to',
    'erbjuden av': 'offered by',
    'Förfrågan kunde inte sparas. Kontrollera lag, period och överlapp.':
        'The request could not be saved. Check team, period and overlap.',
    'Redigera profil': 'Edit profile',
    'Ändra uppgifter och hantera lag- och kontoåtgärder.':
        'Change details and manage team and account actions.',
    'Statistik': 'Statistics',
    'Träningsnärvaro': 'Training attendance',
    'Matcher spelade': 'Matches played',
    'Statistiken kunde inte laddas': 'The statistics could not be loaded',
    'Skapa en ny klubb': 'Create a new club',
    'Starta en helt separat klubb med ett första lag.':
        'Start a completely separate club with a first team.',
    'Klubben har skapats.': 'The club has been created.',
    'Allmänt': 'General',
    'Profil': 'Profile',
    'Standardvy för kalendern': 'Default calendar view',
    'Vilken vy kalendern öppnas i. Utan ett val visas månadsvyn.':
        'Which view the calendar opens in. Month view shows without a choice.',
    'Filtrera inkorgen': 'Filter the inbox',
    'Lag och klubbar': 'Teams and clubs',
    'Visar aktivt lag som standard. Välj fler för att '
            'se deras konversationer också.':
        'Shows the active team by default. Pick more to see their '
        'conversations too.',
    'Du kan inte ändra eller ta bort din egen ledarroll.':
        'You can\'t change or remove your own leader role.',
    'Personen spelar i ett annat lag. Använd Flytta eller Representation.':
        'This person plays in another team. Use Move or Representation.',
    'Rollen har redan ändrats av någon annan.':
        'The role was already changed by someone else.',
    'Rollen kunde inte ändras. Försök igen.':
        'The role couldn\'t be changed. Try again.',
    'du': 'you',
    'Ledare och roller': 'Leaders and roles',
    'Inga ledare ännu': 'No leaders yet',
    'är nu ledare i laget.': 'is now a leader of the team.',
    'Ledare kan hantera truppen, kallelser och event i laget.':
        'Leaders can manage the squad, call-ups and events for the team.',
    'Rollerna kunde inte laddas.': 'The roles couldn\'t be loaded.',
    'Lägg till ledare': 'Add leader',
    'Ändra roll': 'Change role',
    'är nu spelare i laget.': 'is now a player in the team.',
    'är inte längre ledare i laget.': 'is no longer a leader of the team.',
    'Ändra till spelare': 'Change to player',
    'Ta bort som ledare': 'Remove as leader',
    'Sök person': 'Search person',
    'Klubbens ledare': 'Club\'s leaders',
    'Klubbens ledare kunde inte laddas.':
        'The club\'s leaders couldn\'t be loaded.',
    'Alla klubbens ledare är redan ledare här.':
        'All of the club\'s leaders already lead this team.',
    'Från truppen': 'From the squad',
    'Ingen i truppen att välja.': 'No one in the squad to choose.',
    'Behåller sin spelarroll': 'Keeps their player role',
    'Ny person': 'New person',
    'Bjud in med en lagkod': 'Invite with a team code',
    'Skapa en lagkod med rollen Ledare under Inbjudningar och lagkoder.':
        'Create a team code with the Leader role under Invitations and team codes.',
    'Lägg till ledarroll': 'Add leader role',
    'Byt från spelare till ledare': 'Switch from player to leader',
    'Byt från ledare till spelare': 'Switch from leader to player',
    'Ta bort ledarrollen': 'Remove leader role',
    'Roll i laget': 'Role in the team',
    'Ingen roll': 'No role',
    'Lägg till ledare, även dig själv eller klubbens befintliga ledare.':
        'Add leaders, including yourself or the club\'s existing leaders.',
    'Uppgifterna kunde inte hämtas. Kontrollera din behörighet och försök igen.':
        'The details couldn\'t be loaded. Check your permissions and try again.',
    'Uppgifterna har ändrats av någon annan. Hämta senaste uppgifter innan du sparar.':
        'Someone else changed these details. Load the latest before saving.',
    'Kunde inte spara. Kontrollera anslutningen och din behörighet och försök igen.':
        'Couldn\'t save. Check your connection and permissions and try again.',
    'Titel och position': 'Title and position',
    'Position': 'Position',
    'Gäller i detta lag och ändrar inte personens behörigheter.':
        'Applies to this team and doesn\'t change the person\'s permissions.',
    'Gäller i detta lag. Titeln ger behörigheter enligt sin mall, om de inte är anpassade.':
        'Applies to this team. The title gives permissions from its template, unless they are customised.',
    'Egen titel': 'Own title',
    'Egen position': 'Own position',
    'detaljerat': 'detailed',
    'Hämta senaste uppgifter': 'Load latest details',
    'Kunde inte hämta uppgifterna': 'Couldn\'t load the details',
    'Hämtar uppgifter…': 'Loading details…',
    'Inga valda': 'None selected',
    'Välj titel': 'Choose title',
    'Ingen titel vald': 'No title chosen',
    'Idrott': 'Sport',
    'Styr vilka spelarpositioner som finns att välja.':
        'Determines which playing positions can be chosen.',
    'Huvudtränare': 'Head coach',
    'Assisterande tränare': 'Assistant coach',
    'Lagledare': 'Team manager',
    'Kontaktperson': 'Contact person',
    'Målvaktstränare': 'Goalkeeper coach',
    'Fystränare': 'Fitness coach',
    'Materialansvarig': 'Equipment manager',
    'Medicinskt ansvarig': 'Medical staff',
    'Kassör': 'Treasurer',
    'Mer': 'More',
    'Boka': 'Book',
    'Bokat.': "Booked.",
    'Förfrågan är skickad för godkännande.':
        "The request is sent for approval.",
    'Bokat. Några resurser väntar på godkännande.':
        "Booked. Some resources wait for approval.",
    'Någon av resurserna hann bli upptagen. Ingen har bokats. Välj igen.':
        "One of the resources was just taken. Nothing was booked. Choose again.",
    'Bokningen kunde inte göras. Försök igen.':
        "The booking could not be made. Try again.",
    'Resurserna kunde inte hämtas. Försök igen.':
        "The resources could not be loaded. Try again.",
    'Organisationen har inga resurser att boka än.':
        "The organisation has no resources to book yet.",
    'Planer': "Pitches",
    'Hallar': "Halls",
    'Omklädningsrum': "Locker rooms",
    'Lokaler': "Rooms",
    'Fordon': "Vehicles",
    'Utrustning': "Equipment",
    'Upptagen': "Busy",
    'Godkänns av en administratör': "Approved by an admin",
    'Några av resurserna godkänns av en administratör. De övriga bokas direkt.':
        "Some of the resources are approved by an admin. The others are booked at once.",
    'Annan tid eller återkommande? Öppna Bokningshanteraren':
        "Another time or recurring? Open the booking manager",
    'Kopplade resursbokningar följer med när tiden ändras. Marginaler före och efter aktiviteten behålls. Om någon resurs inte är tillgänglig stoppas hela ändringen. Resurser som kräver godkännande kan behöva godkännas på nytt.':
        'Linked resource bookings move with the activity when its time changes. Buffers before and after the activity are preserved. If any resource is unavailable, the entire change is blocked. Resources that require approval may need to be approved again.',
    'Ställ in aktiviteten?': 'Cancel the activity?',
    'Aktiviteten ställs in och dess kopplade resursbokningar avbokas. Kallelser återkallas också. Om aktiviteten återaktiveras behöver resurser bokas på nytt.':
        'The activity and its linked resource bookings will be cancelled. Invitations will also be withdrawn. If the activity is reactivated, resources must be booked again.',
    'Resursbokningar': 'Resource bookings',
    'Uppdatera resursbokningar': 'Refresh resource bookings',
    'Ingen resurs är bokad för aktiviteten.':
        'No resource is booked for this activity.',
    'En tidigare bokad resurs är avbokad eller nekad. Aktiviteten är kvar. Kontrollera resursstatus nedan.':
        'A previously booked resource has been cancelled or declined. The activity remains. Check the resource status below.',
    'Boka resurs': 'Book a resource',
    'Avboka resurs': 'Cancel a booking',
    'Avboka': 'Cancel booking',
    'Avboka alla': 'Cancel all',
    'Bara den här': 'Only this one',
    'Resurserna bokades tillsammans. Vill du avboka bara den här eller alla?':
        'The resources were booked together. Cancel only this one or all of them?',
    'Avbokat.': 'Cancelled.',
    'Bokningen kunde inte avbokas. Försök igen.':
        'The booking could not be cancelled. Try again.',
    'Väntar på godkännande': 'Waiting for approval',
    'Klubbens möten': "The club's meetings",
    'Ordförande': "Chair",
    'Sekreterare': "Secretary",
    'Revisor': "Auditor",
    'Ledamot': "Board member",
    'mandatändringar väntar': "mandate changes waiting",
    'aktiva mandat': "active mandates",
    '1 aktivt mandat': '1 active mandate',
    'Inga kassor än': "No accounts yet",
    'poster väntar på attest': "entries waiting for approval",
    'kassor': "accounts",
    'väntar på beslut': "waiting for a decision",
    'Inga väntande': "None waiting",
    'Domartillsättning': "Referee assignment",
    'Klubbens matcher och domare': "The club's matches and referees",
    'Skicka anslag': "Send an announcement",
    'Till ledare, spelare eller hela klubben':
        "To leaders, players or the whole club",
    'Klubbens lag': "The club's teams",
    'Klubben har inga lag än.': "The club has no teams yet.",
    'lagmedlemmar': "team members",
    'Laddar klubbens lag': "Loading the club's teams",
    'Laddar klubbens översikt': "Loading the club's overview",
    'Du har inget eget lag. Här ser du klubbens lag och vad som är på gång.':
        "You have no team of your own. Here are the club's teams and what is coming up.",
    'Inga kommande aktiviteter.': "No coming activities.",
    'Ingen i laget kan ta emot meddelanden från dig i appen än. Ledare och spelare behöver ett konto kopplat till laget.':
        'Nobody in the team can receive messages from you in the app yet. Leaders and players need an account linked to the team.',
    'Anmäl': "Report",
    'Anmäld frånvaro': "Reported absence",
    'Avbytare': "Substitutes",
    'Bänk': "Bench",
    'Du': "You",
    'Formation (t.ex. 4-4-2)': "Formation (e.g. 4-4-2)",
    'Inga spelare att välja.': "No players to choose from.",
    'Ingen startelva ännu.': "No starting line-up yet.",
    'Kallelser till aktiviteter': "Callups for activities",
    'Kan du inte komma?': "Can't you come?",
    'Ledarna får besked. Du behöver inte svara om du kommer.':
        "The leaders are told. You don't need to answer if you come.",
    'Position (frivilligt)': "Position (optional)",
    'Sparat. Gäller nya aktiviteter.': "Saved. Applies to new activities.",
    'Sparat. Kommande aktiviteter som ändrades:':
        "Saved. Coming activities changed:",
    'Startelva': "Starting line-up",
    'Startelvan kunde inte sparas. Försök igen.':
        "The line-up could not be saved. Try again.",
    'Visa för spelarna': "Show to the players",
    'avböjt': "declined",
    'har anmält frånvaro': "has reported absence",
    'komma?': "come?",
    'Ångra': "Undo",
    'Spelarna ser startelvan.': "The players see the line-up.",
    'Spelarna ser inte startelvan än.':
        "The players do not see the line-up yet.",
    'Sätt startelva': "Set line-up",
    'Spelarna kallas och svarar. Stäng av så förväntas alla komma, och den som inte kan anmäler frånvaro.':
        "Players are called up and answer. Turn off to expect everyone, and those who cannot come report absence.",
    'Alla i laget förväntas komma, och den som inte kan anmäler frånvaro. Varje aktivitet kan ändras i menyn ⋮.':
        "Everyone in the team is expected, and those who cannot come report absence. Each activity can be changed in the ⋮ menu.",
    'Vad spelarna ser…': 'What players see…',
    'visas': 'shown',
    'dolt': 'hidden',
    'Ser spelarna vilka som är kallade?': 'Do players see who is called up?',
    'Lagets standard': "The team's default",
    'Ja, för den här aktiviteten': 'Yes, for this activity',
    'Nej, för den här aktiviteten': 'No, for this activity',
    'Valet kunde inte sparas. Försök igen.':
        'The choice could not be saved. Try again.',
    'Uppföljningen visas när aktiviteten är genomförd.':
        'The follow-up shows once the activity has taken place.',
    'Spelarna ser vilka som är kallade': 'Players see who is called up',
    'Gäller lagets aktiviteter. Varje aktivitet kan ändras under Deltagare.':
        "Applies to the team's activities. Each activity can be changed under Participants.",
    'Vår publika sida': 'Our public page',
    'Inget konto i TeamZone': 'No TeamZone account',
    'Ring': 'Call',
    'Skicka e-post': 'Send email',
    'Närvaro, svar och aktiviteter över tid':
        'Attendance, responses and activities over time',
    'Administratör': 'Administrator',
    'Målvakt': 'Goalkeeper',
    'Försvarare': 'Defender',
    'Mittfältare': 'Midfielder',
    'Anfallare': 'Forward',
    'Mittback': 'Centre back',
    'Vänsterback': 'Left back',
    'Högerback': 'Right back',
    'Wingback': 'Wing back',
    'Defensiv mittfältare': 'Defensive midfielder',
    'Central mittfältare': 'Central midfielder',
    'Offensiv mittfältare': 'Attacking midfielder',
    'Vänsterytter': 'Left winger',
    'Högerytter': 'Right winger',
    'Centralanfallare': 'Striker',
    'Nia': 'Back court',
    'Kant': 'Wing',
    'Linjespelare': 'Pivot',
    'Vänsternia': 'Left back',
    'Mittnia': 'Centre back',
    'Högernia': 'Right back',
    'Vänstersexa': 'Left wing',
    'Högersexa': 'Right wing',
    'Fotboll': 'Football',
    'Handboll': 'Handball',
    'Annan idrott': 'Other sport',
    'Övrigt': 'Other',
    'Trupp och medlemmar': 'Squad and members',
    'Lägga till, ändra och bjuda in personer': 'Add, edit and invite people',
    'Ledare och behörigheter': 'Leaders and permissions',
    'Göra personer till ledare och ändra behörigheter':
        'Make people leaders and change permissions',
    'Skapa och flytta event': 'Create and move events',
    'Datum, tid, plats, ställa in och dela':
        'Date, time, place, cancel and share',
    'Kallelser': 'Call-ups',
    'Välja trupp, skicka och påminna': 'Pick the squad, send and remind',
    'Sen närvarorättelse': 'Late attendance correction',
    'Rätta närvaro efter att eventet är över':
        'Correct attendance after the event',
    'Material, uppgifter och filer': 'Equipment, tasks and files',
    'Förberedelser som alla behöver, mötesagenda':
        'Shared preparations, meeting agenda',
    'Träningsupplägg': 'Training plan',
    'Träningsfokus och träningsanteckningar':
        'Training focus and training notes',
    'Matchplan och taktik': 'Match plan and tactics',
    'Matchförberedelse och taktik': 'Match preparation and tactics',
    'Matchläge och resultat': 'Match mode and result',
    'Klocka, mål, resultat och matchrapport':
        'Clock, goals, result and match report',
    'Taktisk liveanalys': 'Tactical live analysis',
    'Observationer, mönster och taktiska beslut under match':
        'Observations, patterns and tactical decisions during the match',
    'Spelarutveckling': 'Player development',
    'Utvecklingsplaner': 'Development plans',
    'Nyheter och lagets publika sida': 'News and the team\'s public page',
    'Målvakts- och fystränare': 'Goalkeeper and fitness coach',
    'Ledare (standard)': 'Leader (standard)',
    'Anpassad': 'Custom',
    'Utgå från mall': 'Start from template',
    'Anpassad – skiljer sig från mallarna':
        'Custom – differs from the templates',
    'Vissa behörigheter ändrades inte eftersom du själv saknar dem.':
        'Some permissions weren\'t changed because you don\'t have them yourself.',
    'Titeln föreslår mallen': 'The title suggests the template',
    'Använd': 'Use',
    'Behörigheterna har ändrats av någon annan. Stäng och öppna igen.':
        'Someone else changed the permissions. Close and open again.',
    'Du kan bara ge eller ta bort behörigheter som du själv har.':
        'You can only give or remove permissions you have yourself.',
    'Du kan inte ta bort din egen behörighet att hantera ledare.':
        'You can\'t remove your own permission to manage leaders.',
    'Laget måste ha minst en person som kan hantera ledare.':
        'The team needs at least one person who can manage leaders.',
    'Behörigheterna kunde inte sparas. Försök igen.':
        'The permissions couldn\'t be saved. Try again.',
    'Behörighet': 'Permission',
    'Behörigheter': 'Permissions',
    'Behörigheterna sparades för': 'Permissions saved for',
    'Nya ledare och behörigheter hanteras av huvudtränaren eller en klubbfunktionär.':
        'New leaders and permissions are managed by the head coach or a club functionary.',
    'Titlar, behörigheter och nya ledare':
        'Titles, permissions and new leaders',
    'Klubbfunktionär – hela klubben': 'Club functionary – whole club',
    'Inga spelare i truppen ännu.': 'No players in the squad yet.',
    'Du har ingen profil i det här laget': 'You have no profile in this team',
    'Byt till ett lag där du är spelare eller ledare, eller se dina uppgifter i Min zon.':
        'Switch to a team where you are a player or leader, or see your details in My zone.',
    'Min profil': 'My profile',
    'Min zon': 'My zone',
    'Lag och ledare': 'Teams and leaders',
    'Styrelse och ekonomi': 'Board and finances',
    'Lagprofil': 'Team profile',
    'Lagbild, presentation, idrott och matchformat.':
        'Team photo, presentation, sport and match format.',
    'Ledare och medlemmar': 'Leaders and members',
    'Publik lagsida': 'Public team page',
    'Ansök om lagsida, webbadress och vad som visas publikt.':
        'Apply for a team page, web address and what is shown publicly.',
    'Publika aktiviteter': 'Public activities',
    'Skriv och publicera lagets nyheter.': "Write and publish the team's news.",
    'Lagprofil, ledare och publikt': 'Profile, leaders and public pages',
    'Kassor, bokföring och attest': 'Accounts, bookkeeping and approval',
    'Ledarnas resor och ersättning från klubben':
        "Leaders' trips and reimbursement from the club",
    'Klubbens avtal med spelare och ledare':
        "The club's agreements with players and leaders",
    'Roller och support': 'Roles and support',
    'Paket och abonnemang': 'Packages and subscription',
    'Mitt i klubben': 'In the club',
    'Mina lag och koder': 'My teams and codes',
    'Vilka lag och roller du är kopplad till. Har du fått en inbjudan eller lagkod lägger du till den här.':
        'The teams and roles you are connected to. Add an invitation or team code you have received here.',
    'Språk, utseende, kalender, notiser, integritet och konto.':
        'Language, appearance, calendar, notifications, privacy and account.',
    'Sökningen kunde inte laddas. Lagets deltagare visas fortfarande.':
        'Search could not be loaded. The team\'s participants are still shown.',
    'Kallelserna är skickade.': 'The callups have been sent.',
    'Kallelserna är skickade, men listan kunde inte uppdateras. Öppna eventet igen.':
        'The callups were sent, but the list could not be updated. Open the event again.',
    'Kallelserna kunde inte bekräftas. Försök igen med samma urval.':
        'The callups could not be confirmed. Try again with the same selection.',
    'Antal minuter sen': 'Minutes late',
    'Antal minuter närvarande': 'Minutes present',
    'Minuter (1–1440)': 'Minutes (1–1440)',
    'Registrera högst 100 personer åt gången.':
        'Record at most 100 people at a time.',
    'Ange en orsak till den sena ändringen (3–500 tecken).':
        'Give a reason for the late change (3–500 characters).',
    'Närvaron är sparad, men listan kunde inte uppdateras. Öppna eventet igen.':
        'Attendance was saved, but the list could not be updated. Open the event again.',
    'Närvaron kunde inte sparas. Listan kan ha ändrats. Ladda om innan du försöker igen.':
        'Attendance could not be saved. The list may have changed. Reload before trying again.',
    'Åtgärden kunde inte utföras. Ladda om och försök igen.':
        'The action could not be completed. Reload and try again.',
    'Svaret kunde inte sparas. Ladda om och försök igen.':
        'The response could not be saved. Reload and try again.',
    'Några påminnelser kunde inte skickas. Ladda om och försök igen.':
        'Some reminders could not be sent. Reload and try again.',
    'Sök deltagare i klubben': 'Search participants in the club',
    'Välj alla spelare': 'Select all players',
    'Påminn alla obesvarade': 'Remind everyone who has not answered',
    'Markera accepterade som närvarande': 'Mark accepted as present',
    'Behörighet kunde inte hämtas. Försök igen':
        'Permissions could not be loaded. Try again',
    'Markera återstående som frånvarande': 'Mark remaining as absent',
    'valda': 'selected',
    'Kalla': 'Call up',
    'Orsak till sen ändring': 'Reason for late change',
    'ändringar': 'changes',
    'kallade': 'called',
    'svarat': 'answered',
    'Avmarkera alla': 'Deselect all',
    'Markera alla': 'Select all',
    'Sen': 'Late',
    'Delvis närvarande': 'Partly present',
    'Ej registrerad': 'Not recorded',
    'Ej kallad': 'Not called',
    'Avmarkera': 'Deselect',
    'Välj': 'Select',
    'Påminn · senast': 'Remind · last',
    'Ej svarat': 'Not answered',
    'Accepterat': 'Accepted',
    'Kallelse': 'Callup',
    'Dölj information om': 'Hide information about',
    'Visa information om': 'Show information about',
    'Närvarostatistik är inte tillgänglig.':
        'Attendance statistics are not available.',
    'Född': 'Born',
    'Du svarar som vårdnadshavare': 'You are answering as guardian',
    'Senaste påminnelse': 'Last reminder',
    'Återkalla kallelse': 'Withdraw callup',
    'Inbjudningar och förfrågningar': 'Invitations and requests',
    'Nästa händelse': 'Next event',
    'Senaste match': 'Latest match',
    'Idrotten ändras av klubbens administratörer.':
        'The sport is changed by the club administrators.',
    'Redigera medlem': 'Edit member',
    'Klubbens färger': 'Club colours',
    'Klubbinställningar': 'Club settings',
    'Uppdatera befintlig': 'Update existing',
    'Uppdatera befintlig person': 'Update an existing person',
    'Telefon, e-post och adress från {name} sparas på personen du väljer. Namnet ändras inte.':
        'Phone, email and address from {name} are saved on the person you choose. The name is not changed.',
    'Truppen kunde inte hämtas.': 'The squad could not be loaded.',
    'Inga personer hittades.': 'No people found.',
    'Möjlig matchning': 'Possible match',
    '{name}s uppgifter är uppdaterade.': "{name}'s details are updated.",
    'Personen kunde inte uppdateras. Försök igen.':
        'The person could not be updated. Try again.',
    'Kontaktuppdatering': 'Contact update',
    'Ledare och samarbete': 'Leaders and cooperation',
    'Mer sällan': 'Less often',
    'Lägg till en spelare eller ledare i laget.':
        'Add a player or leader to the team.',
    'Tillfällig sida med QR-kod där personer fyller i sina uppgifter.':
        'A temporary page with a QR code where people fill in their details.',
    'Aktiva sidor': 'Active pages',
    'Skapa en tillfällig sida där spelare, ledare eller föräldrar fyller i sina kontaktuppgifter utan att logga in. Sidan gäller i 14 dagar och delas med QR-kod eller länk. Det som skickas in hamnar här.':
        'Create a temporary page where players, leaders or parents fill in their contact details without signing in. The page is valid for 14 days and is shared with a QR code or link. What is sent ends up here.',
    'Dela sidan': 'Share the page',
    'Gäller till {date}': 'Valid until {date}',
    'Visa QR-kod': 'Show QR code',
    'Stäng sidan': 'Close the page',
    'Stäng sidan?': 'Close the page?',
    'Sidan slutar fungera direkt. Redan inskickade uppgifter finns kvar. Du kan skapa en ny sida senare.':
        'The page stops working at once. Details already sent are kept. You can create a new page later.',
    'Sidan kunde inte stängas. Försök igen.':
        'The page could not be closed. Try again.',
    'Sidan kunde inte skapas. Kontrollera din behörighet.':
        'The page could not be created. Check your permissions.',
    'Skapa sida för {team}': 'Create a page for {team}',
    'Skapa sida för hela klubben': 'Create a page for the whole club',
    'Kontaktuppgifterna kunde inte hämtas':
        'The contact details could not be loaded',
    'klubbens sida': "the club's page",
    'Kopiera länk': 'Copy link',
    'Länken är kopierad.': 'The link is copied.',
    'Inskickade uppgifter': 'Submitted details',
    'Inskickade kontakter': 'Submitted contacts',
    'Inga inskickade uppgifter just nu.': 'No submitted details right now.',
    'Via {source}': 'Via {source}',
    'Lägg till i {team}': 'Add to {team}',
    'Annat lag eller roll': 'Another team or role',
    '{name} lades till i {team}.': '{name} was added to {team}.',
    'Personen kunde inte läggas till som ledare. Kontrollera att du får hantera lagets ledare.':
        "The person could not be added as a leader. Check that you may manage the team's leaders.",
    'Personen kunde inte läggas till. Försök igen.':
        'The person could not be added. Try again.',
    'Ta bort uppgifterna?': 'Remove the details?',
    '{name}s uppgifter tas bort utan att läggas till.':
        "{name}'s details are removed without being added.",
    'Uppgifterna kunde inte tas bort. Försök igen.':
        'The details could not be removed. Try again.',
    'Kontrollera din behörighet och anslutning och försök igen.':
        'Check your permissions and connection and try again.',
    'Huvudposition': 'Main position',
    'Huvudtitel': 'Main title',
    'huvudtitel': 'main title',
    'Visas i trupplistan och lagväljaren i stället för rollen.':
        'Shown in the squad list and team picker instead of the role.',
    'huvudposition': 'main position',
    'Övriga valda positioner är alternativa positioner.':
        'The other chosen positions are alternative positions.',
    'Ladda upp klubbmärke': 'Upload club badge',
    'Byt klubbmärke': 'Change club badge',
    'Klubb': 'Club',
    'För klubbens administratörer: klubbmärke, färger och verifiering.':
        "For the club's administrators: badge, colours and verification.",
    'Publik klubbsida och lagsidor': 'Public club and team pages',
    'Publika matcher, resultat och träningstider':
        'Public matches, results and training times',
    'Synlighet, webbadress och vad som visas publikt.':
        'Visibility, web address and what is shown publicly.',
    'Färger på klubbens publika sidor.': "Colours on the club's public pages.",
    'Huvudfärg': 'Primary colour',
    'Accentfärg': 'Accent colour',
    'Ogiltig färg': 'Invalid colour',
    'Återställ': 'Reset',
    'Klubbsida': 'Club page',
    'Följ klubben': 'Follow the club',
    'Ange färgerna som #rrggbb, t.ex. #00843d.':
        'Enter the colours as #rrggbb, e.g. #00843d.',
    'Färgerna kunde inte sparas. Försök igen.':
        'The colours could not be saved. Try again.',
    'Färgerna kunde inte hämtas. Bara klubbens administratörer kan ändra dem.':
        "The colours could not be loaded. Only the club's administrators can change them.",
    'Används på klubbens publika klubb- och lagsidor. Ljusa huvudfärger mörkas automatiskt så att texten går att läsa.':
        "Used on the club's public club and team pages. Light primary colours are darkened automatically so the text stays readable.",
    'Personen har ett konto och sköter sina kontaktuppgifter själv.':
        'The person has an account and keeps their own contact details.',
    'Ta ett foto': 'Take a photo',
    'Välj från bilder': 'Choose from photos',
    'Kameran kunde inte öppnas.': 'The camera could not be opened.',
    'Om laget': 'About the team',
    'Händelserna kunde inte laddas.': 'Events could not be loaded.',
    'Inga kommande händelser.': 'No upcoming events.',
    'Inga spelade matcher ännu.': 'No matches played yet.',
    'Vy och filter': 'View and filters',
    'Vy': 'View',
    'Flera klubbar': 'Several clubs',
    'Nytt meddelande': 'New message',
    'Sök mottagare': 'Search recipients',
    'Välj en eller flera mottagare': 'Choose one or more recipients',
    'Direktmeddelande': 'Direct message',
    'Gruppkonversation': 'Group conversation',
    'Starta konversation': 'Start conversation',
    'Skapa grupp': 'Create group',
    'Inga mottagare matchar sökningen.': 'No recipients match the search.',
    'Ta bort {name}': 'Remove {name}',
    'Visa konversationer': 'Show conversations',
    'Dölj konversationer': 'Hide conversations',
    'olästa': 'unread',
    'Ange ett gruppnamn.': 'Enter a group name.',
    'Om du accepterar kan ni starta en privat konversation i TeamZone.':
        'If you accept, you can start a private conversation in TeamZone.',
    'Meddelandeförhandsvisningar visas bara här för chattar du har tillgång till.':
        'Message previews are only shown here for chats you have access to.',
    'Konversationen döljs bara för dig. Övriga deltagare och historiken påverkas inte.':
        'The conversation is hidden only for you. Other participants and the history are not affected.',
    'Du lämnar konversationen. Tidigare meddelanden finns kvar för övriga deltagare.':
        'You leave the conversation. Earlier messages remain for the other participants.',
    'Båda': 'Both',
    'Personen lades till, men roll, titel eller position kunde inte sparas. Ändra det på personens profil.':
        'The person was added, but the role, title or position could not be saved. Change it on the person\'s profile.',
    'Ange motståndare.': 'Enter the opponent.',
    'Motståndarens namn är för långt.': 'The opponent name is too long.',
    'Sluttiden måste vara efter starttiden.':
        'The end time must be after the start time.',
    'Samlingen ska vara 0–1440 minuter före start.':
        'Gathering must be 0–1440 minutes before the start.',
    'Ange en tidszon.': 'Enter a time zone.',
    'Kontrollera serien: 2–104 tillfällen och ett intervall på 1–52.':
        'Check the series: 2–104 occurrences and an interval of 1–52.',
    'När': 'When',
    'Från': 'From',
    'Till': 'To',
    'Datum': 'Date',
    'Samling kl.': 'Gathering at',
    'Skapar ett event per tillfälle.': 'Creates one event per occurrence.',
    'T.ex. konstgräsplanen': 'E.g. the artificial pitch',
    'Detaljer': 'Details',
    'Spara som utkast': 'Save as draft',
    'Planeras klart och publiceras senare.':
        'Finish planning and publish later.',
    'Fler inställningar': 'More settings',
    'dag': 'day',
    'vecka': 'week',
    '{count} tillfällen': '{count} occurrences',
    'Anläggning': 'Facility',
    'T.ex. Bergby IP': 'E.g. Bergby sports ground',
    'Plan (valfritt)': 'Pitch (optional)',
    'T.ex. Plan 3': 'E.g. Pitch 3',
    'Underlag (valfritt)': 'Surface (optional)',
    'T.ex. konstgräs': 'E.g. artificial grass',
    'Ange anläggning för planen och underlaget.':
        'Enter the facility for the pitch and surface.',
    'Kontrollera e-postadressen.': 'Check the email address.',
    'Telefonnumret får bara innehålla siffror, mellanslag, bindestreck och +.':
        'The phone number may only contain digits, spaces, hyphens and +.',
    'Profilen har ändrats någon annanstans. Öppna den igen.':
        'The profile was changed elsewhere. Open it again.',
    'Du har redan en begäran som inte är klar.':
        'You already have a request that is not finished.',
    'Det är redan din inloggningsadress.':
        'That is already your login address.',
    'Det gick inte att spara. Försök igen.': 'Could not save. Try again.',
    'Bilden får vara högst 2 MB.': 'The picture may be at most 2 MB.',
    'Ange ditt namn.': 'Enter your name.',
    'Begäran är skickad. Supporten återkommer innan något ändras.':
        'The request was sent. Support gets back to you before anything changes.',
    'Kolla din e-post': 'Check your email',
    'Vi har skickat en bekräftelselänk till {email}. Bytet gäller när du har bekräftat.':
        'We sent a confirmation link to {email}. The change applies once you confirm.',
    'Bekräftelsen kunde inte skickas. Försök igen om en stund.':
        'The confirmation could not be sent. Try again in a while.',
    'Väntar på support: byte till {email}.':
        'Waiting for support: change to {email}.',
    'Godkänt: bekräfta bytet till {email}.':
        'Approved: confirm the change to {email}.',
    'Den senaste begäran avslogs.': 'The latest request was declined.',
    'Inloggningsadress': 'Login address',
    'Bekräfta bytet': 'Confirm the change',
    'Avbryt begäran': 'Cancel request',
    'Begär byte av inloggningsadress': 'Request a new login address',
    'Av säkerhetsskäl granskar supporten varje byte. Därefter bekräftar du via en länk i e-posten.':
        'For security, support reviews every change. Then you confirm with a link in the email.',
    'Mina uppgifter': 'My details',
    'Adresser och integritet': 'Addresses and privacy',
    'Ta bort åtkomst': 'Remove access',
    'Flera adresser, klubbval och begränsad åtkomst':
        'Multiple addresses, club choices and restricted access',
    'Uppgifterna kunde inte hämtas.': 'Could not load the details.',
    'Ändringen kunde inte sparas. Uppdatera innan du försöker igen.':
        'Could not save the change. Refresh before trying again.',
    'Namn på adressen': 'Address label',
    'Begränsa personuppgifter': 'Restrict personal details',
    'Stäng av begränsningen': 'Turn off restricted access',
    'Visningsnamn i laget': 'Team display name',
    'Privat namn': 'Private name',
    'Säker kontakt-e-post': 'Safe contact email',
    'Säkert telefonnummer': 'Safe phone number',
    'Dina adresser': 'Your addresses',
    'Adresser delas bara med de klubbar du väljer. Ingen huvudadress krävs.':
        'Addresses are shared only with clubs you choose. No primary address is required.',
    'Ta bort adressen?': 'Delete this address?',
    'Klubbar som använder adressen får ingen vald adress.':
        'Clubs using this address will no longer have a selected address.',
    'Lägg till adress': 'Add address',
    'Kontaktadress per klubb': 'Contact address per club',
    'Ingen adress delas': 'No address shared',
    'Begränsad åtkomst': 'Restricted access',
    'Bara du och behörig vårdnadshavare kan ändra dessa inställningar. Utvalda kontaktpersoner får läsa säker kontaktväg och klubbens valda adress.':
        'Only you and an authorized guardian can change these settings. Selected contacts can read safe contact details and the address selected for their club.',
    'Ändra säker kontaktväg': 'Edit safe contact details',
    'Ändra uppgifterna under Adresser och integritet.':
        'Edit these details under Addresses and privacy.',
    'Ändra adressen under Adresser och integritet.':
        'Edit the address under Addresses and privacy.',
    'Hantera flera adresser och klubbval under Adresser och integritet.':
        'Manage multiple addresses and club choices under Addresses and privacy.',
    'Använd ett visningsnamn som inte avslöjar identiteten. Namn, kontaktuppgifter, födelsedata och profilbild tas bort från vanliga vyer. Granska även tidigare fritext, foton och exporter. Vanliga aviseringar stängs av.':
        'Choose a display name that does not reveal identity. Name, contact details, birth details and profile photo are removed from ordinary views. Also review previous free text, photos and exports. Ordinary notifications are disabled.',
    'Namnet från före skyddat läge återställs. Kontaktuppgifter, bilder och publiceringssamtycken återställs inte automatiskt.':
        'The name from before restricted access is restored. Contact details, photos and publication consents are not restored automatically.',
    'Kontaktuppdateringar': 'Contact updates',
    'För dig och barn du är behörig vårdnadshavare för.':
        'For you and children you are authorized to represent.',
    'Förslagen kunde inte hämtas.': 'Could not load change requests.',
    'Inga väntande ändringsförslag.': 'No pending change requests.',
    'Godkända uppgifter gäller i alla lag och klubbar. Inloggningsadressen ändras inte.':
        'Approved details apply to all teams and clubs. Your login email stays the same.',
    'Nuvarande': 'Current',
    'Föreslaget': 'Proposed',
    'Godkänn ändringen': 'Approve change',
    'Uppgifterna har ändrats sedan förslaget skapades. Avvisa och be om ett nytt förslag.':
        'The details have changed since this request was created. Reject it and ask for a new request.',
    'Förslaget kunde inte hanteras. Uppdatera listan och försök igen.':
        'Could not process this request. Refresh the list and try again.',
    'Kontaktuppgifterna är uppdaterade i alla dina lag och klubbar.':
        'Contact details have been updated across all your teams and clubs.',
    'Ändringsförslaget är avvisat.': 'The change request was rejected.',
    'Ändringsförslaget för {name} väntar på godkännande av personen eller en behörig vårdnadshavare.':
        'The change request for {name} is awaiting approval by the person or an authorized guardian.',
    'Telefon, e-post och adress från {name} föreslås för personen du väljer. För personer med konto krävs godkännande av personen eller en behörig vårdnadshavare. Namnet ändras inte.':
        'Phone, email and address from {name} are proposed for the selected person. Account holders or an authorized guardian must approve the change. The name stays the same.',
    'Profilen kunde inte laddas': 'The profile could not be loaded',
    'Byt bild': 'Change picture',
    'Lägg till bild': 'Add picture',
    'Ta bort bild': 'Remove picture',
    'Kontakt-e-post': 'Contact email',
    'Telefon': 'Phone',
    'Kontaktuppgifterna visas bara för dig och ledarna i dina lag. Profilbilden syns för alla i dina klubbar.':
        'Contact details are shown only to you and the leaders of your teams. Your picture is visible to everyone in your clubs.',
    'Beskriv varför med minst 5 tecken.':
        'Describe why in at least 5 characters.',
    'Byt inloggningsadress': 'Change login address',
    'Supporten granskar begäran. När den är godkänd bekräftar du bytet via en länk som skickas till den nya adressen.':
        'Support reviews the request. Once approved, you confirm the change with a link sent to the new address.',
    'Ny inloggningsadress': 'New login address',
    'Varför vill du byta?': 'Why do you want to change?',
    'Skicka till support': 'Send to support',
    'Namn saknas': 'Name missing',
    'Lägg till kontaktuppgifter': 'Add contact details',
    'E-post': 'Email',
    'Ingen angiven': 'None given',
    'Inget angivet': 'None given',
    'Ifyllt av klubben.': 'Filled in by the club.',
    'Redigera mina uppgifter': 'Edit my details',
    'Namn, kontaktuppgifter och profilbild.':
        'Name, contact details and picture.',
    'Ändra kontaktuppgifter': 'Change contact details',
    'Personen har inget konto, så klubben fyller i uppgifterna.':
        'The person has no account, so the club fills in the details.',
    'Kontaktuppgifter': 'Contact details',
    'Godkänn byte': 'Approve change',
    'Avslå byte': 'Decline change',
    'T.ex. hur identiteten kontrollerades.':
        'E.g. how the identity was checked.',
    'Beslutet kunde inte sparas. Ladda om.':
        'The decision could not be saved. Reload.',
    'Byte av inloggningsadress': 'Login address changes',
    'Min assistents uppgiftstyper': 'Min assistent task types',
    'Meddelanden från klubbsajten': 'Messages from the club site',
    '{count} att hantera': '{count} to handle',
    'Allt är hanterat': 'All handled',
    'Matchpoolen': 'Match pool',
    'Filtrera truppen': 'Filter the squad',
    'Assisterande domare 2': 'Assistant referee 2',
    'Assisterande domare 1': 'Assistant referee 1',
    'Huvuddomare': 'Referee',
    'Bekräftad': 'Confirmed',
    'Visa domaruppdragen': 'Show referee assignments',
    'Lagets ledare och spelare ser detaljerna. Du ser vad, när och var.':
        "The team's leaders and players see the details. You see what, when and where.",
    'Väntar på svar från laget': 'Awaiting the team',
    'Väntar på ditt svar': 'Awaiting your reply',
    'Domare (väntar på svar)': 'Referee (awaiting reply)',
    'Domaruppdrag': 'Referee assignments',
    'är inte längre domartillsättare.': 'is no longer a referee assigner.',
    'är nu domartillsättare.': 'is now a referee assigner.',
    'är inte längre domare.': 'is no longer a referee.',
    'är nu domare.': 'is now a referee.',
    'Ta bort rollen domartillsättare': 'Remove the referee assigner role',
    'Lägg till rollen domartillsättare': 'Add the referee assigner role',
    'Ta bort domarrollen': 'Remove the referee role',
    'Lägg till domarroll': 'Add referee role',
    'Domartillsättare': 'Referee assigner',
    'Domare': 'Referee',
    'Dra uppåt eller nedåt för att flytta assistenten':
        'Drag up or down to move the assistant',
    'Sortera': 'Sort',
    'Namn A–Ö': 'Name A–Z',
    'Alla positioner': 'All positions',
    'Alla åldrar': 'All ages',
    'Visa profil': 'Show profile',
    'Nya kontaktuppgifter': 'New contact details',
    'Granska kontaktuppgifter': 'Review contact details',
    'Redigera uppgifter': 'Edit details',
    'Position och titel': 'Position and title',
    'Representera annat lag': 'Represent another team',
    'Spelaren kunde inte laddas. Försök igen.':
        'The player could not be loaded. Try again.',
    'Ett år': 'One year',
    'Spann': 'Span',
    'Yngre än': 'Younger than',
    'Äldre än': 'Older than',
    'Spelare och ledare': 'Players and leaders',
    'Bara spelare': 'Only players',
    'Bara ledare': 'Only leaders',
    'Återställ filter': 'Reset filter',
    'Inkorg': 'Inbox',
    'Matchpool': 'Match pool',
    'Klubbsajt': 'Club site',
    'Rensa sökningen': 'Clear the search',
    '{count} konversationer med nytt': '{count} conversations with news',
    'Konversationer om träningsmatcher': 'Conversations about friendlies',
    'Rapporterade annonser i matchpoolen': 'Reported match pool listings',
    'Kön kunde inte laddas.': 'The queue could not be loaded.',
    'Inga väntande begäranden.': 'No pending requests.',
    'Kontrollera adressen och postnumret.':
        'Check the address and postal code.',
    'Gatuadress': 'Street address',
    'Postnummer': 'Postal code',
    'Ort': 'City',
    'Adress': 'Address',
    'Visa medlemskort': 'Show member card',
    'Klubbmärke': 'Club badge',
    'Visas på klubbens medlemskort.': 'Shown on the club member cards.',
    'Medlemskortet kunde inte laddas.': 'The member card could not be loaded.',
    'Visa framsidan': 'Show the front',
    'Visa baksidan': 'Show the back',
    'MEDLEMSKORT': 'MEMBER CARD',
    'Roll': 'Role',
    'Vårdnadshavare till': 'Guardian of',
    'Medlems-ID': 'Member ID',
    'Medlem sedan': 'Member since',
    'Adress och kontaktuppgifter visas bara för personen och lagets ledare.':
        'Address and contact details are shown only to the person and the team leaders.',
    'Ingen adress angiven': 'No address given',
    'Klubbmärket får vara högst 1 MB.': 'The club badge may be at most 1 MB.',
    'Klubbmärket kunde inte sparas.': 'The club badge could not be saved.',
    'Klubbmärket kunde inte tas bort.': 'The club badge could not be removed.',
    'Visas på medlemskorten och, när klubbsidan är publicerad, på klubbens publika sidor. PNG, JPG eller WebP, högst 1 MB.':
        "Shown on the member cards and, when the club page is published, on the club's public pages. PNG, JPG or WebP, at most 1 MB.",
    'Välj bild': 'Choose image',
    'Markera som läst': 'Mark as read',
    'Ta bort notisen': 'Remove notification',
    'Medlemsinfo': 'Member info',
    'Statistik visas för personen själv och lagets ledare.':
        'Statistics are shown to the person and the team leaders.',
    'Träning och match': 'Training and matches',
    'Mål': 'Goals',
    'Assist': 'Assists',
    'Mottagna': 'Received',
    'Tackat ja': 'Accepted',
    'Tackat nej': 'Declined',
    'Snittid för svar': 'Average response time',
    'Appen': 'The app',
    'Dagar i rad': 'Days in a row',
    'Längsta svit': 'Longest streak',
    'Aktiva dagar (30 d)': 'Active days (30 d)',
    'Skickade meddelanden': 'Messages sent',
    'Appanvändning visas bara för personen själv.':
        'App use is shown only to the person.',
    'dygn': 'days',
    'Presentation': 'Presentation',
    'T.ex. Flicklag': 'E.g. Girls team',
    'T.ex. F2012': 'E.g. F2012',
    'Vilka ni är, var ni tränar och vad som gäller för laget.':
        'Who you are, where you train and what applies to the team.',
    'Tryck för att välja lagbild': 'Tap to choose a team picture',
    'Lagprofilen kunde inte sparas. Försök igen.':
        'The team profile could not be saved. Try again.',
  };
  String get signOut => isSwedish ? 'Logga ut' : 'Sign out';
  String eventOwner(String name) =>
      isSwedish ? '$name (ägare)' : '$name (owner)';
  String selectedParticipants(int count) =>
      isSwedish ? '$count valda deltagare' : '$count selected participants';
  String callupSummary(int total, int accepted, int pending) => isSwedish
      ? '$total skickade · $accepted accepterade · $pending väntar'
      : '$total sent · $accepted accepted · $pending pending';
  String registeredParticipants(int count) => isSwedish
      ? '$count registrerade deltagare'
      : '$count participants recorded';
  String get viewParticipantsAndResponses => isSwedish
      ? 'Visa deltagare och mina svar'
      : 'View participants and my responses';
  String get manageEventParticipation => isSwedish
      ? 'Hantera urval, kallelser, svar och närvaro'
      : 'Manage selection, call-ups, responses and attendance';
  String preparationTitle(String eventType) => switch (eventType) {
    'match' => isSwedish ? 'Matchförberedelser' : 'Match preparation',
    'training' => isSwedish ? 'Träningsförberedelser' : 'Training preparation',
    'meeting' => isSwedish ? 'Mötesförberedelser' : 'Meeting preparation',
    _ => isSwedish ? 'Förberedelser' : 'Preparation',
  };
  String preparationDescription(String eventType) => eventType == 'match'
      ? (isSwedish
            ? 'Planera trupp, taktik och matchgenomförande i Match Space.'
            : 'Plan the squad, tactics and match delivery in Match Space.')
      : (isSwedish
            ? 'Samla deltagare och uppdatera eventets information före genomförandet.'
            : 'Gather participants and update the event information before it starts.');
  String matchSpaceAction(bool v2) => v2
      ? (isSwedish ? 'Öppna Match Space' : 'Open Match Space')
      : (isSwedish ? 'Öppna matchöversikt' : 'Open match overview');
  String get followUpUnavailable => isSwedish
      ? 'Uppföljningsuppgifter är inte tillgängliga för din roll.'
      : 'Follow-up information is not available for your role.';
  String attendanceSummary(int recorded, int total) => isSwedish
      ? '$recorded av $total närvarostatusar registrerade.'
      : '$recorded of $total attendance statuses recorded.';
  String selectAllPlayersLabel(int count) => count == 0
      ? (isSwedish ? 'Alla spelare valda' : 'All players selected')
      : (isSwedish
            ? 'Välj alla spelare ($count)'
            : 'Select all players ($count)');
  String remindAllUnansweredLabel(int count) => count == 0
      ? (isSwedish ? 'Alla har svarat' : 'Everyone has answered')
      : (isSwedish
            ? 'Påminn alla obesvarade ($count)'
            : 'Remind everyone unanswered ($count)');
  String markAllPresentLabel(int count) => isSwedish
      ? 'Sätt alla accepterade som deltog ($count)'
      : 'Mark everyone who accepted as attended ($count)';
  String welcome(String name) => name.isEmpty
      ? (isSwedish ? 'Välkommen' : 'Welcome')
      : (isSwedish ? 'Välkommen, $name' : 'Welcome, $name');
  String get waitingRoom => isSwedish
      ? 'Ditt konto är klart men saknar ännu en aktiv klubb- eller lagrelation. Här kommer du senare kunna hantera inbjudningar och ansökningar.'
      : 'Your account is ready but does not yet have an active club or team relationship. Invitations and requests will be handled here later.';
  String destination(String path) => switch (path) {
    '/home' => isSwedish ? 'Hem' : 'Home',
    '/team' => isSwedish ? 'Laget' : 'Team',
    '/calendar' => isSwedish ? 'Kalender' : 'Calendar',
    '/inbox' => isSwedish ? 'Inkorg' : 'Inbox',
    '/statistics' => isSwedish ? 'Statistik' : 'Statistics',
    '/development' => isSwedish ? 'Utveckling' : 'Development',
    '/workspaces' => isSwedish ? 'Arbetsytor' : 'Workspaces',
    '/settings' => isSwedish ? 'Inställningar' : 'Settings',
    '/economy' => isSwedish ? 'Ekonomi' : 'Economy',
    '/board' => isSwedish ? 'Styrelse' : 'Board',
    _ => '',
  };
  String get surfaceReady => isSwedish
      ? 'Ytan är säkert förberedd. Domäninnehåll kommer i en senare slice.'
      : 'This surface is safely prepared. Domain content arrives in a later slice.';
  String get couldNotLoad =>
      isSwedish ? 'Kunde inte hämta innehållet' : 'Could not load content';
  String get safeError => isSwedish
      ? 'Kontrollera anslutningen och försök igen.'
      : 'Check your connection and try again.';
  String get offlineData => isSwedish
      ? 'Visar senast verifierade data'
      : 'Showing last verified data';
  String lastUpdated(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final formatted =
        '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
    return isSwedish ? 'Uppdaterad $formatted' : 'Updated $formatted';
  }

  String get upcomingEvents =>
      isSwedish ? 'Kommande aktiviteter' : 'Upcoming events';
  String get pendingCallups =>
      isSwedish ? 'Kallelser att svara på' : 'Call-ups awaiting response';
  String get pendingNotifications =>
      isSwedish ? 'Väntande aviseringar' : 'Pending notifications';
  String get inboxEmpty => isSwedish ? 'Inkorgen är tom' : 'The inbox is empty';
  String get messagesLater => isSwedish
      ? 'Meddelanden aktiveras i en senare slice.'
      : 'Messages will be enabled in a later slice.';
  String get inboxSafeEmpty => isSwedish
      ? 'Du har inga trådar i den här kontexten.'
      : 'You have no threads in this context.';
  String get newMessage => isSwedish ? 'Nytt meddelande' : 'New message';
  String get noAllowedRecipients => isSwedish
      ? 'Det finns inga tillåtna mottagare i den här kontexten.'
      : 'There are no allowed recipients in this context.';
  String get chooseRecipient =>
      isSwedish ? 'Välj mottagare' : 'Choose recipient';
  String get directMessage => isSwedish ? 'Direktmeddelande' : 'Direct message';
  String get noMessages =>
      isSwedish ? 'Inga meddelanden ännu' : 'No messages yet';
  String get muteThread =>
      isSwedish ? 'Ändra aviseringar' : 'Change notifications';
  String get messageBody => isSwedish ? 'Meddelande' : 'Message';
  String get sendMessage => isSwedish ? 'Skicka meddelande' : 'Send message';
  String get recalledMessage =>
      isSwedish ? 'Meddelandet har återkallats' : 'This message was recalled';
  String get noStatistics => isSwedish
      ? 'Ingen närvarostatistik ännu'
      : 'No attendance statistics yet';
  String get statisticsEmpty => isSwedish
      ? 'Statistik visas när närvaro har registrerats.'
      : 'Statistics appear after attendance is recorded.';
  String get present => isSwedish ? 'Närvarande' : 'Present';
  String get late => isSwedish ? 'Sen' : 'Late';
  String get partial => isSwedish ? 'Delvis' : 'Partial';
  String get absent => isSwedish ? 'Frånvarande' : 'Absent';
  String get unknown => isSwedish ? 'Ej registrerad' : 'Not recorded';
  String nextEventAt(DateTime value) {
    // "Nästa aktivitet 20 okt 17:30", not the raw timestamp.
    final local = value.toLocal();
    const sv = [
      'jan',
      'feb',
      'mar',
      'apr',
      'maj',
      'jun',
      'jul',
      'aug',
      'sep',
      'okt',
      'nov',
      'dec',
    ];
    const en = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return isSwedish
        ? 'Nästa aktivitet ${local.day} ${sv[local.month - 1]} $time'
        : 'Next event ${en[local.month - 1]} ${local.day} $time';
  }

  String action(String value) => switch (value) {
    'create_event' => isSwedish ? 'Skapa aktivitet' : 'Create event',
    'manage_roster' => isSwedish ? 'Hantera trupp' : 'Manage roster',
    'manage_squad' => isSwedish ? 'Hantera uttagning' : 'Manage squad',
    'record_attendance' =>
      isSwedish ? 'Registrera närvaro' : 'Record attendance',
    _ => isSwedish ? 'Öppna' : 'Open',
  };
  String get pageNotFound => isSwedish ? 'Sidan finns inte' : 'Page not found';
  String get linkNotAvailable => isSwedish
      ? 'Länken kunde inte öppnas i den här versionen av TeamZone.'
      : 'The link could not be opened in this version of TeamZone.';
}
