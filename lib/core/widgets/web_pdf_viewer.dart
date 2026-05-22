import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

// Conditional web imports
import '../utils/web_stubs.dart'
    if (dart.library.html) 'dart:html' as html;
import '../utils/web_stubs.dart'
    if (dart.library.html) 'dart:ui_web' as ui_web;

import '../utils/url_helper.dart';

class WebPdfViewer extends StatefulWidget {
  final String url;
  final String watermarkText;
  
  const WebPdfViewer({
    super.key, 
    required this.url,
    this.watermarkText = 'نسخة محمية 🔒',
  });

  @override
  State<WebPdfViewer> createState() => _WebPdfViewerState();
}

class _WebPdfViewerState extends State<WebPdfViewer> {
  String? _webViewId;
  String? _currentBlobUrl;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _registerViewer();
    }
  }

  @override
  void dispose() {
    if (kIsWeb && _currentBlobUrl != null) {
      try {
        html.Url.revokeObjectUrl(_currentBlobUrl!);
      } catch (_) {}
    }
    super.dispose();
  }

  void _registerViewer() {
    final viewId = 'pdf-viewer-${widget.url.hashCode}-${DateTime.now().millisecondsSinceEpoch}';
    _webViewId = viewId;
    
    final directUrl = UrlHelper.getDirectDriveUrl(widget.url) ?? widget.url;
    final htmlContent = _buildPdfJsHtml(directUrl, widget.watermarkText);
    
    final blob = html.Blob([htmlContent], 'text/html');
    _currentBlobUrl = html.Url.createObjectUrl(blob);

    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(
      viewId,
      (int id) => html.IFrameElement()
        ..src = _currentBlobUrl!
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..setAttribute('sandbox', 'allow-scripts allow-popups'),
    );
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
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #0f172a; overflow: hidden; }
    body { user-select: none; -webkit-user-select: none; }
    #pdf-container {
      display: flex;
      flex-direction: column;
      align-items: center;
      padding: 16px;
      height: 100%;
      overflow-y: auto;
    }
    .page-wrapper {
      position: relative;
      margin: 8px 0;
      box-shadow: 0 8px 32px rgba(0,0,0,0.5);
    }
    .watermark-canvas {
      position: absolute;
      top: 0; left: 0;
      pointer-events: none;
      z-index: 10;
    }
  </style>
</head>
<body oncontextmenu="return false;">
  <div id="pdf-container"></div>

  <script src="https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js"></script>
  <script>
    pdfjsLib.GlobalWorkerOptions.workerSrc = 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js';

    const WATERMARK = $encodedWatermark;
    const PDF_URL   = $encodedUrl;

    function drawWatermark(canvas) {
      const ctx = canvas.getContext('2d');
      const W = canvas.width, H = canvas.height;
      ctx.save();
      ctx.globalAlpha = 0.22; // Increased visibility
      ctx.fillStyle = '#64748b'; // Darker for contrast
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

    pdfjsLib.getDocument(PDF_URL).promise.then(async (pdf) => {
      const container = document.getElementById('pdf-container');
      for (let i = 1; i <= pdf.numPages; i++) {
        const page = await pdf.getPage(i);
        const viewport = page.getViewport({ scale: 1.5 });
        
        const wrapper = document.createElement('div');
        wrapper.className = 'page-wrapper';
        
        const canvas = document.createElement('canvas');
        canvas.width = viewport.width; canvas.height = viewport.height;
        canvas.style.width = '100%';
        
        wrapper.appendChild(canvas);
        container.appendChild(wrapper);
        
        await page.render({ canvasContext: canvas.getContext('2d'), viewport }).promise;
        // ✅ [SECURITY] Draw watermark directly on the PDF canvas to prevent DOM manipulation
        drawWatermark(canvas);
      }
    });

    // ✅ [SECURITY] Anti-DevTools Protection
    setInterval(function() {
      const before = new Date().getTime();
      debugger;
      const after = new Date().getTime();
      if (after - before > 100) {
        document.body.innerHTML = '<h1 style="color:red; text-align:center; margin-top:20%">Unauthorized Access / حاول تلعب بعيد 🚫</h1>';
      }
    }, 1000);
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const Center(child: Text('Web Only Widget'));
    return HtmlElementView(viewType: _webViewId!);
  }
}
