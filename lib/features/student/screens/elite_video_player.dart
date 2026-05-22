import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:simple_pip_mode/simple_pip.dart';
import 'package:simple_pip_mode/pip_widget.dart';

import 'package:one_pixel/core/services/offline_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/features/courses/services/mux_service.dart';
import 'package:one_pixel/core/utils/url_helper.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/services/local_db_service.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

class EliteVideoPlayer extends StatefulWidget {
  final String videoId;
  final String playbackId;
  final String studentName;
  final String? studentPhone;
  final VoidCallback? onFullScreenToggle;
  final VoidCallback? onVideoEnd;

  const EliteVideoPlayer({
    super.key,
    required this.videoId,
    required this.playbackId,
    required this.studentName,
    this.studentPhone,
    this.onFullScreenToggle,
    this.onVideoEnd,
  });

  @override
  State<EliteVideoPlayer> createState() => _EliteVideoPlayerState();
}

class _EliteVideoPlayerState extends State<EliteVideoPlayer>
    with WidgetsBindingObserver {
  
  bool _isYouTube = false;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  YoutubePlayerController? _youtubeController;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isOffline = false;
  bool _isPlaying = false;
  bool _showControls = true;
  bool _isFullScreen = false;
  String? _decryptedPath;
  double _playbackSpeed = 1.0;
  
  double _currentPosition = 0;
  double _totalDuration = 0;
  double _bufferedPosition = 0;
  
  final List<Offset> _watermarkPositions = [
    const Offset(50, 50),
    const Offset(120, 120),
    const Offset(180, 180),
    const Offset(240, 240),
  ];
  final List<double> _watermarkRotations = [0, 0, 0, 0];
  Timer? _watermarkTimer;
  Timer? _hideTimer;
  Timer? _positionTimer;
  Timer? _saveTimer;
  final Random _random = Random();
  Size _lastKnownSize = Size.zero;
  String _securityHash = '';
  Timer? _securityHashTimer;
  
  late final String _sessionStamp;
  late final String _fingerprint;
  Timer? _heartbeatTimer;
  final ValueNotifier<int> _watermarkNotifier = ValueNotifier(0);
  
  bool _screenRecordingDetected = false;
  bool _isDragging = false;
  bool _videoEndedHandled = false;
  StreamSubscription? _recordingSubscription;
  
  double get _currentAspectRatio {
    if (_videoController?.value.isInitialized ?? false) {
      return _videoController!.value.aspectRatio;
    }
    return 16 / 9;
  }

  @override
  void initState() {
    super.initState();
    _sessionStamp = DateTime.now().toString().substring(0, 16);
    _fingerprint = (widget.videoId.hashCode.abs() % 10000).toString().padLeft(4, '0') +
        (widget.studentName.hashCode.abs() % 1000).toString().padLeft(3, '0');
    
    WidgetsBinding.instance.addObserver(this);
    
    _activateSecurity();
    _initializePlayer();
    _startWatermarkMovement();
    _startHeartbeat();
    _startPositionUpdates();
    _updateSecurityHash();
    _securityHashTimer = Timer.periodic(const Duration(seconds: 60), (_) => _updateSecurityHash());
    
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    }
    
    _resetControlsTimer();
  }

  void _resetControlsTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (_isPlaying && mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  Future<void> _activateSecurity() async {
    if (kIsWeb) return;
    try {
      if (Platform.isIOS || Platform.isAndroid) {
        await ScreenProtector.preventScreenshotOn();
        await SecurityService.enableScreenProtection();
        _startRecordingDetection();
      }
    } catch (e) {
      debugPrint('Security activation error: $e');
    }
  }

  void _startRecordingDetection() {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;
    
    _recordingSubscription = Stream.periodic(const Duration(seconds: 3))
        .asyncMap((_) => ScreenProtector.isRecording())
        .listen((isRecording) async {
      if (isRecording && !_screenRecordingDetected) {
        if (mounted) setState(() => _screenRecordingDetected = true);
        await _videoController?.pause();
        _youtubeController?.pause();
        _reportViolation('screen_recording');
      } else if (!isRecording && _screenRecordingDetected) {
        if (mounted) setState(() => _screenRecordingDetected = false);
      }
    });
  }

  Future<void> _reportViolation(String type) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    await SecurityService.reportViolation(
      type: type,
      userId: uid,
      userName: widget.studentName,
      userEmail: widget.studentPhone,
    );
  }

  void _startWatermarkMovement() {
    _watermarkTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _lastKnownSize == Size.zero) return;
      
      final maxX = (_lastKnownSize.width > 300) ? _lastKnownSize.width - 150 : 150.0;
      final maxY = (_lastKnownSize.height > 200) ? _lastKnownSize.height - 100 : 100.0;

      for (int i = 0; i < 4; i++) {
        _watermarkPositions[i] = Offset(
          20.0 + _random.nextDouble() * maxX,
          20.0 + _random.nextDouble() * maxY,
        );
        _watermarkRotations[i] = (_random.nextDouble() - 0.5) * 0.2;
      }
      _watermarkNotifier.value++;
    });
  }

  void _updateSecurityHash() {
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final bytes = utf8.encode('${widget.studentName}:$timestamp:${widget.videoId}');
    final hash = sha256.convert(bytes).toString().substring(0, 8).toUpperCase();
    if (mounted) {
      setState(() {
        _securityHash = hash;
      });
    }
  }

  void _startPositionUpdates() {
    _positionTimer?.cancel();
    _positionTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted || _isDragging || _videoController == null || !_videoController!.value.isInitialized) return;
      setState(() {
        _currentPosition = _videoController!.value.position.inSeconds.toDouble();
        _totalDuration = _videoController!.value.duration.inSeconds.toDouble();
        _bufferedPosition = _videoController!.value.buffered.isNotEmpty
            ? _videoController!.value.buffered.last.end.inSeconds.toDouble()
            : 0;
        _isPlaying = _videoController!.value.isPlaying;
      });
    });
    
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(const Duration(seconds: 30), (_) => _savePosition());
  }

  void _startHeartbeat() {
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!mounted) return;
      final isValid = await SecurityService.validateSession();
      if (!isValid && mounted) {
        _videoController?.pause();
        _youtubeController?.pause();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إيقاف المشغل - تم فتح جلسة على جهاز آخر')),
          );
        }
      }
    });
  }

  Future<void> _savePosition() async {
    if (_isYouTube || _videoController == null || !_videoController!.value.isInitialized) return;
    final currentPos = _videoController!.value.position.inSeconds;
    await LocalDatabaseService.saveVideoPosition(widget.playbackId, currentPos);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _videoController?.pause();
      _youtubeController?.pause();
    }
  }

  Future<void> _initializePlayer() async {
    final pid = widget.playbackId.trim();
    if (pid.isEmpty) {
      if (mounted) setState(() { _isLoading = false; _hasError = true; });
      return;
    }

    if (mounted) setState(() { _isLoading = true; _hasError = false; });

    try {
      String? youtubeId;
      if (pid.contains('youtube.com') || pid.contains('youtu.be')) {
        youtubeId = YoutubePlayer.convertUrlToId(pid);
      } else if (pid.length == 11 && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(pid)) {
        youtubeId = pid;
      }

      if (youtubeId != null) {
        _isYouTube = true;
        if (!kIsWeb) {
          _youtubeController = YoutubePlayerController(
            initialVideoId: youtubeId,
            flags: const YoutubePlayerFlags(
              autoPlay: false,
              mute: false,
              isLive: false,
              forceHD: true,
              hideControls: true,
            ),
          );
          _youtubeController!.addListener(_onYouTubeStateChange);
        }
        if (mounted) setState(() { _isLoading = false; });
        return;
      }

      if (pid.startsWith('/') || pid.startsWith('file://')) {
        _videoController = VideoPlayerController.file(File(pid.replaceFirst('file://', '')));
        _isOffline = true;
        await _initializeChewie();
        return;
      }

      final localPath = await OfflineService.getLocalPath('${widget.videoId}.mp4');
      if (localPath != null) {
        _decryptedPath = localPath;
        _videoController = VideoPlayerController.file(File(localPath));
        _isOffline = true;
        await _initializeChewie();
        return;
      }

      String videoUrl = UrlHelper.getDirectDriveUrl(pid) ?? pid;
      videoUrl = UrlHelper.getOptimizedCloudinaryUrl(videoUrl);
      
      if (videoUrl.startsWith('http')) {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
      } else {
        _videoController = VideoPlayerController.networkUrl(
          Uri.parse(MuxService.getStreamUrl(pid).trim()),
        );
      }
      _isOffline = false;
      await _initializeChewie();
      
      final savedPos = await LocalDatabaseService.getVideoPosition(widget.playbackId);
      if (savedPos > 0) {
        _videoController!.seekTo(Duration(seconds: savedPos));
      }
    } catch (e) {
      debugPrint('Player init error: $e');
      if (mounted) setState(() { _isLoading = false; _hasError = true; });
    }
  }

  void _onYouTubeStateChange() {
    if (_youtubeController == null) return;
    final state = _youtubeController!.value.playerState;
    if (state == PlayerState.ended && !_videoEndedHandled) {
      _videoEndedHandled = true;
      widget.onVideoEnd?.call();
    } else if (state == PlayerState.playing) {
      _videoEndedHandled = false;
    }
  }

  Future<void> _initializeChewie() async {
    if (_videoController == null) return;
    
    await _videoController!.initialize();
    if (!mounted) return;

    _chewieController = ChewieController(
      videoPlayerController: _videoController!,
      autoPlay: false,
      looping: false,
      aspectRatio: _currentAspectRatio,
      deviceOrientationsOnEnterFullScreen: const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
      deviceOrientationsAfterFullScreen: const [DeviceOrientation.portraitUp],
      materialProgressColors: ChewieProgressColors(
        playedColor: AppTheme.primaryColor,
        handleColor: AppTheme.primaryColor,
        backgroundColor: Colors.grey,
        bufferedColor: Colors.white54,
      ),
      placeholder: Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      ),
      allowFullScreen: true,
      allowMuting: true,
      showControls: false, 
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0],
    );
    
    _videoController!.addListener(_onVideoUpdate);
    
    if (mounted) setState(() { _isLoading = false; });
  }

  void _onVideoUpdate() {
    if (_videoController == null) return;
    final value = _videoController!.value;
    
    if (value.position >= value.duration && value.duration.inSeconds > 0 && !_videoEndedHandled) {
      _videoEndedHandled = true;
      widget.onVideoEnd?.call();
    } else if (value.isPlaying) {
      _videoEndedHandled = false;
    }
  }

  void _togglePlay() {
    if (_isYouTube) {
      if (_youtubeController!.value.playerState == PlayerState.playing) {
        _youtubeController!.pause();
      } else {
        _youtubeController!.play();
      }
    } else {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
      } else {
        _videoController!.play();
      }
    }
  }

  void _seekRelative(int seconds) {
    _resetControlsTimer();
    if (_isYouTube) {
      final current = _youtubeController!.value.position.inSeconds;
      final duration = _youtubeController!.metadata.duration.inSeconds;
      final target = (current + seconds).clamp(0, duration);
      _youtubeController!.seekTo(Duration(seconds: target));
    } else {
      final current = _videoController!.value.position.inSeconds;
      final duration = _videoController!.value.duration.inSeconds;
      final target = (current + seconds).clamp(0, duration);
      _videoController!.seekTo(Duration(seconds: target));
    }
  }

  void _onSeek(double value) {
    _resetControlsTimer();
    final newPosition = value.round();
    setState(() => _currentPosition = newPosition.toDouble());
    if (_isYouTube) {
      _youtubeController!.seekTo(Duration(seconds: newPosition));
    } else {
      _videoController!.seekTo(Duration(seconds: newPosition));
    }
  }

  String _formatDuration(double seconds) {
    final duration = Duration(seconds: seconds.toInt());
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);
    
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _savePosition(); 
    WidgetsBinding.instance.removeObserver(this);
    
    _videoController?.removeListener(_onVideoUpdate);
    _youtubeController?.removeListener(_onYouTubeStateChange);
    
    _videoController?.dispose();
    _chewieController?.dispose();
    _youtubeController?.dispose();
    _watermarkTimer?.cancel();
    _securityHashTimer?.cancel();
    _heartbeatTimer?.cancel();
    _hideTimer?.cancel();
    _positionTimer?.cancel();
    _saveTimer?.cancel();
    _watermarkNotifier.dispose();
    
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    }
    
    if (_decryptedPath != null) {
      // On mobile we don't have releaseDecryptedFile as files are played directly
    }
    
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return _buildPlayerContent(context);
    }
    return PipWidget(
      pipChild: _buildPipChild(),
      child: _buildPlayerContent(context),
    );
  }

  Widget _buildPipChild() {
    return Container(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: _currentAspectRatio,
          child: _isYouTube && _youtubeController != null
              ? YoutubePlayer(controller: _youtubeController!)
              : (_chewieController != null ? Chewie(controller: _chewieController!) : const SizedBox()),
        ),
      ),
    );
  }

  Widget _buildPlayerContent(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _lastKnownSize = Size(constraints.maxWidth, constraints.maxHeight);
          
          return GestureDetector(
            onTap: () {
              setState(() => _showControls = !_showControls);
              if (_showControls) _resetControlsTimer();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildVideoLayer(),

                if (!_screenRecordingDetected)
                  ValueListenableBuilder<int>(
                    valueListenable: _watermarkNotifier,
                    builder: (context, _, __) => Stack(
                      children: List.generate(4, (index) => _buildWatermark(index)),
                    ),
                  ),
                
                if (_showControls && !_screenRecordingDetected)
                  _buildControlsOverlay(),
                
                if (_screenRecordingDetected)
                  _buildSecurityOverlay(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoLayer() {
    Widget playerWidget;
    
    if (_isLoading) {
      playerWidget = const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    } else if (_hasError) {
      playerWidget = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            const Text('تعذر تشغيل الفيديو', style: TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _initializePlayer,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    } else if (_isYouTube && _youtubeController != null) {
      playerWidget = YoutubePlayer(controller: _youtubeController!);
    } else if (_chewieController != null) {
      playerWidget = Chewie(controller: _chewieController!);
    } else {
      playerWidget = const SizedBox();
    }
    
    return Center(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _currentAspectRatio,
              child: Directionality(
                textDirection: TextDirection.ltr, 
                child: playerWidget,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsOverlay() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
              Colors.transparent,
              Colors.black.withValues(alpha: 0.8),
            ],
            stops: const [0.0, 0.2, 0.8, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTopBar(),
              _buildCenterControls(),
              _buildBottomControls(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.hd, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('HD', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () => _showOptionsSheet(),
          ),
        ],
      ),
    );
  }


  Widget _buildCenterControls() {
    final bool isPlaying = _isYouTube
        ? (_youtubeController?.value.playerState == PlayerState.playing)
        : (_videoController?.value.isPlaying ?? false);
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildControlButton(
          icon: Icons.replay_10_rounded,
          size: 48,
          onTap: () => _seekRelative(-10),
        ),
        
        const SizedBox(width: 24),
        
        GestureDetector(
          onTap: _togglePlay,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 48,
            ),
          ),
        ),
        
        const SizedBox(width: 24),
        
        _buildControlButton(
          icon: Icons.forward_10_rounded,
          size: 48,
          onTap: () => _seekRelative(10),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required double size,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.6),
      ),
    );
  }

  Widget _buildBottomControls() {
    final bufferedProgress = _totalDuration > 0 ? (_bufferedPosition / _totalDuration) : 0.0;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                _formatDuration(_currentPosition),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 6,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                    activeTrackColor: AppTheme.primaryColor,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                    thumbColor: AppTheme.primaryColor,
                    overlayColor: AppTheme.primaryColor.withValues(alpha: 0.2),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Container(
                              margin: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: bufferedProgress.clamp(0.0, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Slider(
                        value: _currentPosition.clamp(0, _totalDuration),
                        min: 0,
                        max: _totalDuration > 0 ? _totalDuration : 1,
                        onChangeStart: (_) {
                          _isDragging = true;
                          _hideTimer?.cancel();
                        },
                        onChangeEnd: (_) {
                          _isDragging = false;
                          _resetControlsTimer();
                        },
                        onChanged: _onSeek,
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                _formatDuration(_totalDuration),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ],
          ),
          
          const SizedBox(height: 8),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: _showSpeedOptions,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.speed, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text('${_playbackSpeed}x', style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ),
              
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.picture_in_picture_alt, color: Colors.white, size: 22),
                    onPressed: () async {
                      if (!kIsWeb && Platform.isAndroid) {
                        final pip = SimplePip();
                        final isAvailable = await SimplePip.isPipAvailable;
                        if (isAvailable) {
                          pip.enterPipMode();
                        }
                      }
                    },
                  ),
                  
                  IconButton(
                    icon: Icon(
                      _isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      color: Colors.white,
                      size: 26,
                    ),
                    onPressed: () async {
                      if (_isYouTube) {
                        _youtubeController?.toggleFullScreenMode();
                        setState(() => _isFullScreen = !_isFullScreen);
                      } else {
                        if (_isFullScreen) {
                          _chewieController?.exitFullScreen();
                        } else {
                          _chewieController?.enterFullScreen();
                        }
                        setState(() => _isFullScreen = !_isFullScreen);
                      }
                      widget.onFullScreenToggle?.call();
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWatermark(int index) {
    final text = index == 3
        ? '${widget.studentName}\n$_sessionStamp\nSEC: $_securityHash'
        : '${widget.studentName}\n$_sessionStamp';
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeInOut,
      top: _watermarkPositions[index].dy,
      right: _isRtl ? null : _watermarkPositions[index].dx,
      left: _isRtl ? _watermarkPositions[index].dx : null,
      child: Transform.rotate(
        angle: _watermarkRotations[index],
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.15,
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  bool get _isRtl => (Directionality.maybeOf(context) ?? ui.TextDirection.ltr) == ui.TextDirection.rtl;

  Widget _buildSecurityOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.95),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.videocam_off_rounded, color: Colors.redAccent, size: 60),
            SizedBox(height: 16),
            Text(
              'تم رصد محاولة تسجيل الشاشة',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'تم إيقاف الفيديو تلقائياً',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  void _showSpeedOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('سرعة التشغيل', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map((speed) {
                return ChoiceChip(
                  label: Text('${speed}x'),
                  selected: _playbackSpeed == speed,
                  onSelected: (selected) {
                    _playbackSpeed = speed;
                    _videoController?.setPlaybackSpeed(speed);
                    Navigator.pop(context);
                    setState(() {});
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.subtitles, color: Colors.white),
              title: const Text('الترجمة', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.white),
              title: const Text('معلومات الفيديو', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.report_outlined, color: Colors.white),
              title: const Text('الإبلاغ عن مشكلة', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}