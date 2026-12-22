import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'models.dart';
import 'pricing.dart';

final _arabic = RegExp(r'[؀-ۿ]');

pw.Widget _t(String s, {pw.TextStyle? style, pw.TextAlign? align}) => pw.Text(
      s,
      style: style,
      textAlign: align,
      textDirection: _arabic.hasMatch(s) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    );

String quoteNumber(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'CRT-${d.year}${two(d.month)}${two(d.day)}-${two(d.hour)}${two(d.minute)}';
}

String designation(BoxSpec s) {
  final parts = <String>[
    '${modelFr[s.model]} - ${fmtNum(s.l)} x ${fmtNum(s.w)} x ${fmtNum(s.h)} cm (dimensions intérieures)',
    'Structure ${boardOf(s.boardKey).fr}, habillage ${coverOf(s.coverKey).fr}',
    if (s.lining) 'Intérieur doublé',
    if (s.model == BoxModel.lidBase || s.model == BoxModel.shoulder) 'Hauteur du couvercle : ${fmtNum(s.lidH)} cm',
    if (s.foamCut != FoamCut.none) '${foamCutFr[s.foamCut]} (épaisseur ${fmtNum(s.foamThk)} cm)',
    if (s.finish != Finish.none) finishFr[s.finish]!,
  ];
  final acc = <String>[
    if (s.magnets > 0) 'fermeture aimantée',
    if (s.hinges > 0) '${s.hinges} charnière(s)',
    if (s.wheels > 0) '${s.wheels} roue(s)',
    if (s.clasps > 0) '${s.clasps} fermoir(s)',
    if (s.handles > 0) '${s.handles} poignée(s)',
    if (s.ribbon > 0) 'ruban de tirage',
  ];
  if (acc.isNotEmpty) parts.add('Accessoires : ${acc.join(', ')}');
  return parts.join('\n');
}

Future<Uint8List> buildQuotePdf({
  required BoxSpec spec,
  required Quote quote,
  required Workshop workshop,
  required String number,
  required DateTime date,
  Uint8List? image,
}) async {
  final fallback = <pw.Font>[];
  try {
    fallback.add(pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf')));
  } catch (_) {}

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      fontFallback: fallback,
    ),
  );

  const accent = PdfColor.fromInt(0xFF1B1E22);
  const copper = PdfColor.fromInt(0xFFC25A1E);
  final unit = quote.unitPrice.roundToDouble();
  String two(int v) => v.toString().padLeft(2, '0');
  final dateStr = '${two(date.day)}/${two(date.month)}/${date.year}';

  pw.Widget cell(String s, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: _t(s,
            align: align,
            style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: bold ? PdfColors.white : PdfColors.black)),
      );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                _t(workshop.name, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                if (workshop.address.isNotEmpty) _t(workshop.address, style: const pw.TextStyle(fontSize: 10)),
                if (workshop.phone.isNotEmpty) _t('Tél : ${workshop.phone}', style: const pw.TextStyle(fontSize: 10)),
              ]),
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                pw.Text('DEVIS',
                    style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: copper)),
                pw.Text('N° $number', style: const pw.TextStyle(fontSize: 10)),
                pw.Text('Date : $dateStr', style: const pw.TextStyle(fontSize: 10)),
                pw.Text('Validité : 15 jours', style: const pw.TextStyle(fontSize: 10)),
              ]),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Client', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
              _t(spec.client.isEmpty ? '-' : spec.client,
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              if (spec.clientPhone.isNotEmpty)
                pw.Text('Tél : ${spec.clientPhone}', style: const pw.TextStyle(fontSize: 10)),
            ]),
          ),
          pw.SizedBox(height: 12),
          if (image != null)
            pw.Center(
              child: pw.Container(
                height: 210,
                child: pw.Image(pw.MemoryImage(image), fit: pw.BoxFit.contain),
              ),
            ),
          if (image != null)
            pw.Center(
              child: pw.Text('Aperçu 3D non contractuel',
                  style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(5.2),
              1: pw.FlexColumnWidth(1),
              2: pw.FlexColumnWidth(1.6),
              3: pw.FlexColumnWidth(1.8),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: accent),
                children: [
                  cell('Désignation', bold: true),
                  cell('Qté', bold: true, align: pw.TextAlign.center),
                  cell('P.U. (DA)', bold: true, align: pw.TextAlign.right),
                  cell('Montant (DA)', bold: true, align: pw.TextAlign.right),
                ],
              ),
              pw.TableRow(children: [
                cell(designation(spec)),
                cell('${quote.qty}', align: pw.TextAlign.center),
                cell(fmtDA(unit), align: pw.TextAlign.right),
                cell(fmtDA(quote.total), align: pw.TextAlign.right),
              ]),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: copper,
              child: pw.Text('TOTAL : ${fmtDA(quote.total)} DA',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Prix en dinars algériens. Délai de fabrication confirmé à la commande. '
            'Un acompte peut être demandé au lancement de la production.',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.Spacer(),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(children: [
              pw.Text('Cachet et signature', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 50),
            ]),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}
