import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'storage_service.dart';
import 'package:intl/intl.dart' as intl;

class CertificateService {
  final StorageService _storageService = StorageService();
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<String?> generateCertificate({required String studentId, required String courseId}) async {
    try {
      // 1. جلب بيانات الطالب والدورة
      final studentData = await _supabase.from('profiles').select('name').eq('id', studentId).single();
      final courseData = await _supabase.from('courses').select('title').eq('id', courseId).single();
      
      final studentName = studentData['name'] ?? 'طالب متميز';
      final courseName = courseData['title'] ?? 'الدورة التدريبية';
      final date = intl.DateFormat('yyyy/MM/dd').format(DateTime.now());
      final certificateId = 'CERT-${DateTime.now().millisecondsSinceEpoch}';

      // 2. إنشاء مستند PDF
      final pdf = pw.Document();
      
      // تحميل خط عربي يدعم التشكيل والحروف العربية بشكل صحيح
      final arabicFont = await PdfGoogleFonts.notoNaskhArabicBold();
      
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          build: (pw.Context context) {
            return pw.FullPage(
              ignoreMargins: true,
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColor.fromHex('#FFD700'), width: 20),
                ),
                child: pw.Container(
                  margin: const pw.EdgeInsets.all(5),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColor.fromHex('#FFD700'), width: 2),
                  ),
                  child: pw.Stack(
                    alignment: pw.Alignment.center,
                    children: [
                      // خلفية مائية خفيفة للشعار (اختياري)
                      
                      pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text(
                            'شهادة إتمام دورة تدريبية',
                            style: pw.TextStyle(font: arabicFont, fontSize: 40, color: PdfColors.blueGrey900),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.SizedBox(height: 20),
                          pw.Text(
                            'تشهد منصة One Pixel بأن الطالب:',
                            style: pw.TextStyle(font: arabicFont, fontSize: 20),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.SizedBox(height: 15),
                          pw.Text(
                            studentName,
                            style: pw.TextStyle(font: arabicFont, fontSize: 35, color: PdfColors.blue900, fontWeight: pw.FontWeight.bold),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.SizedBox(height: 15),
                          pw.Text(
                            'قد أكمل بنجاح كافة متطلبات الدورة التدريبية بعنوان:',
                            style: pw.TextStyle(font: arabicFont, fontSize: 18),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.SizedBox(height: 10),
                          pw.Text(
                            courseName,
                            style: pw.TextStyle(font: arabicFont, fontSize: 25, color: PdfColors.blueGrey800),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.SizedBox(height: 40),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                            children: [
                              pw.Column(
                                children: [
                                  pw.Text('ختم المنصة', style: pw.TextStyle(font: arabicFont, fontSize: 14)),
                                  pw.SizedBox(height: 40),
                                  pw.Text('One Pixel', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                                ],
                              ),
                              pw.Column(
                                children: [
                                  pw.Text('تاريخ الإصدار', style: pw.TextStyle(font: arabicFont, fontSize: 14)),
                                  pw.SizedBox(height: 10),
                                  pw.Text(date, style: pw.TextStyle(fontSize: 16)),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                      
                      // كود QR للتحقق في الزاوية
                      pw.Positioned(
                        bottom: 40,
                        right: 40,
                        child: pw.Column(
                          children: [
                            pw.Container(
                              width: 60,
                              height: 60,
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: 'https://one-pixel-edu.web.app/verify/$certificateId',
                              ),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text('تحقق من الشهادة', style: pw.TextStyle(font: arabicFont, fontSize: 8)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );

      // 3. تحويل الـ PDF لـ Bytes
      final Uint8List pdfBytes = await pdf.save();

      // 4. رفع الشهادة إلى الاستورج
      final fileName = 'certificate_${studentId}_${courseId}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final path = 'certificates/$fileName';
      
      final downloadUrl = await _storageService.uploadData(pdfBytes, path);

      if (downloadUrl != null) {
        // 5. تسجيل الشهادة في قاعدة البيانات
        await _supabase.from('certificates').insert({
          'student_id': studentId,
          'course_id': courseId,
          'certificate_url': downloadUrl,
          'certificate_id': certificateId,
          'status': 'issued',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        
        return downloadUrl;
      }
      
      return null;
    } catch (e) {
      debugPrint('❌ Error generating certificate: $e');
      return null;
    }
  }
}
