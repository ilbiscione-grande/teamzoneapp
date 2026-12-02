/// Contract text: labels, the template placeholders, TeamZone's suggested
/// templates and the PDF made from a contract's text.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:teamzone_app/src/features/calendar/referee_services.dart'
    show formatKronor;
import 'package:teamzone_app/src/features/contracts/contract_services.dart';

String contractKindLabel(String kind, bool sv) => switch (kind) {
  'player' => sv ? 'Spelare' : 'Player',
  'leader' => sv ? 'Ledare' : 'Leader',
  _ => sv ? 'Övrigt' : 'Other',
};

String contractStatusLabel(String status, bool sv) => switch (status) {
  'draft' => sv ? 'Utkast' : 'Draft',
  'upcoming' => sv ? 'Kommande' : 'Upcoming',
  'active' => sv ? 'Aktivt' : 'Active',
  'expiring' => sv ? 'Löper ut snart' : 'Expiring soon',
  'ended' => sv ? 'Utgånget' : 'Ended',
  'terminated' => sv ? 'Avslutat' : 'Terminated',
  _ => status,
};

const contractPeriods = ['month', 'year', 'season', 'match', 'once'];

String contractPeriodLabel(String period, bool sv) => switch (period) {
  'once' => sv ? 'engångsbelopp' : 'one-off',
  'match' => sv ? 'per match' : 'per match',
  'month' => sv ? 'per månad' : 'per month',
  'season' => sv ? 'per säsong' : 'per season',
  'year' => sv ? 'per år' : 'per year',
  _ => period,
};

/// "2 000 kr per månad", or null without compensation.
String? contractCompensation(int? kr, String? period, bool sv) =>
    kr == null || period == null
    ? null
    : '${formatKronor(kr)} ${contractPeriodLabel(period, sv)}';

/// The placeholders a template can hold, with what they stand for.
const contractPlaceholders = {
  '{klubb}': 'Klubbens namn',
  '{namn}': 'Personens namn',
  '{roll}': 'Roll, t.ex. Huvudtränare',
  '{lag}': 'Laget',
  '{startdatum}': 'Avtalets första dag',
  '{slutdatum}': 'Avtalets sista dag (eller "tills vidare")',
  '{ersättning}': 'Ersättning, eller "Ingen ersättning utgår."',
  '{villkor}': 'Förmånerna som en punktlista, sedan övriga villkor',
  '{förmåner}': 'Bara förmånerna, som en punktlista',
  '{datum}': 'Dagens datum',
};

/// The template with the contract's facts filled in.
String fillContractTemplate(
  String template, {
  required String club,
  required String name,
  required String role,
  required String team,
  required DateTime startsOn,
  DateTime? endsOn,
  int? compensationKr,
  String? compensationPeriod,
  String terms = '',
  List<String> benefits = const [],
  DateTime? today,
}) {
  final list = [for (final b in benefits) '• $b'].join('\n');
  final conditions = [
    if (list.isNotEmpty) list,
    if (terms.trim().isNotEmpty) terms.trim(),
  ].join('\n\n');
  final values = {
    '{klubb}': club,
    '{namn}': name,
    '{roll}': role,
    '{lag}': team,
    '{startdatum}': contractDay(startsOn),
    '{slutdatum}': endsOn == null ? 'tills vidare' : contractDay(endsOn),
    '{ersättning}':
        contractCompensation(compensationKr, compensationPeriod, true) ??
        'Ingen ersättning utgår.',
    '{villkor}': conditions.isEmpty ? '-' : conditions,
    '{förmåner}': list.isEmpty ? '-' : list,
    '{datum}': contractDay(today ?? DateTime.now()),
  };
  var text = template;
  values.forEach((key, value) => text = text.replaceAll(key, value));
  return text;
}

