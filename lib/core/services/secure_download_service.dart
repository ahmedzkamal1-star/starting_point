import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import '../widgets/premium_dialogs.dart';

/// 🛡️ SecureDownloadService — Watermarking & Anti-Piracy 🛡️
/// يقوم هذا المحرك بتحميل الملفات، إضافة علامة مائية (Logo + Student Name)
/// ومن ثم توفيرها للمشاركة أو الحفظ.
class SecureDownloadService {
  static Future<void> downloadAndWatermarkPdf({
    required BuildContext context,
    required String url,
    required String fileName,
    required String studentName,
    String? studentPhone,
  }) async {
    try {
      PremiumDialogs.showLoadingDialog(context, 'جاري تحضير النسخة الآمنة... 🔐');

      // 1. تحميل الملف
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) throw Exception('فشل تحميل الملف');

      // 2. معالجة الـ PDF
      final PdfDocument document = PdfDocument(inputBytes: response.bodyBytes);
      
      // إعدادات الخط والنص
      final PdfFont font = PdfStandardFont(PdfFontFamily.helvetica, 12);
      final PdfFont smallFont = PdfStandardFont(PdfFontFamily.helvetica, 8);
      
      final String watermarkText = 'One Pixel Platform - Elite Learning\nStudent: $studentName\nPhone: ${studentPhone ?? 'N/A'}\nSecure Copy #OP${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';

      for (int i = 0; i < document.pages.count; i++) {
        final PdfPage page = document.pages[i];
        final Size pageSize = page.getClientSize();

        // إضافة علامة مائية في الخلفية (شفافة)
        page.graphics.save();
        page.graphics.setTransparency(0.15);
        
        // نص مائل في منتصف الصفحة
        page.graphics.translateTransform(pageSize.width / 2, pageSize.height / 2);
        page.graphics.rotateTransform(-45);
        page.graphics.drawString(
          'ONE PIXEL - $studentName',
          PdfStandardFont(PdfFontFamily.helvetica, 40, style: PdfFontStyle.bold),
          bounds: const Rect.fromLTWH(-200, -20, 400, 100),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        page.graphics.restore();

        // إضافة معلومات الطالب في أسفل كل صفحة (أكثر وضوحاً)
        page.graphics.drawString(
          watermarkText,
          smallFont,
          brush: PdfBrushes.darkBlue,
          bounds: Rect.fromLTWH(20, pageSize.height - 40, pageSize.width - 40, 40),
          format: PdfStringFormat(alignment: PdfTextAlignment.left),
        );
      }

      // 3. حفظ الملف المحمي
      final List<int> bytes = await document.save();
      document.dispose();

      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/Secure_$fileName.pdf';
      final file = File(path);
      await file.writeAsBytes(bytes);

      if (context.mounted) {
        Navigator.pop(context); // إغلاق الديالوج
        
        // 4. مشاركة الملف
        await Share.shareXFiles(
          [XFile(path)],
          text: 'إليك نسختك الآمنة من ملف: $fileName 📚',
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        PremiumDialogs.showError(context, 'فشل تحضير الملف: $e');
      }
    }
  }
}
