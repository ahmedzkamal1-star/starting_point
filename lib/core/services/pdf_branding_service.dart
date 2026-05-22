import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfBrandingService {
  /// يضيف علامة مائية (Logo + Student Info) لكل صفحات ملف الـ PDF لضمان الحقوق والبراندينج
  static Future<Uint8List> addBranding(Uint8List pdfBytes, String studentName, String? studentPhone) async {
    try {
      // 1. تحميل المستند الأصلي
      final PdfDocument document = PdfDocument(inputBytes: pdfBytes);
      
      // 2. تحميل صورة اللوجو من الأصول (Assets)
      final ByteData data = await rootBundle.load('assets/images/logo_full.png');
      final Uint8List logoBytes = data.buffer.asUint8List();
      final PdfBitmap logo = PdfBitmap(logoBytes);

      final String headerText = 'Student: $studentName ${studentPhone != null ? "($studentPhone)" : ""}';
      final String footerText = 'ONE PIXEL';

      // 3. المرور على كل صفحات الملف
      for (int i = 0; i < document.pages.count; i++) {
        final PdfPage page = document.pages[i];
        final PdfGraphics graphics = page.graphics;
        final Size pageSize = page.getClientSize();
        
        graphics.save();

        // [BRANDING] 1. اسم الطالب من فوق الحواف (Top Edge)
        graphics.setTransparency(0.7);
        graphics.drawString(
          headerText,
          PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
          brush: PdfBrushes.darkRed,
          bounds: Rect.fromLTWH(0, 15, pageSize.width, 20),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );

        // [BRANDING] 2. اللوجو في المنتصف كعلامة مائية
        graphics.setTransparency(0.15); // شفافية عالية حتى لا يعيق القراءة
        const double logoSize = 180;
        graphics.drawImage(
          logo,
          Rect.fromLTWH((pageSize.width - logoSize) / 2, (pageSize.height - logoSize) / 2, logoSize, logoSize),
        );

        // [BRANDING] 3. عبارة ONE PIXEL في منتصف الصفحة من تحت
        graphics.setTransparency(0.8);
        graphics.drawString(
          footerText,
          PdfStandardFont(PdfFontFamily.helvetica, 16, style: PdfFontStyle.bold),
          brush: PdfBrushes.black,
          bounds: Rect.fromLTWH(0, pageSize.height - 30, pageSize.width, 20),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        
        graphics.restore();
      }

      // 4. حفظ المستند المحدث
      final List<int> bytes = await document.save();
      document.dispose();
      
      return Uint8List.fromList(bytes);
    } catch (e) {
      print('❌ PdfBrandingService Error: $e');
      return pdfBytes;
    }
  }
}
