import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';

// Web stubs for conditional imports
import 'package:one_pixel/core/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;

// Security packages
import 'package:screen_protector/screen_protector.dart';
import 'package:one_pixel/core/services/security_service.dart';

// Local project imports
import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/web_pdf_viewer.dart';
import 'package:one_pixel/core/utils/url_helper.dart';

class SecurePdfViewer extends StatefulWidget {
  final String url;
  final String title;
  final String studentName;

  const SecurePdfViewer({
    super.key,
    required this.url,
    required this.title,
    required this.studentName,
  });

  @override
  State<SecurePdfViewer> createState() => _SecurePdfViewerState();
}

class _SecurePdfViewerState extends State<SecurePdfViewer> with WidgetsBindingObserver {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  final PdfViewerController _pdfViewerController = PdfViewerController();
  bool _isLoading = true;
  int _currentPage = 0;
  int _pageCount = 0;
  Timer? _securityTimer; // For web security checks

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activateSecurityLayers();
    _setupWebSecurityListeners();
  }

  Future<void> _activateSecurityLayers() async {
    if (kIsWeb) return; // Web security handled separately
    try {
      await ScreenProtector.preventScreenshotOn();
      await SecurityService.enableScreenProtection();
      // Additional platform-specific security checks can be added here
    } catch (e) {
      debugPrint('⚠️ SecurePdfViewer: Security activation error: $e');
    }
  }

  Future<void> _deactivateSecurityLayers() async {
    if (kIsWeb) return;
    try {
      await ScreenProtector.preventScreenshotOff();
      await SecurityService.disableScreenProtection();
    } catch (e) {
      debugPrint('⚠️ SecurePdfViewer: Security deactivation error: $e');
    }
  }

  void _setupWebSecurityListeners() {
    if (kIsWeb) {
      // Disable right-click context menu
      html.window.onContextMenu.listen((event) => event.preventDefault());
      // Disable common keyboard shortcuts for printing/saving
      html.window.onKeyDown.listen((event) {
        if (event.ctrlKey && (event.keyCode == 80 || event.keyCode == 83)) { // Ctrl+P, Ctrl+S
          event.preventDefault();
        }
      });
      // Periodically check for developer tools opening (basic check)
      _securityTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
        if (html.window.console.debug.toString().contains('function')) {
          // Basic check for dev tools. More robust checks are complex and browser-dependent.
          _showError('تم اكتشاف محاولة فتح أدوات المطور. سيتم إغلاق العارض.');
          // Optionally, close the viewer or log the incident
          Navigator.pop(context);
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deactivateSecurityLayers();
    _securityTimer?.cancel();
    _pdfViewerController.dispose();
    super.dispose();
  }

  // Placeholder for signed URL generation. This is CRITICAL for IP protection.
  String _generateSignedUrl(String baseUrl) {
    // TODO: Implement actual backend call to generate a signed URL with a short expiry.
    // This typically involves sending the baseUrl to your backend server,
    // which then generates a time-limited, signed URL (e.g., AWS S3 pre-signed URL,
    // Cloudflare signed URL, or a custom token-based URL).
    // For demonstration, returning the base URL. In production, this is a security risk.
    return baseUrl;
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      // For web, use a dedicated web viewer that handles its own security and rendering.
      // The `WebPdfViewer` widget should ideally implement its own web-specific security measures.
      return WebPdfViewer(
        url: _generateSignedUrl(widget.url), // Use signed URL for web too
        watermarkText: '${widget.studentName}\nنسخة محمية 🔒',
      );
    }

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(widget.title, style: context.titleMedium),
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.zoom_in_rounded),
            onPressed: () => _pdfViewerController.zoomLevel = 2.0,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios_rounded), // Go to next page
            onPressed: () {
              if (_pdfViewerController.pageNumber < _pageCount) {
                _pdfViewerController.jumpToPage(_pdfViewerController.pageNumber + 1);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded), // Go to previous page
            onPressed: () {
              if (_pdfViewerController.pageNumber > 1) {
                _pdfViewerController.jumpToPage(_pdfViewerController.pageNumber - 1);
              }
            },
          ),
          // Fast Scrolling / Jump to Page
          if (_pageCount > 0)
            IconButton(
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => _showJumpToPageDialog(context),
            ),
        ],
      ),
      body: Stack(
        children: [
          SfPdfViewer.network(
            _generateSignedUrl(UrlHelper.getDirectDriveUrl(widget.url) ?? widget.url), // Use signed URL
            key: _pdfViewerKey,
            controller: _pdfViewerController,
            enableDoubleTapZooming: true,
            enableTextSelection: false, // Disable text selection for security and performance
            canShowPaginationDialog: true, // Allow built-in pagination dialog
            canShowScrollHead: true, // Show scroll head for quick navigation
            pageLayoutMode: PdfPageLayoutMode.continuous, // Continuous scrolling
            onDocumentLoaded: (PdfDocumentLoadedDetails details) {
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _pageCount = _pdfViewerController.pageCount;
                  _currentPage = _pdfViewerController.pageNumber;
                });
                _pdfViewerController.addListener(_updatePageNumber); // Listen for page changes
              }
            },
            onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
              if (mounted) {
                setState(() => _isLoading = false);
                _showError(details.description);
              }
            },
          ),
          
          // Watermark Overlay - Dynamic and harder to remove
          IgnorePointer(
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return CustomPaint(
                    size: constraints.biggest,
                    painter: DynamicPdfWatermarkPainter(
                      text: '${widget.studentName}\nنسخة محمية 🔒',
                      opacity: 0.15,
                      canvasSize: constraints.biggest,
                    ),
                  );
                },
              ),
            ),
          ),

          if (_isLoading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  void _updatePageNumber() {
    if (mounted) {
      setState(() {
        _currentPage = _pdfViewerController.pageNumber;
      });
    }
  }

  void _showJumpToPageDialog(BuildContext context) {
    TextEditingController pageController = TextEditingController(text: _currentPage.toString());
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: pageController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'رقم الصفحة (1 - $_pageCount)',
            border: const OutlineInputBorder(),
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              int? page = int.tryParse(pageController.text);
              if (page != null && page >= 1 && page <= _pageCount) {
                _pdfViewerController.jumpToPage(page);
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('الرجاء إدخال رقم صفحة صحيح.')),
                );
              }
            },
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
  }

  void _showError(String? message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? 'تعذر تحميل ملف PDF. يرجى التحقق من اتصالك بالإنترنت.'),
        backgroundColor: Colors.redAccent,
      ),
    );
  }
}

