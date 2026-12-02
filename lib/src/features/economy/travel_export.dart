/// Reseersättning (product owner, 2026-12-02): the club's claims as a file,
/// for the payment run and the books. The claims the list shows (one
/// state), for all years or one. The CSV has a row per claim and then a row
/// per trip and expense; the PDF has the claims with a sum.
library;

import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/economy/my_travel_page.dart'
    show travelClaimState;
import 'package:teamzone_app/src/features/economy/travel_services.dart';

String _yes(bool value, bool sv) =>
    value ? (sv ? 'ja' : 'yes') : (sv ? 'nej' : 'no');

/// The years the claims' last days fall in, newest first.
List<int> travelClaimYears(List<TravelClaim> claims) => ({
  for (final c in claims) c.lastDay.year,
}.toList()..sort()).reversed.toList();

String travelClaimsCsv(List<TravelClaim> claims, bool sv) {
  String day(DateTime? d) => d == null ? '' : travelDay(d.toLocal());
  final total = claims.fold<double>(0, (sum, c) => sum + c.total);
  return csvDocument([
    sv
        ? const [
            'Namn',
            'Status',
            'Från',
            'Till',
            'Skickad',
            'Utbetald',
            'Resor',
            'Minuter',
            'Km',
            'Kr/mil',
            'Kr/timme',
            'Reseersättning (kr)',
            'Utlägg',
            'Utläggsbelopp (kr)',
            'Totalt (kr)',
          ]
        : const [
            'Name',
            'Status',
            'From',
            'To',
            'Sent',
            'Paid',
            'Trips',
            'Minutes',
            'Km',
            'Kr/mil',
            'Kr/hour',
            'Travel (kr)',
            'Expenses',
            'Expense amount (kr)',
            'Total (kr)',
          ],
    for (final c in claims)
      [
        c.name,
        travelClaimState(c.state, sv),
        travelDay(c.firstDay),
        travelDay(c.lastDay),
        day(c.submittedAt),
        day(c.paidAt),
        c.tripCount,
        c.totalMinutes,
        csvDecimal(c.totalKm, 1),
        c.perMil,
        c.perHour,
        c.amount,
        c.expenseCount,
        csvDecimal(c.expenseAmount),
        csvDecimal(c.total),
      ],
    [
      sv ? 'Summa' : 'Total',
      for (var i = 0; i < 13; i++) null,
      csvDecimal(total),
    ],
    [],
    sv
        ? const [
            'Namn',
            'Datum',
            'Slag',
            'Beskrivning',
            'Minuter',
            'Km',
            'Tur och retur',
            'Belopp (kr)',
            'Kvitto',
          ]
        : const [
            'Name',
            'Date',
            'Kind',
            'Description',
            'Minutes',
            'Km',
            'Round trip',
            'Amount (kr)',
            'Receipt',
          ],
    for (final c in claims) ...[
      for (final t in c.trips)
        [
          c.name,
          travelDay(t.tripOn),
          sv ? 'Resa' : 'Trip',
          [t.purpose, if (t.note.isNotEmpty) t.note].join(' – '),
          t.totalMinutes,
          csvDecimal(t.totalKm, 1),
          _yes(t.roundTrip, sv),
          null,
          null,
        ],
      for (final e in c.expenses)
        [
          c.name,
          travelDay(e.spentOn),
          travelExpenseKind(e.kind, sv),
          [e.description, if (e.note.isNotEmpty) e.note].join(' – '),
          null,
          null,
          null,
          csvDecimal(e.amount),
          _yes(e.receipt != null, sv),
        ],
    ],
  ]);
}

/// [shown] says what the list held: "Utbetalda · 2026".
Future<Uint8List> travelClaimsPdf(
  List<TravelClaim> claims, {
  required String shown,
  required bool sv,
  DateTime? today,
}) {
  final total = claims.fold<double>(0, (sum, c) => sum + c.total);
  final trips = claims.fold<double>(0, (sum, c) => sum + c.amount);
  final expenses = claims.fold<double>(0, (sum, c) => sum + c.expenseAmount);
  String period(TravelClaim c) => c.firstDay == c.lastDay
      ? travelDay(c.firstDay)
      : '${travelDay(c.firstDay)} – ${travelDay(c.lastDay)}';
  return buildTablePdf(
    title: sv ? 'Reseersättningar' : 'Travel claims',
    subtitle: [
      shown,
      sv ? '${claims.length} inskick' : '${claims.length} claims',
      '${sv ? 'Utskrivet' : 'Printed'} ${travelDay(today ?? DateTime.now())}',
    ].join(' · '),
    headers: sv
        ? const [
            'Namn',
            'Period',
            'Status',
            'Resor',
            'Km',
            'Reseersättning',
            'Utlägg',
            'Totalt',
          ]
        : const [
            'Name',
            'Period',
            'Status',
            'Trips',
            'Km',
            'Travel',
            'Expenses',
            'Total',
          ],
    rows: [
      for (final c in claims)
        [
          c.name,
          period(c),
          travelClaimState(c.state, sv),
          '${c.tripCount}',
          c.totalKm.toStringAsFixed(1),
          formatTravelKronor(c.amount.toDouble()),
          formatTravelKronor(c.expenseAmount),
          formatTravelKronor(c.total),
        ],
    ],
    sums: [
      sv ? 'Summa' : 'Total',
      '',
      '',
      '${claims.fold<int>(0, (sum, c) => sum + c.tripCount)}',
      claims.fold<double>(0, (sum, c) => sum + c.totalKm).toStringAsFixed(1),
      formatTravelKronor(trips),
      formatTravelKronor(expenses),
      formatTravelKronor(total),
    ],
    alignments: {
      3: pw.Alignment.centerRight,
      4: pw.Alignment.centerRight,
      5: pw.Alignment.centerRight,
      6: pw.Alignment.centerRight,
      7: pw.Alignment.centerRight,
    },
  );
}
