/// Saving documents to user-chosen locations (m54/m58): one SAF call, three
/// honest outcomes — saved, cancelled, failed. The file lands wherever the
/// user picked (Downloads, Drive, an SD card); the app never writes shared
/// storage behind their back and never claims it verified the result (the
/// provider confirmed the write, nothing more).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

enum DocumentExportOutcome { saved, cancelled, failed }

class DocumentExporter {
  const DocumentExporter();

  /// Writes [bytes] through the system save dialog. [suggestedName] must be
  /// a safe basename (the dialog may allow the user to change it).
  Future<DocumentExportOutcome> saveBytes({
    required Uint8List bytes,
    required String suggestedName,
    String dialogTitle = 'Save file',
  }) async {
    try {
      final String? saved = await FilePicker.saveFile(
        dialogTitle: dialogTitle,
        fileName: suggestedName,
        bytes: bytes,
      );
      if (saved == null) return DocumentExportOutcome.cancelled;
      return DocumentExportOutcome.saved;
    } on Object {
      return DocumentExportOutcome.failed;
    }
  }

  /// UTF-8 text (CSV, plain text) through the same dialog. A UTF-8 BOM is
  /// written so Excel opens exported CSV without mangling non-ASCII — the
  /// content itself is still exactly what the caller produced.
  Future<DocumentExportOutcome> saveText({
    required String text,
    required String suggestedName,
    String dialogTitle = 'Save file',
  }) async {
    final BytesBuilder builder = BytesBuilder();
    builder.add(<int>[0xEF, 0xBB, 0xBF]);
    builder.add(utf8.encode(text));
    return saveBytes(
      bytes: builder.takeBytes(),
      suggestedName: suggestedName,
      dialogTitle: dialogTitle,
    );
  }

  /// Builds a CSV document from rows. Values containing separators, quotes
  /// or newlines are quoted per RFC 4180; formulas are neutralised by
  /// prefixing a tick when a cell starts with = + - @ (spreadsheet
  /// injection guard — a report must never execute anything).
  static String buildCsv(List<List<String>> rows) {
    final StringBuffer out = StringBuffer();
    for (int r = 0; r < rows.length; r++) {
      if (r > 0) out.write('\r\n');
      final List<String> row = rows[r];
      for (int c = 0; c < row.length; c++) {
        if (c > 0) out.write(',');
        out.write(_csvCell(row[c]));
      }
    }
    return out.toString();
  }

  static String _csvCell(String raw) {
    String value = raw;
    if (value.isNotEmpty &&
        const <String>{'=', '+', '-', '@'}.contains(value[0])) {
      value = "'$value";
    }
    final bool needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  /// A filesystem-safe suggested file name: the base name with anything a
  /// picker or filesystem dislikes replaced by '-'.
  static String safeFileName(String base, String extension) {
    String stem = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
    stem = stem.replaceAll(RegExp(r'-{2,}'), '-');
    if (stem.length > 60) stem = stem.substring(0, 60);
    if (stem.isEmpty) stem = 'document';
    if (stem.toLowerCase().endsWith('.$extension')) return stem;
    return '$stem.$extension';
  }
}
