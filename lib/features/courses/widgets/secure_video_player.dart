import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:one_pixel/core/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:one_pixel/core/utils/web_stubs.dart' if (dart.library.html) 'dart:ui_web' as ui_web;

import 'package:one_pixel/core/services/offline_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../services/mux_service.dart';
import 'package:one_pixel/core/utils/url_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/services/local_db_service.dart';
import 'package:one_pixel/core/services/ai_service.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';

// Global set to register web views only once
final Set<String> _registeredWebViews = {};

class SecureVideoPlayer extends StatefulWidget {
  final String videoId;
  final String playbackId;
  final String studentName;
  final String? studentPhone;
  final String? courseTitle;
  final String? videoTitle;

  const SecureVideoPlayer({
    super.key,
    required this.videoId,
    required this.playbackId,
    required this.studentName,
    this.studentPhone,
    this.courseTitle,
    this.videoTitle,
  });

  @override
  State<SecureVideoPlayer> createState() => _SecureVideoPlayerState();
}

class _SecureVideoPlayerState extends State<SecureVideoPlayer>
    with WidgetsBindingObserver, WindowListener {
  bool _isYouTube = false;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  YoutubePlayerController? _youtubeController;
  bool _isLoading = false;
  bool _hasError = false;
  bool _isOffline = false;
  int _retryCount = 0;
  static const int _maxRetries = 3;

  // Forensic Watermarking
  final List<Offset> _watermarkPositions = [Offset.zero, Offset.zero, Offset.zero];
  final List<double> _watermarkRotations = [0, 0, 0];
  Timer? _watermarkTimer;
  final Random _random = Random();
  Size _lastKnownSize = Size.zero;

  // Position saving
  int _lastSavedSeconds = 0;
  bool _askedToResume = false;
  Timer? _positionTimer;

  // Web player
  String? _activeWebViewId;
  late final String _sessionStamp;
  late final String _fingerprint;
  Timer? _heartbeatTimer;
  StreamSubscription<html.Event>? _webKeyListener;
  StreamSubscription<html.Event>? _webContextListener;

  final ValueNotifier<int> _watermarkNotifier = ValueNotifier(0);

  // Security
  bool _screenRecordingDetected = false;
  StreamSubscription<bool>? _recordingSubscription;

  @override
  void initState() {
    super.initState();
    _sessionStamp = DateTime.now().toString().substring(0, 16);
    _fingerprint = (widget.videoId.hashCode.abs() % 10000).toString().padLeft(4, '0') +
                   (widget.studentName.hashCode.abs() % 1000).toString().padLeft(3, '0');
    
    WidgetsBinding.instance.addObserver(this);
    
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      windowManager.addListener(this);
    }
    
    _initializeSecurityAndTimers();
    _initializePlayer();
    
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    }
  }

  void _initializeSecurityAndTimers() {
    _activateAllSecurityLayers();
    _startWatermarkMovement();
    _startHeartbeat();
    _setupWebSecurityListeners();
    _startPositionSavingTimer();
  }

  void _setupWebSecurityListeners() {
    if (kIsWeb) {
      _webContextListener = html.window.onContextMenu.listen((event) => event.preventDefault());
      _webKeyListener = html.window.onKeyDown.listen((event) {
        // [FIX] Cast to dynamic to avoid stub property mismatch on mobile
        final e = event as dynamic;
        if (e.keyCode == 123 || // F12
            (e.ctrlKey && e.shiftKey && e.keyCode == 73) || // Ctrl+Shift+I
            (e.ctrlKey && e.keyCode == 85)) { // Ctrl+U
          event.preventDefault();
        }
      });
    }
  }

  void _startPositionSavingTimer() {
    _positionTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      _savePosition();
    });
  }

  Future<void> _activateAllSecurityLayers() async {
    if (kIsWeb || Platform.isWindows || Platform.isLinux || Platform.isMacOS) return;
    try {
      // Temporarily disabled for troubleshooting the black screen issue
      // await ScreenProtector.preventScreenshotOn();
      // await SecurityService.enableScreenProtection();
      if (Platform.isIOS || Platform.isAndroid) {
        _startRecordingDetection();
      }
    } catch (e) {
      debugPrint('⚠️ SecureVideoPlayer: Security activation error: $e');
    }
  }

  void _startRecordingDetection() {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;
    
    _recordingSubscription = Stream.periodic(const Duration(seconds: 3)).asyncMap((_) => ScreenProtector.isRecording()).listen((isRecording) async {
      if (isRecording && !_screenRecordingDetected) {
        if (mounted) setState(() => _screenRecordingDetected = true);
        _videoController?.pause();
        _youtubeController?.pause();
        _reportSecurityViolation('screen_recording');
      } else if (!isRecording && _screenRecordingDetected) {
        if (mounted) setState(() => _screenRecordingDetected = false);
      }
    });
  }

  Future<void> _reportSecurityViolation(String type) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    await SecurityService.reportViolation(
      type: type,
      userId: uid,
      userName: widget.studentName,
      userEmail: widget.studentPhone,
    );
  }

  Future<void> _deactivateAllSecurityLayers() async {
    if (kIsWeb || Platform.isWindows || Platform.isLinux || Platform.isMacOS) return;
    try {
      await ScreenProtector.preventScreenshotOff();
      await SecurityService.disableScreenProtection();
    } catch (e) {
      debugPrint('⚠️ SecureVideoPlayer: Security deactivation error: $e');
    }
  }

  void _startWatermarkMovement() {
    _watermarkTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _lastKnownSize == Size.zero) return;
      
      final maxX = (_lastKnownSize.width > 300) ? _lastKnownSize.width - 150 : 150.0;
      final maxY = (_lastKnownSize.height > 200) ? _lastKnownSize.height - 100 : 100.0;

      for (int i = 0; i < 3; i++) {
        _watermarkPositions[i] = Offset(20.0 + _random.nextDouble() * maxX, 20.0 + _random.nextDouble() * maxY);
        _watermarkRotations[i] = (_random.nextDouble() - 0.5) * 0.2;
      }
      _watermarkNotifier.value++;
    });
  }

  @override
  void onWindowBlur() {
    _videoController?.pause();
    _youtubeController?.pause();
  }

  void _startHeartbeat() {
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (timer) async {
      if (!mounted) return;
      final isValid = await SecurityService.validateSession();
      if (!isValid && mounted) {
        _videoController?.pause();
        _youtubeController?.pause();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⚠️ تم فتح الجلسة على جهاز آخر - تم إيقاف المشغل')));
      }
    });
  }

  Future<void> _initializePlayer() async {
    if (_isLoading && _retryCount > 0) return; // Prevent re-initialization during retry

    _disposeControllers();
    final pid = widget.playbackId.trim();
    if (pid.isEmpty) {
      _setErrorState('معرف الفيديو فارغ.');
      return;
    }

    if (mounted) setState(() { _isLoading = true; _hasError = false; });

    try {
      String? youtubeId;
      if (pid.contains('youtube.com') || pid.contains('youtu.be')) {
        youtubeId = YoutubePlayer.convertUrlToId(pid);
      }
      if (youtubeId == null && pid.length == 11 && !pid.contains('/')) {
        if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(pid)) youtubeId = pid;
      }

      if (youtubeId != null) {
        _isYouTube = true;
        if (!kIsWeb) {
          _youtubeController = YoutubePlayerController(initialVideoId: youtubeId, flags: const YoutubePlayerFlags(autoPlay: false, mute: false, isLive: false, forceHD: true));
        } else {
          final viewId = 'yt-${youtubeId.hashCode}';
          _registerWebViewOnce(viewId, (int id) => html.IFrameElement()
            ..src = 'https://www.youtube.com/embed/$youtubeId?autoplay=0&rel=0'
            ..style.border = 'none'
            ..style.background = 'black'
            ..setAttribute('allowfullscreen', 'true'));
          _activeWebViewId = viewId;
        }
        _setLoadedState();
        return;
      }

      if (kIsWeb) {
        final isDrive = pid.contains('drive.google.com') || pid.contains('docs.google.com');
        final videoUrl = isDrive ? (UrlHelper.getEmbedDriveUrl(pid) ?? pid) : pid;
        _initializeWebPlayer(videoUrl);
        return;
      }

      if (pid.startsWith('/') || pid.startsWith('file://')) {
        _videoController = VideoPlayerController.file(File(pid.replaceFirst('file://', '')));
        _isOffline = true;
        await _initializeChewie();
        _setLoadedState();
        return;
      }

      final localPath = await OfflineService.getLocalPath('${widget.videoId}.mp4');
      if (localPath != null) {
        _videoController = VideoPlayerController.file(File(localPath));
        _isOffline = true;
        await _initializeChewie();
        _setLoadedState();
        return;
      }

      String videoUrl = UrlHelper.getDirectDriveUrl(pid) ?? pid;
      videoUrl = UrlHelper.getOptimizedCloudinaryUrl(videoUrl);
      videoUrl = _generateSignedUrl(videoUrl); // Crucial for IP protection

      if (videoUrl.startsWith('http')) {
        debugPrint('🎬 SecureVideoPlayer: Loading network URL: $videoUrl');
        _videoController = VideoPlayerController.networkUrl(
          Uri.parse(videoUrl),
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false, allowBackgroundPlayback: false),
        );
      } else {
        // Fallback for Mux if direct URL not found/signed
        final muxUrl = MuxService.getStreamUrl(pid).trim();
        debugPrint('🎬 SecureVideoPlayer: Loading Mux URL: $muxUrl');
        _videoController = VideoPlayerController.networkUrl(
          Uri.parse(muxUrl),
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false, allowBackgroundPlayback: false),
        );
      }
      _isOffline = false;
      await _initializeChewie();
      _setLoadedState();
    } catch (e) {
      debugPrint('SecureVideoPlayer: Initialization error: $e');
      if (_retryCount < _maxRetries) {
        _retryCount++;
        debugPrint('SecureVideoPlayer: Retrying initialization (Attempt $_retryCount)...');
        await Future.delayed(const Duration(seconds: 2)); // Delay before retry
        await _initializePlayer(); // Recursive call for retry
      } else {
        _setErrorState('فشل تحميل الفيديو بعد عدة محاولات. الرجاء التحقق من اتصال الإنترنت أو المحتوى.');
      }
    }
  }

  // Placeholder for signed URL generation. This should ideally interact with a backend.
  // This function is critical for true IP protection.
  String _generateSignedUrl(String baseUrl) {
    // TODO: Implement actual backend call to generate a signed URL with a short expiry.
    // This typically involves sending the baseUrl to your backend server,
    // which then generates a time-limited, signed URL (e.g., AWS S3 pre-signed URL,
    // Cloudflare signed URL, or a custom token-based URL).
    // Example: return 'https://yourbackend.com/sign_video?url=$baseUrl&token=YOUR_GENERATED_TOKEN';
    // For demonstration, returning the base URL. In production, this is a security risk.
    return baseUrl; 
  }

  void _setLoadedState() {
    if (mounted) {
      setState(() {
        _isLoading = false;
        _retryCount = 0; // Reset retry count on successful load
      });
      _resumePlayback();
      _videoController?.addListener(_videoPlayerErrorListener); // Add error listener
    }
  }

  void _videoPlayerErrorListener() {
    if (_videoController != null && _videoController!.value.hasError) {
      debugPrint('VideoPlayerController error: ${_videoController!.value.errorDescription}');
      // Attempt to re-initialize or show a user-friendly error message
      if (!_hasError) { // Prevent showing multiple error messages
        _setErrorState('حدث خطأ أثناء تشغيل الفيديو: ${_videoController!.value.errorDescription}. جاري محاولة إعادة التحميل...');
        // Optionally, attempt to re-initialize after a short delay
        // Future.delayed(const Duration(seconds: 3), () => _initializePlayer());
      }
    }
  }

  void _setErrorState(String message) {
    if (mounted) {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('⚠️ $message')));
    }
  }

  void _registerWebViewOnce(String viewId, html.IFrameElement Function(int) factory) {
    if (_registeredWebViews.contains(viewId)) return;
    _registeredWebViews.add(viewId);
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(viewId, factory);
  }

  void _initializeWebPlayer(String url) {
    final viewId = 'video-${url.hashCode}-${_random.nextInt(999999)}';
    _registerWebViewOnce(viewId, (int id) => html.IFrameElement()
      ..src = url
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.background = 'black'
      ..setAttribute('allowfullscreen', 'true'));
    _activeWebViewId = viewId;
    if (mounted) {
      setState(() { _isYouTube = false; _isLoading = false; });
      _resumePlayback();
    }
  }

  Future<void> _initializeChewie() async {
    try {
      if (_videoController == null) return;
      await _videoController!.initialize();
      if (!mounted) return;

      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        autoPlay: false,
        looping: false,
        aspectRatio: _videoController!.value.aspectRatio,
        deviceOrientationsOnEnterFullScreen: [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
        deviceOrientationsAfterFullScreen: [
          DeviceOrientation.portraitUp,
        ],
        materialProgressColors: ChewieProgressColors(
          playedColor: AppTheme.primaryColor,
          handleColor: AppTheme.primaryColor,
          backgroundColor: Colors.grey,
          bufferedColor: Colors.white70,
        ),
        autoInitialize: true,
        showOptions: false,
        showControls: true,
        allowFullScreen: true,
        // Pre-fetching: Chewie handles some buffering, but for advanced pre-fetching
        // of next videos in a playlist, custom logic would be needed here.
      );
      if (mounted) setState(() { _isLoading = false; });
    } catch (e) {
      debugPrint('SecureVideoPlayer: Chewie initialization error: $e');
      _setErrorState('فشل تهيئة مشغل الفيديو: $e');
    }
  }

  Future<void> _savePosition() async {
    if (_isYouTube || _videoController == null || !_videoController!.value.isInitialized) return;
    final currentPosition = _videoController!.value.position.inSeconds;
    if (currentPosition == _lastSavedSeconds) return;
    await LocalDatabaseService.saveVideoPosition(widget.playbackId, currentPosition);
    _lastSavedSeconds = currentPosition;
  }

  Future<void> _resumePlayback() async {
    if (_askedToResume) return;
    _askedToResume = true;
    final savedPosition = await LocalDatabaseService.getVideoPosition(widget.playbackId);
    if (savedPosition > 0) {
      if (_isYouTube && _youtubeController != null) {
        _youtubeController!.seekTo(Duration(seconds: savedPosition));
      } else if (_videoController != null) {
        _videoController!.seekTo(Duration(seconds: savedPosition));
      }
    }
  }

  void _disposeControllers() {
    _videoController?.removeListener(_videoPlayerErrorListener); // Remove error listener
    _videoController?.dispose();
    _videoController = null;
    _chewieController?.dispose();
    _chewieController = null;
    _youtubeController?.dispose();
    _youtubeController = null;
    _activeWebViewId = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      windowManager.removeListener(this);
    }
    _watermarkTimer?.cancel();
    _positionTimer?.cancel();
    _heartbeatTimer?.cancel();
    _recordingSubscription?.cancel();
    _webKeyListener?.cancel();
    _webContextListener?.cancel();
    _disposeControllers();
    _deactivateAllSecurityLayers();
    _watermarkNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final orientation = MediaQuery.of(context).orientation;
        final bool isLandscape = orientation == Orientation.landscape;
        
        // Ensure we have finite dimensions to avoid AspectRatio crash
        final double maxWidth = constraints.maxWidth.isFinite 
            ? constraints.maxWidth 
            : MediaQuery.of(context).size.width;
        
        // In landscape, take more height to make it "Big"
        final double maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : isLandscape 
                ? MediaQuery.of(context).size.height * 0.9 // 90% of screen in landscape
                : MediaQuery.of(context).size.height * 0.75;

        final safeSize = Size(maxWidth, maxHeight);
        _lastKnownSize = safeSize;

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: maxHeight,
            minHeight: 200,
          ),
          child: Stack(
            children: [
              _buildPlayerContent(safeSize),
              if (!_isLoading && !_hasError) ..._buildWatermarks(safeSize),
              if (_screenRecordingDetected)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.8),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.security_update_warning_rounded, color: Colors.red, size: 80),
                          const SizedBox(height: 20),
                          const Text(
                            'تم اكتشاف تسجيل شاشة! 🛑\nسيتم إيقاف الفيديو لحماية المحتوى.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 10,
                right: 10,
                child: _buildAiSmartButton(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlayerContent(Size parentSize) {
    if (_isLoading) {
      return Container(
        color: const Color(0xFF121212),
        width: parentSize.width,
        height: parentSize.height,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
              SizedBox(height: 16),
              Text('جاري تحضير المحتوى الآمن...', style: TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    if (_hasError) {
      return Container(
        color: const Color(0xFF121212),
        width: parentSize.width,
        height: parentSize.height,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.white24, size: 60),
              const SizedBox(height: 16),
              const Text('عذراً، فشل تحميل الفيديو 🛑', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  _retryCount = 0; // Reset retry count before manual retry
                  _initializePlayer();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة المحاولة'),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              ),
            ],
          ),
        ),
      );
    }

    Widget videoWidget;
    if (_activeWebViewId != null && kIsWeb) {
      videoWidget = HtmlElementView(viewType: _activeWebViewId!);
    } else if (_isYouTube && !kIsWeb) {
      videoWidget = _youtubeController == null
          ? const Center(child: CircularProgressIndicator())
          : YoutubePlayer(controller: _youtubeController!);
    } else if (_chewieController != null) {
      videoWidget = Chewie(controller: _chewieController!);
    } else {
      return const Center(child: CircularProgressIndicator());
    }

    // Responsive logic for video aspect ratio
    final double videoAspectRatio = _videoController?.value.aspectRatio ?? 16 / 9;
    if (_isYouTube) {
      return videoWidget;
    }

    final bool isLandscape = parentSize.width > parentSize.height;

    // الضربة القاضية النهائية لمنع الـ Overflow:
    // إذا كان الفيديو طولياً (Vertical) وفي وضع الـ Landscape، نجبر الحاوية على نسبة عرض أكبر
    // لضمان وجود مساحة كافية لأزرار التحكم دون التأثير على شكل الفيديو نفسه.
    final double displayRatio = isLandscape ? max(videoAspectRatio, 1.2) : videoAspectRatio;

    return Container(
      width: parentSize.width,
      color: Colors.black,
      alignment: Alignment.center,
      child: AspectRatio(
        aspectRatio: displayRatio,
        child: videoWidget,
      ),
    );
  }

  List<Widget> _buildWatermarks(Size parentSize) {
    final String watermarkText = '${widget.studentName} - ${_fingerprint} - ${_sessionStamp}';
    return List.generate(3, (index) {
      return ValueListenableBuilder<int>(
        valueListenable: _watermarkNotifier,
        builder: (context, value, child) {
          return _DynamicWatermark(
            top: _watermarkPositions[index].dy,
            left: _watermarkPositions[index].dx,
            rotation: _watermarkRotations[index],
            text: watermarkText,
          );
        },
      );
    });
  }

  Widget _buildAiSmartButton() {
    return GestureDetector(
      onTap: _showAiActions,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white24),
          boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.2), blurRadius: 10)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 14),
            const SizedBox(width: 6),
            const Text('AI ذكي', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  void _showAiActions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.1), blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('مساعد One Pixel الذكي 🤖', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            _aiActionTile(Icons.summarize_rounded, 'لخص الفيديو', 'استخرج أهم النقاط والمفاهيم سريعاً', 'تلخيص'),
            const SizedBox(height: 12),
            _aiActionTile(Icons.movie_filter_rounded, 'حول الفيديو لريلز', 'تحويل المحتوى لمقاطع قصيرة ذكية', 'تحويل ريلز'),
            const SizedBox(height: 12),
            _aiActionTile(Icons.psychology_rounded, 'اختبر فهمي', 'توليد أسئلة بناءً على ما ورد في الفيديو', 'اختبار'),
          ],
        ),
      ),
    );
  }

  Widget _aiActionTile(IconData icon, String title, String sub, String command) {
    return ListTile(
      onTap: () async {
        Navigator.pop(context);
        _handleAiCommand(command);
      },
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppTheme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: AppTheme.primaryColor),
      ),
      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white24),
    );
  }

  void _handleAiCommand(String command) async {
    PremiumDialogs.showLoadingDialog(context, 'جاري معالجة طلبك بالذكاء الاصطناعي...');
    
    final result = await AiService.analyzeVideo(
      videoId: widget.videoId, 
      command: command,
      courseTitle: widget.courseTitle,
      videoTitle: widget.videoTitle,
      videoUrl: _videoController?.dataSource,
    );
    
    if (mounted) {
      Navigator.pop(context); // Close loading
      showDialog(
        context: context,
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.amberAccent),
                const SizedBox(width: 12),
                const Text('نتائج الذكاء الاصطناعي', style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
            content: SingleChildScrollView(
              child: Text(result, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.6)),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('فهمت')),
            ],
          ),
        ),
      );
    }
  }
}

class _ForensicNoisePainter extends CustomPainter {
  final Random random;
  _ForensicNoisePainter(this.random);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.012);
    for (int i = 0; i < 60; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
        random.nextDouble() * 1.2,
        paint
      );
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _DynamicWatermark extends StatelessWidget {
  final double top, left, rotation;
  final String text;
  const _DynamicWatermark({required this.top, required this.left, required this.rotation, required this.text});
  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: const Duration(seconds: 1),
      curve: Curves.easeInOut,
      top: top,
      left: left,
      child: Transform.rotate(
        angle: rotation,
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_user_outlined, color: Colors.white, size: 12),
                Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white, 
                    fontSize: 9, 
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
