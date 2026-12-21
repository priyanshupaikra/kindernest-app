import 'dart:typed_data';
import 'package:flutter/material.dart' show BuildContext, Navigator, MaterialPageRoute, Scaffold, AppBar, Text, Icon, Icons, TextStyle, FontWeight;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ReceiptData {
  const ReceiptData({
    required this.school,
    required this.className,
    required this.student,
    required this.parent,
    required this.amountMinor,
    required this.paidAt,
    required this.mode,
    required this.method,
    required this.receiptNo,
  });
  final String school, className, student, parent, mode, method, receiptNo;
  final num amountMinor;
  final DateTime paidAt;
}

String _rs(num minor) => 'Rs. ${NumberFormat.decimalPattern('en_IN').format((minor / 100).round())}';

const _purple = PdfColor.fromInt(0xFF5B21B6);
const _yellow = PdfColor.fromInt(0xFFFEE8A8);
const _lilac = PdfColor.fromInt(0xFFEDE3FF);
const _ink = PdfColor.fromInt(0xFF2A2150);
const _muted = PdfColor.fromInt(0xFF5B5675);
const _mint = PdfColor.fromInt(0xFF3CC9A0);
const _coral = PdfColor.fromInt(0xFFFF7A59);
const _sun = PdfColor.fromInt(0xFFFFC93C);

Future<Uint8List> buildReceiptPdf(ReceiptData r) async {
  final doc = pw.Document(title: 'Fee Receipt ${r.receiptNo}', author: r.school);
  final modeText = r.mode == 'OFFLINE' ? 'Offline${r.method.isNotEmpty && r.method != 'ONLINE' ? ' (${r.method[0]}${r.method.substring(1).toLowerCase()})' : ''}' : 'Online';

  pw.Widget row(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 9),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k, style: const pw.TextStyle(fontSize: 12, color: _muted)),
          pw.Text(v, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _ink)),
        ]),
      );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Stack(children: [
        // soft decorative blobs
        pw.Positioned(right: -40, top: 150, child: pw.Container(width: 140, height: 140, decoration: const pw.BoxDecoration(color: _lilac, shape: pw.BoxShape.circle))),
        pw.Positioned(left: -50, bottom: 120, child: pw.Container(width: 160, height: 160, decoration: const pw.BoxDecoration(color: _yellow, shape: pw.BoxShape.circle))),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          // header band
          pw.Container(
            height: 170,
            color: _purple,
            padding: const pw.EdgeInsets.fromLTRB(40, 38, 40, 24),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              pw.Row(children: [
                pw.Container(
                  width: 44,
                  height: 44,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(color: _sun, borderRadius: pw.BorderRadius.circular(14)),
                  child: pw.Text(r.school.isEmpty ? 'K' : r.school[0].toUpperCase(), style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: _ink)),
                ),
                pw.SizedBox(width: 14),
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(r.school, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                  pw.Text('LEARN  -  PLAY  -  GROW', style: const pw.TextStyle(fontSize: 8, letterSpacing: 2, color: _lilac)),
                ]),
              ]),
              pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                pw.Text('FEE RECEIPT', style: pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                pw.Text('No. ${r.receiptNo}', style: const pw.TextStyle(fontSize: 11, color: _lilac)),
              ]),
            ]),
          ),
          // colour strip
          pw.Row(children: [
            pw.Expanded(flex: 5, child: pw.Container(height: 8, color: _sun)),
            pw.Expanded(flex: 3, child: pw.Container(height: 8, color: _coral)),
            pw.Expanded(flex: 2, child: pw.Container(height: 8, color: _mint)),
          ]),
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(40, 30, 40, 0),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
              // amount card
              pw.Container(
                padding: const pw.EdgeInsets.all(24),
                decoration: pw.BoxDecoration(color: _yellow, borderRadius: pw.BorderRadius.circular(22)),
                child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                  pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text('Amount paid', style: const pw.TextStyle(fontSize: 12, color: _muted)),
                    pw.SizedBox(height: 4),
                    pw.Text(_rs(r.amountMinor), style: pw.TextStyle(fontSize: 36, fontWeight: pw.FontWeight.bold, color: _ink)),
                  ]),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                    decoration: pw.BoxDecoration(color: _mint, borderRadius: pw.BorderRadius.circular(999)),
                    child: pw.Text('PAID', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 2)),
                  ),
                ]),
              ),
              pw.SizedBox(height: 22),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(22), border: pw.Border.all(color: _lilac, width: 2)),
                child: pw.Column(children: [
                  row('Student', r.student),
                  pw.Divider(color: _lilac, thickness: 1),
                  row('Class', r.className),
                  pw.Divider(color: _lilac, thickness: 1),
                  row('Paid by', r.parent),
                  pw.Divider(color: _lilac, thickness: 1),
                  row('Payment mode', modeText),
                  pw.Divider(color: _lilac, thickness: 1),
                  row('Date', DateFormat('d MMM y, h:mm a').format(r.paidAt)),
                ]),
              ),
              pw.SizedBox(height: 34),
              pw.Center(child: pw.Text('Thank you for your payment!', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _purple))),
              pw.SizedBox(height: 6),
              pw.Center(child: pw.Text('This is a computer-generated receipt and needs no signature.', style: const pw.TextStyle(fontSize: 9, color: _muted))),
            ]),
          ),
        ]),
      ]),
    ),
  );
  return doc.save();
}

/// Opens a full-screen preview; the user can download / share / print from there.
void showReceiptPreview(BuildContext context, ReceiptData r) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => Scaffold(
      appBar: AppBar(title: const Text('Receipt', style: TextStyle(fontWeight: FontWeight.w800))),
      body: PdfPreview(
        build: (_) => buildReceiptPdf(r),
        pdfFileName: 'receipt-${r.receiptNo}.pdf',
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        maxPageWidth: 700,
        actions: [
          PdfPreviewAction(
            icon: const Icon(Icons.download_rounded),
            onPressed: (ctx, build, fmt) async {
              final bytes = await build(fmt);
              await Printing.sharePdf(bytes: bytes, filename: 'receipt-${r.receiptNo}.pdf');
            },
          ),
        ],
      ),
    ),
  ));
}
