/// Kontrakt (product owner, 2026-12-02): the overview as a file, for the
/// board, the auditors or a meeting. The rows the list shows, with the
/// filter, kind and search applied. Never the contract text or the internal
/// notes.
library;

import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/calendar/referee_services.dart'
    show formatKronor;
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

List<String> _headers(bool sv) => sv
    ? const [
        'Namn',
        'Typ',
        'Lag',
        'Roll',
        'Rubrik',
        'Status',
        'Från',
        'Till',
        'Ersättning (kr)',
        'Period',
        'Förmåner',
        'Signerat',
        'Signerat avtal uppladdat',
        'Minderårig',
        'Vårdnadshavare har skrivit under',
      ]
    : const [
        'Name',
        'Kind',
        'Team',
        'Role',
        'Title',
        'Status',
        'From',
        'To',
        'Pay (kr)',
        'Period',
        'Benefits',
        'Signed',
        'Signed document uploaded',
        'Minor',
        'Guardian signed',
      ];

String _yes(bool? value, bool sv) => switch (value) {
  true => sv ? 'ja' : 'yes',
  false => sv ? 'nej' : 'no',
  null => '',
};

/// One contract's cells; [forPdf] formats amounts and dates for reading.
List<String> _cells(Contract c, bool sv, {required bool forPdf}) => [
  c.name,
  contractKindLabel(c.kind, sv),
  c.teamName ?? '',
  c.roleTitle,
  c.title,
  contractStatusLabel(c.status, sv),
  forPdf ? contractDate(c.startsOn, sv) : contractDay(c.startsOn),
  c.endsOn == null
      ? (sv ? 'tills vidare' : 'open-ended')
      : (forPdf ? contractDate(c.endsOn!, sv) : contractDay(c.endsOn!)),
  c.compensationKr == null
      ? ''
      : (forPdf ? formatKronor(c.compensationKr!) : '${c.compensationKr}'),
  c.compensationPeriod == null
      ? ''
      : contractPeriodLabel(c.compensationPeriod!, sv),
  c.benefits.join(forPdf ? ', ' : '; '),
  c.signedOn == null
      ? ''
      : (forPdf ? contractDate(c.signedOn!, sv) : contractDay(c.signedOn!)),
  c.state == 'draft' ? '' : _yes(c.hasSignedFile, sv),
  _yes(c.minor, sv),
  c.minor == true ? _yes(c.guardianSigned, sv) : '',
];

String contractsCsv(List<Contract> contracts, bool sv) => csvDocument([
  _headers(sv),
  for (final c in contracts) _cells(c, sv, forPdf: false),
]);

/// [shown] says what the list held: "Gällande · Spelare".
Future<Uint8List> contractsPdf(
  List<Contract> contracts, {
  required String club,
  required String shown,
  required bool sv,
  DateTime? today,
}) {
  final headers = _headers(sv);
  // The PDF leaves out the columns that are mostly for the spreadsheet.
  const keep = [0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 12];
  return buildTablePdf(
    title: sv ? 'Kontrakt – $club' : 'Contracts – $club',
    subtitle: [
      shown,
      sv ? '${contracts.length} avtal' : '${contracts.length} contracts',
      '${sv ? 'Utskrivet' : 'Printed'} ${contractDate(today ?? DateTime.now(), sv)}',
    ].where((s) => s.isNotEmpty).join(' · '),
    headers: [for (final i in keep) headers[i]],
    rows: [
      for (final c in contracts)
        (() {
          final cells = _cells(c, sv, forPdf: true);
          return [for (final i in keep) cells[i]];
        })(),
    ],
    alignments: {7: pw.Alignment.centerRight},
  );
}
