import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class RegistrationDraftService {
  static Future<void> generateAndViewDraft({
    required String groomName,
    required String brideName,
    String? marriageDate,
    String? marriagePlace,
  }) async {
    final pdf = pw.Document();

    // ഫോണ്ട് സപ്പോർട്ട് (ഇംഗ്ലീഷ് / സ്റ്റാൻഡേർഡ് ഫോർമാറ്റിംഗ് സുരക്ഷിതമാക്കാൻ)
    final regularFont = await PdfGoogleFonts.notoSansRegular();
    final boldFont = await PdfGoogleFonts.notoSansBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(
          base: regularFont,
          bold: boldFont,
        ),
        build: (pw.Context context) {
          return [
            // Header
            pw.Center(
              child: pw.Text(
                'FORM NO. I',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text(
                '[See Rule 6(1)]',
                style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Center(
              child: pw.Text(
                'MEMORANDUM FOR REGISTRATION OF MARRIAGE',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 24),

            // Form Basic Details
            _buildField(
              '1. Date of Marriage',
              marriageDate?.isNotEmpty == true
                  ? marriageDate!
                  : '....................................................',
            ),
            _buildField(
              '2. Place of Marriage',
              marriagePlace?.isNotEmpty == true
                  ? marriagePlace!
                  : '....................................................',
            ),

            pw.SizedBox(height: 16),
            pw.Text(
              '3. Details of Parties to the Marriage:',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),

            // Table for Husband and Wife
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              headerStyle: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.2),
                1: const pw.FlexColumnWidth(3.0),
                2: const pw.FlexColumnWidth(3.0),
              },
              data: [
                ['Details', 'Husband (Groom)', 'Wife (Bride)'],
                ['(a) Full Name', groomName, brideName],
                [
                  '(b) Date of Birth / Age',
                  '..............................',
                  '..............................',
                ],
                [
                  '(c) Religion / Community',
                  'Hindu / Kurichiyar',
                  'Hindu / Kurichiyar',
                ],
                [
                  '(d) Marital Status (Unmarried/etc)',
                  'Unmarried',
                  'Unmarried',
                ],
                [
                  '(e) Name of Father',
                  '..............................',
                  '..............................',
                ],
                [
                  '(f) Name of Mother',
                  '..............................',
                  '..............................',
                ],
                [
                  '(g) Permanent Address',
                  '..............................\n..............................',
                  '..............................\n..............................',
                ],
                ['(h) Signature', '\n\n', '\n\n'],
              ],
            ),

            pw.SizedBox(height: 20),
            pw.Text(
              '4. Details of Witnesses:',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),

            // Witnesses Table
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              headerStyle: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              columnWidths: {
                0: const pw.FlexColumnWidth(0.8),
                1: const pw.FlexColumnWidth(4.5),
                2: const pw.FlexColumnWidth(2.0),
              },
              data: [
                ['Sl No.', 'Name and Address of Witness', 'Signature'],
                [
                  '1.',
                  '..........................................................................\n..........................................................................',
                  '\n',
                ],
                [
                  '2.',
                  '..........................................................................\n..........................................................................',
                  '\n',
                ],
              ],
            ),

            pw.SizedBox(height: 36),

            // Footer Signature & Date
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Date: ........................', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Place: .......................', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('......................................................', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Signature of the Local Registrar', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    final Uint8List pdfBytes = await pdf.save();

    // ഫയൽ നെയിമിലെ അനാവശ്യ ചിഹ്നങ്ങൾ ഒഴിവാക്കുന്നു
    final safeGroom = groomName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final safeBride = brideName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: 'Marriage_Registration_Draft_${safeGroom}_$safeBride.pdf',
    );
  }

  static pw.Widget _buildField(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              value,
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}
