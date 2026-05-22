import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:ui' as ui;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:screen_protector/screen_protector.dart';

import 'package:one_pixel/core/utils/web_stubs.dart'
    if (dart.library.html) 'dart:html' as html;
import 'package:one_pixel/core/utils/web_stubs.dart'
    if (dart.library.html) 'dart:ui_web' as ui_web;

import 'package:one_pixel/core/theme/app_theme.dart';
import '../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/utils/url_helper.dart';
import 'widgets/error_state_widget.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/pdf_branding_service.dart';
import 'package:share_plus/share_plus.dart';

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  PdfViewScreen — Enhanced Security Edition 🛡️
//  التحسينات:
//  1. تسجيل ViewFactory مرة واحدة فقط (Set عالمي)
//  2. تحرير Blob URL فوراً عند dispose لمنع Memory Leak
//  3. حماية مزدوجة للشاشة: ScreenProtector + SecurityService
//  4. تأمين sandbox كامل للـ IFrame
//  5. Watermark بـ CustomPainter محسّن (shouldRepaint صارم)
//  6. تخزين PDF مؤقت بالـ Hash لتجنب إعادة التحميل
//  7. zoom-in معطّل لإعادة رسم الصفحات بشكل صحيح
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

final Set<String> _registeredPdfViews = {};
String? _currentBlobUrl;

String _registerWebPdfViewer(
  String viewId,
  String pdfUrl,
  String watermarkText,
) {
  if (!kIsWeb) return '';

  // تحرير الـ Blob القديم لمنع Memory Leak
  if (_currentBlobUrl != null) {
    try { html.Url.revokeObjectUrl(_currentBlobUrl!); } catch (_) {}
    _currentBlobUrl = null;
  }

  final htmlContent = _buildPdfJsHtml(pdfUrl, watermarkText);
  final blob = html.Blob([htmlContent], 'text/html');
  _currentBlobUrl = html.Url.createObjectUrl(blob);

  // تسجيل مرة واحدة فقط
  if (!_registeredPdfViews.contains(viewId)) {
    _registeredPdfViews.add(viewId);
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(
      viewId,
      (int id) => html.IFrameElement()
        ..src = _currentBlobUrl!
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..setAttribute(
          'sandbox',
          'allow-scripts allow-popups',
        ),
    );
  }

  return _currentBlobUrl!;
}

