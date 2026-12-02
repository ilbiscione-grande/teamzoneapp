/// Lists exported as files: CSV that Excel opens in Swedish, and a plain
/// PDF table for printing or a board meeting. Used by Kontrakt and
/// Reseersättning (product owner, 2026-12-02).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Semicolons, CRLF and a BOM, so that Excel opens it with å, ä and ö.
String csvDocument(List<List<Object?>> rows) {
  String cell(Object? value) {
    final text = '${value ?? ''}';
    return text.contains(RegExp('[;"\r\n]'))
        ? '"${text.replaceAll('"', '""')}"'
        : text;
  }

  return '﻿${rows.map((row) => row.map(cell).join(';')).join('\r\n')}\r\n';
}

/// "1234,50": a decimal number for Swedish Excel.
String csvDecimal(num value, [int digits = 2]) =>
    value.toStringAsFixed(digits).replaceAll('.', ',');

/// The PDF's built-in fonts cover Latin-1; other characters are replaced.
String pdfLatin1(String text) => text
    .replaceAll(RegExp('[–—−]'), '-')
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll('…', '...')
    .replaceAll('•', '-')
    .replaceAll(' ', ' ')
    .replaceAll(RegExp('[^\\x00-\\xff]'), '?');

/// A landscape A4 table with a title, a line under it, the rows and an
/// optional sum row in bold.
Future<Uint8List> buildTablePdf({
  required String title,
  required String subtitle,
  required List<String> headers,
  required List<List<String>> rows,
  List<String>? sums,
  Map<int, pw.Alignment> alignments = const {},
}) async {
  final doc = pw.Document(title: pdfLatin1(title), creator: 'TeamZone');
  final cellStyle = const pw.TextStyle(fontSize: 8);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(32),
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
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: [for (final h in headers) pdfLatin1(h)],
          data: [
            for (final row in rows) [for (final c in row) pdfLatin1(c)],
            if (sums != null) [for (final c in sums) pdfLatin1(c)],
          ],
          headerStyle: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
          ),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellStyle: cellStyle,
          cellAlignments: alignments,
          headerAlignments: alignments,
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 3,
          ),
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(
              color: PdfColors.grey300,
              width: 0.5,
            ),
            bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.5),
          ),
          rowDecoration: null,
        ),
      ],
    ),
  );
  return doc.save();
}

/// Saves an exported file; tests replace it. True when saved.
Future<bool> Function(String fileName, Uint8List bytes) saveExportFile =
    (fileName, bytes) async {
      final extension = fileName.split('.').last;
      final path = await FilePicker.platform.saveFile(
        dialogTitle: fileName,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [extension],
        bytes: bytes,
      );
      return path != null;
    };

/// CSV text as bytes for [saveExportFile].
Uint8List csvBytes(String csv) => Uint8List.fromList(utf8.encode(csv));

/// "kontrakt-2026-12-02.csv".
String exportFileName(String stem, String extension, [DateTime? day]) {
  final d = day ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '$stem-${d.year}-${two(d.month)}-${two(d.day)}.$extension';
}

/// Asks for the format: 'csv', 'pdf' or null when cancelled. [count] is how
/// many rows the export holds.
Future<String?> askExportFormat(
  BuildContext context, {
  required bool swedish,
  required String what,
  required int count,
}) {
  final sv = swedish;
  return showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(sv ? 'Exportera $what' : 'Export $what'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            sv
                ? '$count ${count == 1 ? 'rad' : 'rader'}, som listan visar nu.'
                : '$count ${count == 1 ? 'row' : 'rows'}, as the list shows now.',
          ),
        ),
        SimpleDialogOption(
          key: const Key('export-csv'),
          onPressed: () => Navigator.pop(context, 'csv'),
          child: ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: Text(sv ? 'Kalkylark (CSV)' : 'Spreadsheet (CSV)'),
            subtitle: Text(sv ? 'Öppnas i Excel' : 'Opens in Excel'),
          ),
        ),
        SimpleDialogOption(
          key: const Key('export-pdf'),
          onPressed: () => Navigator.pop(context, 'pdf'),
          child: ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF'),
            subtitle: Text(
              sv ? 'För utskrift och möten' : 'To print or for meetings',
            ),
          ),
        ),
      ],
    ),
  );
}