class DynamicPdfWatermarkPainter extends CustomPainter {
  final String text;
  final double opacity;
  final Size canvasSize;
  final Random _random = Random();

  DynamicPdfWatermarkPainter({
    required this.text,
    this.opacity = 0.1,
    required this.canvasSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final textStyle = TextStyle(
      color: Colors.grey.withOpacity(opacity),
      fontSize: 16,
      fontWeight: FontWeight.bold,
    );

    final textSpan = TextSpan(text: text, style: textStyle);
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: ui.TextDirection.rtl,
    );
    textPainter.layout();

    // Calculate optimal step for watermarks to cover the screen without too much overlap
    final double diagonalLength = sqrt(size.width * size.width + size.height * size.height);
    final double effectiveTextWidth = textPainter.width * 1.5; // Factor for spacing
    final double effectiveTextHeight = textPainter.height * 3; // Factor for spacing

    final int numWatermarksX = (size.width / effectiveTextWidth).ceil();
    final int numWatermarksY = (size.height / effectiveTextHeight).ceil();

    for (int i = 0; i <= numWatermarksY; i++) {
      for (int j = 0; j <= numWatermarksX; j++) {
        canvas.save();

        // Randomize position slightly within a grid cell
        final double x = (j * effectiveTextWidth) + (_random.nextDouble() * effectiveTextWidth * 0.5);
        final double y = (i * effectiveTextHeight) + (_random.nextDouble() * effectiveTextHeight * 0.5);

        canvas.translate(x, y);
        canvas.rotate((_random.nextDouble() - 0.5) * 0.4); // Random tilt between -0.2 and 0.2 radians
        textPainter.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant DynamicPdfWatermarkPainter oldDelegate) {
    // Repaint only if text or opacity changes, or if canvas size changes significantly
    return oldDelegate.text != text ||
           oldDelegate.opacity != opacity ||
           oldDelegate.canvasSize != canvasSize;
  }
}