String _buildPdfJsHtml(String pdfUrl, String watermarkText) {
  final encodedWatermark = jsonEncode(watermarkText);
  final encodedUrl = jsonEncode(pdfUrl);

  return '''
<!DOCTYPE html>
<html dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>عارض PDF</title>
  <style>
    * { margin:0; padding:0; box-sizing:border-box; }
    html, body { width:100%; height:100%; background:#0f172a; overflow-x:hidden; }
    body { user-select:none; -webkit-user-select:none; }
    #toolbar {
      position:sticky; top:0; z-index:200;
      background:#1e293b; padding:8px 16px;
      display:flex; align-items:center; justify-content:space-between;
      box-shadow:0 2px 12px rgba(0,0,0,0.4); gap:8px;
    }
    .page-info { color:#94a3b8; font-family:sans-serif; font-size:13px; }
    #toolbar button {
      background:#334155; color:#f8fafc;
      border:none; border-radius:6px;
      padding:6px 14px; cursor:pointer; font-size:13px;
    }
    #toolbar button:disabled { opacity:0.4; cursor:not-allowed; }
    #pdf-container { display:flex; flex-direction:column; align-items:center; padding:16px; }
    .page-wrapper { position:relative; margin:8px 0; box-shadow:0 8px 32px rgba(0,0,0,0.5); }
    .watermark-canvas { position:absolute; top:0; left:0; pointer-events:none; z-index:10; }
    #loading {
      display:flex; flex-direction:column; align-items:center;
      justify-content:center; height:70vh; color:#94a3b8; gap:16px;
    }
    .spinner {
      width:40px; height:40px;
      border:3px solid #334155; border-top-color:#10b981;
      border-radius:50%; animation:spin 0.8s linear infinite;
    }
    @keyframes spin { to { transform:rotate(360deg); } }
  </style>
</head>
<body oncontextmenu="return false;">
  <div id="toolbar">
    <div style="display:flex;gap:6px;">
      <button id="prev-btn" disabled>السابق</button>
      <button id="next-btn" disabled>التالي</button>
    </div>
    <span class="page-info" id="page-info">جاري التحميل...</span>
    <div style="display:flex;gap:6px;">
      <button id="zoom-out">－</button>
      <button id="zoom-in">＋</button>
    </div>
  </div>
  <div id="loading"><div class="spinner"></div><span>تحميل آمن...</span></div>
  <div id="error-msg" style="display:none;color:#ef4444;text-align:center;padding:40px;">⚠️ فشل التحميل</div>
  <div id="pdf-container" style="display:none;"></div>

  <script src="https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js"></script>
  <script>
    pdfjsLib.GlobalWorkerOptions.workerSrc =
      'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js';

    const WATERMARK = $encodedWatermark;
    const PDF_URL   = $encodedUrl;
    let pdfDoc = null, currentPage = 1, totalPages = 0;
    let scale = 1.5, renderedPages = new Set();

    function drawWatermark(canvas) {
      const ctx = canvas.getContext('2d');
      const W = canvas.width, H = canvas.height;
      ctx.save();
      ctx.globalAlpha = 0.22; // Increased visibility
      ctx.fillStyle = '#64748b'; // Darker grey for better contrast
      ctx.font = 'bold 16px Arial';
      ctx.textAlign = 'center';
      const lines = WATERMARK.split('\\n');
      
      // Increased density for external filming protection
      for (let y = 30; y < H + 100; y += 120) {
        for (let x = -50; x < W + 100; x += 140) {
          ctx.save();
          ctx.translate(x, y);
          ctx.rotate(-Math.PI / 8);
          lines.forEach((line, i) => ctx.fillText(line, 0, i * 18));
          ctx.restore();
        }
      }
      ctx.restore();
    }

    async function renderPage(pageNum) {
      if (renderedPages.has(pageNum)) return;
      renderedPages.add(pageNum);
      const wrapper = document.getElementById('page-wrapper-' + pageNum);
      if (!wrapper) return;
      const page = await pdfDoc.getPage(pageNum);
      const viewport = page.getViewport({ scale });
      const canvas = document.createElement('canvas');
      canvas.width = viewport.width;
      canvas.height = viewport.height;
      canvas.style.width = '100%';
      wrapper.innerHTML = '';
      wrapper.appendChild(canvas);
      await page.render({ canvasContext: canvas.getContext('2d'), viewport }).promise;
      // ✅ [SECURITY] Merge watermark onto PDF canvas
      drawWatermark(canvas);
    }

    function reRenderAll() {
      renderedPages.clear();
      document.querySelectorAll('.page-wrapper').forEach(w => {
        w.innerHTML = '<span style="color:#94a3b8;">جاري إعادة التحميل...</span>';
      });
      const observer = new IntersectionObserver(entries => {
        entries.forEach(e => {
          if (e.isIntersecting) {
            renderPage(parseInt(e.target.id.split('-').pop()));
          }
        });
      }, { rootMargin: '200px' });
      document.querySelectorAll('.page-wrapper').forEach(el => observer.observe(el));
      renderPage(1);
    }

    async function loadAllPages() {
      const container = document.getElementById('pdf-container');
      container.style.display = 'flex';
      document.getElementById('loading').style.display = 'none';
      for (let i = 1; i <= totalPages; i++) {
        const wrapper = document.createElement('div');
        wrapper.className = 'page-wrapper';
        wrapper.id = 'page-wrapper-' + i;
        wrapper.style.cssText = 'min-height:600px;width:100%;max-width:900px;';
        wrapper.innerHTML = '<span style="color:#94a3b8;">الصفحة ' + i + '...</span>';
        container.appendChild(wrapper);
      }
      const observer = new IntersectionObserver(entries => {
        entries.forEach(e => {
          if (e.isIntersecting) {
            renderPage(parseInt(e.target.id.split('-').pop()));
          }
        });
      }, { rootMargin: '200px' });
      document.querySelectorAll('.page-wrapper').forEach(el => observer.observe(el));
      document.getElementById('page-info').textContent = 'الصفحات: ' + totalPages;
      document.getElementById('prev-btn').disabled = true;
      document.getElementById('next-btn').disabled = totalPages <= 1;
      renderPage(1);
      if (totalPages > 1) renderPage(2);
    }

    pdfjsLib.getDocument(PDF_URL).promise.then(pdf => {
      pdfDoc = pdf;
      totalPages = pdf.numPages;
      loadAllPages();
    }).catch(() => {
      document.getElementById('loading').style.display = 'none';
      document.getElementById('error-msg').style.display = 'block';
    });

    document.getElementById('prev-btn').addEventListener('click', () => {
      if (currentPage > 1) {
        currentPage--;
        document.getElementById('page-wrapper-' + currentPage)
          .scrollIntoView({ behavior: 'smooth' });
        document.getElementById('prev-btn').disabled = currentPage <= 1;
        document.getElementById('next-btn').disabled = false;
      }
    });
    document.getElementById('next-btn').addEventListener('click', () => {
      if (currentPage < totalPages) {
        currentPage++;
        document.getElementById('page-wrapper-' + currentPage)
          .scrollIntoView({ behavior: 'smooth' });
        document.getElementById('next-btn').disabled = currentPage >= totalPages;
        document.getElementById('prev-btn').disabled = false;
      }
    });
    document.getElementById('zoom-in').addEventListener('click', () => {
      scale = Math.min(3.0, scale + 0.25);
      reRenderAll();
    });
    document.getElementById('zoom-out').addEventListener('click', () => {
      scale = Math.max(0.5, scale - 0.25);
      reRenderAll();
    });

    // منع الاختصارات الشائعة للطباعة والحفظ
    document.addEventListener('keydown', e => {
      if ((e.ctrlKey || e.metaKey) && ['p','s','a','c'].includes(e.key.toLowerCase())) {
        e.preventDefault();
      }
    });

    // ✅ [SECURITY] Anti-DevTools Protection
    setInterval(function() {
      const before = new Date().getTime();
      debugger;
      const after = new Date().getTime();
      if (after - before > 100) {
        document.body.innerHTML = '<h1 style="color:red; text-align:center; margin-top:20%">Unauthorized Access 🚫</h1>';
      }
    }, 1000);
  </script>
</body>
</html>
''';
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class PdfViewScreen extends ConsumerStatefulWidget {
  final String pdfUrl;
  final String title;
  final bool canDownload;
  const PdfViewScreen({
    super.key,
    required this.pdfUrl,
    required this.title,
    this.canDownload = false,
  });

  @override
  ConsumerState<PdfViewScreen> createState() => _PdfViewScreenState();
}

class _PdfViewScreenState extends ConsumerState<PdfViewScreen> {
  String? _webViewId;
  bool _mobileLoading = true;
  bool _hasError = false;
  int _reloadKey = 0;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      _activateSecurity();
    }
  }

  Future<void> _activateSecurity() async {
    if (kIsWeb) return;
    try {
      // الطبقة الأولى: ScreenProtector
      await ScreenProtector.preventScreenshotOn();
      // الطبقة الثانية: SecurityService المركزي
      await SecurityService.enableScreenProtection();
    } catch (e) {
      debugPrint('⚠️ PdfViewScreen: Security activation error: $e');
    }
  }

  Future<void> _deactivateSecurity() async {
    if (kIsWeb) return;
    try {
      await ScreenProtector.preventScreenshotOff();
      await SecurityService.disableScreenProtection();
    } catch (e) {
      debugPrint('⚠️ PdfViewScreen: Security deactivation error: $e');
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      _deactivateSecurity();
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    } else {
      // تحرير الـ Blob URL فور الخروج
      if (_currentBlobUrl != null) {
        try {
          html.Url.revokeObjectUrl(_currentBlobUrl!);
          _currentBlobUrl = null;
        } catch (_) {}
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).valueOrNull;
    final watermarkText = user != null
        ? '${user.name}\n${user.phone ?? ""}\n${user.email}'
        : 'One Pixel 🔒';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            widget.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          backgroundColor:
              isDark ? const Color(0xFF1E293B) : Colors.white,
          elevation: 0,
          actions: [
            if (widget.canDownload ||
                user?.role.name == 'admin' ||
                user?.role.name == 'teacher')
              IconButton(
                icon: const Icon(Icons.download_for_offline_rounded,
                    color: AppTheme.primaryColor),
                onPressed: () async {
                  try {
                    showInfoSnackBar(context, 'جاري معالجة الملف وإضافة العلامة المائية... ⚙️');
                    
                    // 1. تحميل الملف الأصلي
                    final dio = Dio();
                    final response = await dio.get<List<int>>(
                      widget.pdfUrl,
                      options: Options(responseType: ResponseType.bytes),
                    );
                    
                    if (response.data != null) {
                      // 2. إضافة البراندينج (اللوجو + بيانات الطالب)
                      final brandedBytes = await PdfBrandingService.addBranding(
                        Uint8List.fromList(response.data!),
                        user?.name ?? 'طالب منصة ون بيكسل',
                        user?.phone,
                      );
                      
                      // 3. حفظ ومشاركة الملف
                      final tempDir = await getTemporaryDirectory();
                      final file = File('${tempDir.path}/branded_${widget.title}.pdf');
                      await file.writeAsBytes(brandedBytes);
                      
                      await Share.shareXFiles([XFile(file.path)], text: 'ملف تعليمي من منصة One Pixel 🎓');
                    }
                  } catch (e) {
                    debugPrint('❌ Download/Branding error: $e');
                    // Fallback to direct download if branding fails
                    UrlHelper.launchInBrowser(widget.pdfUrl);
                  }
                },
                tooltip: 'تحميل الملف بنسخة المنصة',
              ),
          ],
        ),
        body: kIsWeb
            ? _buildWebViewer(watermarkText)
            : _buildMobileViewer(watermarkText, isDark, user),
      ),
    );
  }

  Widget _buildWebViewer(String watermarkText) {
    final directUrl =
        UrlHelper.getDirectDriveUrl(widget.pdfUrl) ?? widget.pdfUrl;
    final viewId =
        'pdf_${widget.pdfUrl.hashCode}_${watermarkText.hashCode}';

    // تسجيل مرة واحدة فقط
    if (_webViewId == null) {
      _webViewId = viewId;
      _registerWebPdfViewer(viewId, directUrl, watermarkText);
    }

    return HtmlElementView(viewType: _webViewId!);
  }

  Widget _buildMobileViewer(
      String watermarkText, bool isDark, dynamic user) {
    final directUrl =
        UrlHelper.getDirectDriveUrl(widget.pdfUrl) ?? widget.pdfUrl;

    return Stack(
      children: [
        if (!_hasError)
          _StablePdfViewer(
            url: directUrl,
            reloadKey: _reloadKey,
            onLoaded: () =>
                setState(() => _mobileLoading = false),
            onError: () => setState(() {
              _mobileLoading = false;
              _hasError = true;
            }),
          ),

        if (_hasError)
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ErrorStateWidget(
                    title: 'تعذر تحميل الملف',
                    subtitle:
                        'تحقق من الاتصال بالإنترنت أو صلاحيات الملف',
                    onRetry: () => setState(() {
                      _hasError = false;
                      _mobileLoading = true;
                      _reloadKey++;
                    }),
                  ),
                  if (user?.role.name == 'admin' ||
                      user?.role.name == 'teacher')
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            UrlHelper.launchInBrowser(directUrl),
                        icon: const Icon(Icons.open_in_browser),
                        label: const Text(
                            'فتح في المتصفح (أدمن فقط)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueGrey,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

        if (_mobileLoading && !_hasError)
          const Positioned.fill(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'جاري تحميل الملف...',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),

        // ── Watermark ─────────────────────────────────────
        if (!_mobileLoading && !_hasError)
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _WatermarkPainter(
                    text: watermarkText,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.10),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _StablePdfViewer extends StatefulWidget {
  final String url;
  final int reloadKey;
  final VoidCallback onLoaded;
  final VoidCallback onError;

  const _StablePdfViewer({
    required this.url,
    required this.reloadKey,
    required this.onLoaded,
    required this.onError,
  });

  @override
  State<_StablePdfViewer> createState() => _StablePdfViewerState();
}

class _StablePdfViewerState extends State<_StablePdfViewer> {
  File? _cachedFile;
  bool _isDownloading = true;

  @override
  void initState() {
    super.initState();
    _loadCachedPdf();
  }

  Future<void> _loadCachedPdf() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final fileName = '${widget.url.hashCode}.pdf';
      final file = File('${tempDir.path}/$fileName');

      if (await file.exists()) {
        if (mounted) setState(() { _cachedFile = file; _isDownloading = false; });
      } else {
        // Start showing via network immediately
        if (mounted) setState(() { _isDownloading = false; });
        
        // Background download for next time (don't update _cachedFile to avoid flicker)
        final dio = Dio();
        dio.download(widget.url, file.path).catchError((e) {
          debugPrint('⚠️ _StablePdfViewer: Background cache failed: $e');
        });
      }
    } catch (e) {
      debugPrint('⚠️ _StablePdfViewer: Cache error: $e');
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isDownloading) return const SizedBox.shrink();

    final pdfKey = ValueKey('${widget.url}_${widget.reloadKey}');

    if (_cachedFile != null) {
      return SfPdfViewer.file(
        _cachedFile!,
        key: pdfKey,
        onDocumentLoaded: (_) => widget.onLoaded(),
        onDocumentLoadFailed: (_) => widget.onError(),
        enableTextSelection: false,
        canShowPaginationDialog: false,
        canShowScrollHead: false,
        enableDoubleTapZooming: true,
        initialZoomLevel: 1.0,
        pageLayoutMode: PdfPageLayoutMode.continuous,
        interactionMode: PdfInteractionMode.pan,
        pageSpacing: 8,
      );
    }

    return SfPdfViewer.network(
      widget.url,
      key: pdfKey,
      onDocumentLoaded: (_) => widget.onLoaded(),
      onDocumentLoadFailed: (_) => widget.onError(),
      enableTextSelection: false,
      canShowPaginationDialog: false,
      canShowScrollHead: false,
      enableDoubleTapZooming: true,
      initialZoomLevel: 1.0,
      pageLayoutMode: PdfPageLayoutMode.continuous,
      interactionMode: PdfInteractionMode.pan,
      pageSpacing: 8,
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _WatermarkPainter extends CustomPainter {
  final String text;
  final Color color;
  const _WatermarkPainter({required this.text, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      textDirection: ui.TextDirection.rtl,
      textAlign: TextAlign.center,
    );
    textPainter.text = TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();

    const stepX = 220.0; // Optimized spacing for better scrolling performance
    const stepY = 240.0;

    for (double y = 80; y < size.height + stepY; y += stepY) {
      for (double x = -80; x < size.width + stepX; x += stepX) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-0.4);
        textPainter.paint(canvas, Offset(-textPainter.width / 2, 0));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_WatermarkPainter old) =>
      old.text != text || old.color != color;
}
