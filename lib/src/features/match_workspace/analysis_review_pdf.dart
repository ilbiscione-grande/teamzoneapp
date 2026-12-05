/// The tactical review as an A4 page to print or hand out (step 3b): the
/// same sections as Efteranalys shows, portrait, with the PDF's built-in
/// fonts (Latin-1, as the other exports).
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review.dart';

/// [title] e.g. "P2012 – Testmatch 2–1", [subtitle] the date and what the
/// page is.
Future<Uint8List> tacticalReviewPdf({
  required String title,
  required String subtitle,
  required List<ReviewSection> sections,
  required String emptyText,
}) async {
  final doc = pw.Document(title: pdfLatin1(title), creator: 'TeamZone');
  const small = pw.TextStyle(fontSize: 9);
  final heading = pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
      build: (context) => [
        pw.Text(
          pdfLatin1(title),
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          pdfLatin1(subtitle),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.Divider(color: PdfColors.grey400, thickness: 0.5),
        if (sections.isEmpty) pw.Text(pdfLatin1(emptyText), style: small),
        for (final section in sections) ...[
          pw.SizedBox(height: 10),
          pw.Text(pdfLatin1(section.title), style: heading),
          pw.SizedBox(height: 4),
          if (section.rows.isNotEmpty)
            pw.TableHelper.fromTextArray(
              headers: [for (final h in section.headers) pdfLatin1(h)],
              data: [
                for (final row in section.rows)
                  [for (final cell in row) pdfLatin1(cell)],
              ],
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 2,
              ),
              border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
                bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.5),
              ),
            ),
          for (final line in section.lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: pw.Text(pdfLatin1(line), style: small),
            ),
        ],
      ],
    ),
  );
  return doc.save();
}
