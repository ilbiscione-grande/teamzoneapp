import 'package:flutter/widgets.dart';

/// Copy for Tacticsboard's team seats (decision package 14, PRD-06): the
/// club's page and support's part.
class TacticsboardSeatStrings {
  const TacticsboardSeatStrings._(this.isSwedish);
  final bool isSwedish;

  static TacticsboardSeatStrings of(BuildContext context) =>
      TacticsboardSeatStrings._(
        Localizations.localeOf(context).languageCode.toLowerCase() == 'sv',
      );

  String _pick(String swedish, String english) => isSwedish ? swedish : english;

  String get title => _pick('Tacticsboard för lagen', 'Tacticsboard for teams');
  String get tileSubtitle => _pick(
    'Välj vilka lag som har en lagplats',
    'Choose which teams have a team seat',
  );
  String get explained => _pick(
    'Alla ledare i ett lag med lagplats får Tacticsboard, även för egna '
        'tavlor. Spelare, vårdnadshavare och klubbens roller får det inte '
        'via platsen. En plats räcker för upp till 6 ledare.',
    'Every leader in a team with a seat gets Tacticsboard, also for their '
        'own boards. Players, guardians and club roles do not get it through '
        'the seat. A seat covers up to 6 leaders.',
  );
  String used(int used, int seats) => _pick(
    '$used av $seats lagplatser används',
    '$used of $seats team seats in use',
  );
  String get noSeats => _pick(
    'Klubben har inga lagplatser än. Kontakta TeamZones support för att få '
        'platser under betan.',
    'The club has no team seats yet. Contact TeamZone support to get seats '
        'during the beta.',
  );
  String leaders(int count) => _pick(
    count == 1 ? '1 ledare' : '$count ledare',
    count == 1 ? '1 leader' : '$count leaders',
  );
  String overLimit(int limit) => _pick(
    'Fler än $limit ledare. Ingen förlorar tillgången, men en plats gäller '
        'ett vanligt lag.',
    'More than $limit leaders. Nobody loses access, but a seat is for one '
        'ordinary team.',
  );
  String get waiting =>
      _pick('Väntar på en ledig plats', 'Waiting for a free seat');
  String get loadFailed => _pick(
    'Lagplatserna kunde inte hämtas.',
    'The team seats could not be loaded.',
  );
  String get saveFailed => _pick(
    'Ändringen kunde inte sparas. Försök igen.',
    'The change could not be saved. Try again.',
  );
  String get noFreeSeat => _pick(
    'Alla lagplatser används. Ta bort platsen från ett annat lag först.',
    'All team seats are in use. Remove the seat from another team first.',
  );
  String get noTeams =>
      _pick('Klubben har inga lag.', 'The club has no teams.');

  String get lockedTitle =>
      _pick('Tavlor från Tacticsboard', 'Boards from Tacticsboard');
  String get lockedText => _pick(
    'Att länka en tavla kräver Tacticsboard: ett eget abonnemang, eller att '
        'du är ledare i ett lag som klubben gett en lagplats. Fråga klubbens '
        'admin om en lagplats, eller läs mer på webtools.teamzoneapp.se.',
    'Linking a board needs Tacticsboard: a subscription of your own, or '
        'being a leader in a team the club has given a team seat. Ask your '
        'club admin for a seat, or read more at webtools.teamzoneapp.se.',
  );
  String get ok => 'OK';

  // Support.
  String get supportHeading => _pick('Tacticsboard', 'Tacticsboard');
  String supportSeats(int seats, int used) => _pick(
    '$seats lagplatser, $used används',
    '$seats team seats, $used in use',
  );
  String get changeSeats => _pick('Ändra lagplatser', 'Change team seats');
  String get seatCount => _pick('Antal lagplatser', 'Number of team seats');
  String get seatCountInvalid => _pick(
    'Ange ett antal mellan 0 och 500.',
    'Enter a number from 0 to 500.',
  );
  String get seatsBody => _pick(
    'Platserna som supporten ger gäller tills de ändras. Betalda platser '
        'läggs till när betalningen finns. Färre platser än lag med plats: '
        'de lag som fick plats sist väntar.',
    'Seats given by support last until changed. Paid seats are added once '
        'payment exists. Fewer seats than seated teams: the teams seated '
        'last wait.',
  );
  String get save => _pick('Spara', 'Save');
  String seatsSaved(int seats) => _pick(
    'Klubben har nu $seats lagplatser.',
    'The club now has $seats team seats.',
  );
  String get seatClubsHeading => _pick('Lagplatser', 'Team seats');
  String get seatClubsNone => _pick(
    'Ingen klubb har lagplatser än. Ge platser från klubbens sida under Klubbar.',
    'No club has team seats yet. Give seats from the club under Clubs.',
  );
  String seatClub(int seats, int used, int waiting) => _pick(
    '$used av $seats används${waiting > 0 ? ', $waiting väntar' : ''}',
    '$used of $seats in use${waiting > 0 ? ', $waiting waiting' : ''}',
  );
  String teamOverLimit(String team, int leaders) =>
      _pick('$team: $leaders ledare', '$team: $leaders leaders');
}