/// TeamZone's suggested templates, for a club that has none yet. The club
/// reviews them; they are not legal advice.
const suggestedContractTemplates = [
  (
    kind: 'player',
    title: 'Spelaravtal',
    body: '''SPELARAVTAL

Parter
Detta avtal är träffat mellan {klubb} (föreningen) och {namn} (spelaren).

Avtalstid
Avtalet gäller från {startdatum} till {slutdatum}.

Uppdrag
Spelaren representerar föreningen som {roll} i {lag} och deltar i träningar, matcher och föreningens aktiviteter enligt lagets planering.

Ersättning
{ersättning}

Villkor
{villkor}

Allmänt
Spelaren följer föreningens och förbundets stadgar, regler och värdegrund. Under avtalstiden representerar spelaren inte någon annan förening utan föreningens medgivande. Övergångar sker enligt förbundets bestämmelser.

Uppsägning
Vid väsentligt avtalsbrott får endera parten säga upp avtalet i förtid.

Avtalet har upprättats i två exemplar, varav parterna har tagit var sitt.''',
  ),
  (
    kind: 'leader',
    title: 'Ledaravtal',
    body: '''LEDARAVTAL

Parter
Detta avtal är träffat mellan {klubb} (föreningen) och {namn} (ledaren).

Avtalstid
Avtalet gäller från {startdatum} till {slutdatum}.

Uppdrag
Ledaren är {roll} för {lag} och ansvarar för träningar, matcher och lagets verksamhet enligt föreningens riktlinjer och i samråd med föreningens styrelse.

Ersättning
{ersättning}

Villkor
{villkor}

Allmänt
Ledaren följer föreningens och förbundets stadgar, regler och värdegrund, och lämnar utdrag ur belastningsregistret när föreningen begär det.

Uppsägning
Avtalet kan sägas upp av endera parten med en månads uppsägningstid. Vid väsentligt avtalsbrott får avtalet sägas upp med omedelbar verkan.

Avtalet har upprättats i två exemplar, varav parterna har tagit var sitt.''',
  ),
];

/// The PDF fonts cover Latin-1; other characters are replaced.
String _latin1(String text) => text
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll('…', '...')
    .replaceAll(' ', ' ')
    .replaceAll(RegExp('[^\\x00-\\xff]'), '?');

/// The contract's text as a PDF with signature lines.
Future<Uint8List> buildContractPdf({
  required String club,
  required String title,
  required String body,
  required String kind,
}) async {
  final doc = pw.Document(title: _latin1(title), creator: 'TeamZone');
  final paragraphs = _latin1(body).split(RegExp(r'\n\s*\n'));
  final counterpart = switch (kind) {
    'player' => 'Spelaren',
    'leader' => 'Ledaren',
    _ => 'Motparten',
  };
  pw.Widget signature(String label) => pw.Container(
    width: 220,
    margin: const pw.EdgeInsets.only(top: 36),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Divider(thickness: 0.6),
        pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
      ],
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 48),
      header: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          _latin1(club),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Sida ${context.pageNumber} av ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
      build: (context) => [
        for (final paragraph in paragraphs)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 10),
            child: _paragraph(paragraph.trim()),
          ),
        pw.SizedBox(height: 16),
        pw.Text('Ort och datum: ______________________________'),
        pw.Wrap(
          spacing: 24,
          children: [
            signature('För föreningen (namnförtydligande)'),
            signature(counterpart),
            if (kind == 'player')
              signature('Vårdnadshavare (om spelaren är under 18 år)'),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

/// A first line alone in capitals is a heading; a short first line followed
/// by text is a section title.
pw.Widget _paragraph(String text) {
  final lines = text.split('\n');
  final first = lines.first.trim();
  if (lines.length == 1 && first.isNotEmpty && first == first.toUpperCase()) {
    return pw.Text(
      first,
      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
    );
  }
  if (lines.length > 1 && first.length <= 40) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(first, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(lines.skip(1).join('\n')),
      ],
    );
  }
  return pw.Text(text);
}

const _monthNamesSv = [
  'jan',
  'feb',
  'mars',
  'apr',
  'maj',
  'juni',
  'juli',
  'aug',
  'sep',
  'okt',
  'nov',
  'dec',
];
const _monthNamesEn = [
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

/// "30 juni 2027": a contract's dates always with the year.
String contractDate(DateTime day, bool sv) =>
    '${day.day} ${(sv ? _monthNamesSv : _monthNamesEn)[day.month - 1]} ${day.year}';
