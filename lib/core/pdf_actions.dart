import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../pdf/pdf_builder.dart';
import 'widgets.dart';

/// Builds a PDF then offers preview/print or share. Shows an error if generation fails.
Future<void> offerPdf(
  BuildContext context,
  Future<Uint8List> Function() build,
  String filename,
) async {
  try {
    final bytes = await build();
    if (!context.mounted) return;
    await showAppSheet<void>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.print_outlined),
            title: const Text('معاينة / طباعة / حفظ'),
            onTap: () async {
              Navigator.pop(ctx);
              await previewPdf(bytes, filename);
            },
          ),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('مشاركة ملف PDF'),
            onTap: () async {
              Navigator.pop(ctx);
              await sharePdf(bytes, '$filename.pdf');
            },
          ),
        ],
      ),
    );
  } catch (_) {
    if (context.mounted) snack(context, 'تعذّر إنشاء ملف PDF.', error: true);
  }
}
