import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';

class FullScreenMediaViewer extends StatefulWidget {
  final String mediaUrl;
  final bool isLocalFile;
  final String isVideo; // 'image' or 'video'
  final String title;
  final Duration? initialPosition;
  final double initialSpeed;
  final bool initialMuted;
  final VideoPlayerController? existingController;

  const FullScreenMediaViewer({
    super.key,
    required this.mediaUrl,
    this.isLocalFile = false,
    this.isVideo = 'image',
    this.title = 'Media Preview',
    this.initialPosition,
    this.initialSpeed = 1.0,
    this.initialMuted = false,
    this.existingController,
  });

  static Future<Duration?> show(
    BuildContext context, {
    required String mediaUrl,
    bool isLocalFile = false,
    String isVideo = 'image',
    String title = 'Media Preview',
    Duration? initialPosition,
    double initialSpeed = 1.0,
    bool initialMuted = false,
    VideoPlayerController? existingController,
  }) {
    return Navigator.push<Duration>(
      context,
      PageRouteBuilder<Duration>(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (context, _, _) => FullScreenMediaViewer(
          mediaUrl: mediaUrl,
          isLocalFile: isLocalFile,
          isVideo: isVideo,
          title: title,
          initialPosition: initialPosition,
          initialSpeed: initialSpeed,
          initialMuted: initialMuted,
          existingController: existingController,
        ),
        transitionsBuilder: (context, anim, _, child) {
          return FadeTransition(opacity: anim, child: child);
        },
      ),
    );
  }

  @override
  State<FullScreenMediaViewer> createState() => _FullScreenMediaViewerState();
}

class _FullScreenMediaViewerState extends State<FullScreenMediaViewer>
    with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoError = false;
  bool _isControllerOwned = false;
  late double _playbackSpeed;
  late bool _isMuted;
  bool _showControls = true;
  Timer? _hideControlsTimer;
  bool _isForcedLandscape = false;
  bool _isFitCover = true; // Default to Fit Screen (Fill whole screen)

  bool get _isVid {
    final lower = widget.mediaUrl.toLowerCase();
    return widget.isVideo == 'video' ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.avi');
  }

  bool get _isLocal {
    if (widget.isLocalFile) return true;
    final url = widget.mediaUrl;
    return !url.startsWith('http://') && !url.startsWith('https://');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playbackSpeed = widget.initialSpeed;
    _isMuted = widget.initialMuted;
    
    // Enable auto-rotation in portrait and landscape by default
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    if (widget.existingController != null) {
      _isControllerOwned = false;
      _videoController = widget.existingController;
      _isVideoInitialized = _videoController!.value.isInitialized;
      _videoController!.addListener(_onVideoStateChange);
      if (widget.initialSpeed != 1.0) {
        _videoController!.setPlaybackSpeed(_playbackSpeed);
      }
      _videoController!.setVolume(_isMuted ? 0.0 : 1.0);
      if (widget.initialPosition != null &&
          (widget.initialPosition! - _videoController!.value.position).abs() >
              const Duration(seconds: 1)) {
        _videoController!.seekTo(widget.initialPosition!);
      }
      if (!_videoController!.value.isPlaying) {
        _videoController!.play();
      }
      _startHideControlsTimer();
    } else if (_isVid) {
      _isControllerOwned = true;
      _initVideo();
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    // Maintain continuous video playback during physical orientation/layout changes
    if (_videoController != null && _videoController!.value.isInitialized) {
      if (!_videoController!.value.isPlaying && _isVideoInitialized) {
        _videoController!.play();
      }
    }
  }

  Future<void> _initVideo() async {
    try {
      final cleanPath = widget.mediaUrl.replaceAll('file://', '');
      if (_isLocal) {
        _videoController = VideoPlayerController.file(File(cleanPath));
      } else {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(widget.mediaUrl));
      }

      await _videoController!.initialize();
      if (mounted) {
        if (widget.initialPosition != null && widget.initialPosition! > Duration.zero) {
          await _videoController!.seekTo(widget.initialPosition!);
        }
        await _videoController!.setPlaybackSpeed(_playbackSpeed);
        await _videoController!.setVolume(_isMuted ? 0.0 : 1.0);
        _videoController!.addListener(_onVideoStateChange);

        setState(() {
          _isVideoInitialized = true;
        });
        _videoController!.play();
        _startHideControlsTimer();
      }
    } catch (e) {
      debugPrint("FullScreenMediaViewer video error: $e");
      if (mounted) {
        setState(() {
          _isVideoError = true;
        });
      }
    }
  }

  void _onVideoStateChange() {
    if (mounted) setState(() {});
  }

  void _startHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _videoController != null && _videoController!.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControlsVisibility() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startHideControlsTimer();
    }
  }

  void _toggleFitMode() {
    setState(() {
      _isFitCover = !_isFitCover;
    });
    _startHideControlsTimer();
  }

  void _toggleManualOrientation() {
    final bool wasPlaying = _videoController?.value.isPlaying ?? false;
    setState(() {
      _isForcedLandscape = !_isForcedLandscape;
    });
    if (_isForcedLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    _startHideControlsTimer();

    // Prevent playback pause on orientation switch
    if (wasPlaying && _videoController != null) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted && _videoController != null && !_videoController!.value.isPlaying) {
          _videoController!.play();
        }
      });
    }
  }

  void _closeAndReturn() {
    final pos = _videoController?.value.position;
    Navigator.pop(context, pos);
  }

  void _seekRelative(int seconds) {
    if (_videoController == null || !_videoController!.value.isInitialized) return;
    final currentPos = _videoController!.value.position;
    final newPos = currentPos + Duration(seconds: seconds);
    final clampedPos = newPos < Duration.zero
        ? Duration.zero
        : (newPos > _videoController!.value.duration
            ? _videoController!.value.duration
            : newPos);
    _videoController!.seekTo(clampedPos);
    _startHideControlsTimer();
  }

  void _toggleSpeed() {
    if (_videoController == null) return;
    double newSpeed;
    if (_playbackSpeed == 1.0) {
      newSpeed = 1.25;
    } else if (_playbackSpeed == 1.25) {
      newSpeed = 1.5;
    } else if (_playbackSpeed == 1.5) {
      newSpeed = 2.0;
    } else {
      newSpeed = 1.0;
    }
    setState(() => _playbackSpeed = newSpeed);
    _videoController!.setPlaybackSpeed(newSpeed);
    _startHideControlsTimer();
  }

  void _toggleMute() {
    if (_videoController == null) return;
    setState(() {
      _isMuted = !_isMuted;
      _videoController!.setVolume(_isMuted ? 0.0 : 1.0);
    });
    _startHideControlsTimer();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Lock back to portrait when leaving full screen viewer
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    _hideControlsTimer?.cancel();
    _videoController?.removeListener(_onVideoStateChange);
    if (_isControllerOwned) {
      _videoController?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String cleanPath = widget.mediaUrl.replaceAll('file://', '');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _closeAndReturn();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              // Centered Media Preview with Pinch-to-Zoom
              Center(
                child: _isVid
                    ? _buildVideoContent()
                    : InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.0,
                        child: Hero(
                          tag: 'media_viewer_${widget.mediaUrl}',
                          child: _isLocal
                              ? Image.file(
                                  File(cleanPath),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => _buildErrorWidget(),
                                )
                              : CachedNetworkImage(
                                  imageUrl: widget.mediaUrl,
                                  fit: BoxFit.contain,
                                  placeholder: (_, _) => const Center(
                                    child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                                  ),
                                  errorWidget: (_, _, _) => _buildErrorWidget(),
                                ),
                        ),
                      ),
              ),

              // Top Header Bar
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: AnimatedOpacity(
                  opacity: _showControls ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Title pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isVid ? Icons.videocam_rounded : Icons.image_rounded,
                              color: const Color(0xFF00F0FF),
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 180),
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Actions: Manual Rotate Button + Close Button
                      Row(
                        children: [
                          if (_isVid) ...[
                            GestureDetector(
                              onTap: _toggleManualOrientation,
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _isForcedLandscape
                                      ? const Color(0xFF00F0FF).withValues(alpha: 0.3)
                                      : Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _isForcedLandscape
                                        ? const Color(0xFF00F0FF)
                                        : Colors.white24,
                                  ),
                                ),
                                child: Icon(
                                  Icons.screen_rotation_rounded,
                                  color: _isForcedLandscape
                                      ? const Color(0xFF00F0FF)
                                      : Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],

                          // Close button
                          GestureDetector(
                            onTap: _closeAndReturn,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white24),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoContent() {
    if (_isVideoError) {
      return _buildErrorWidget('Unable to play video file');
    }

    if (!_isVideoInitialized || _videoController == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
      );
    }

    final value = _videoController!.value;
    final positionStr = _formatDuration(value.position);
    final durationStr = _formatDuration(value.duration);

    final Size videoSize = (value.isInitialized && value.size.width > 0 && value.size.height > 0)
        ? value.size
        : const Size(16, 9);

    Widget videoWidget = FittedBox(
      fit: _isFitCover ? BoxFit.cover : BoxFit.contain,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: videoSize.width,
        height: videoSize.height,
        child: VideoPlayer(_videoController!),
      ),
    );

    if (_isFitCover) {
      videoWidget = InteractiveViewer(
        minScale: 1.0,
        maxScale: 3.5,
        child: SizedBox.expand(child: videoWidget),
      );
    } else {
      videoWidget = SizedBox.expand(child: videoWidget);
    }

    return GestureDetector(
      onTap: _toggleControlsVisibility,
      onDoubleTap: _toggleFitMode,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Fitted / Zoomable Full Screen Video View
          videoWidget,

          // Controls Overlay
          AnimatedOpacity(
            opacity: _showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: Container(
              color: Colors.black.withValues(alpha: 0.35),
              child: Stack(
                children: [
                  // Center Player Action Bar: [-10s] [Play/Pause] [+10s]
                  Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // -10s Rewind
                        GestureDetector(
                          onTap: () => _seekRelative(-10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(
                              Icons.replay_10_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(width: 28),

                        // Play/Pause Button
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              if (value.isPlaying) {
                                _videoController!.pause();
                              } else {
                                _videoController!.play();
                              }
                            });
                            _startHideControlsTimer();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.5),
                                  blurRadius: 24,
                                ),
                              ],
                            ),
                            child: Icon(
                              value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.black,
                              size: 42,
                            ),
                          ),
                        ),
                        const SizedBox(width: 28),

                        // +10s Forward
                        GestureDetector(
                          onTap: () => _seekRelative(10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(
                              Icons.forward_10_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom Controls Toolbar: Mute | Timestamps | Fit | Speed
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Mute button & Timestamps
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: _toggleMute,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.5),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: Icon(
                                      _isMuted
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '$positionStr / $durationStr',
                                  style: GoogleFonts.sourceCodePro(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),

                            // Controls Right: Fit Mode Pill + Speed Pill
                            Row(
                              children: [
                                // FIT / FILL Screen Toggle Pill
                                GestureDetector(
                                  onTap: _toggleFitMode,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: _isFitCover
                                            ? const Color(0xFF00F0FF)
                                            : Colors.white24,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          _isFitCover
                                              ? Icons.fullscreen_exit_rounded
                                              : Icons.fullscreen_rounded,
                                          color: const Color(0xFF00F0FF),
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _isFitCover ? 'FILL' : 'FIT',
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // 1x, 1.25x, 1.5x, 2x Speed Toggle Pill
                                GestureDetector(
                                  onTap: _toggleSpeed,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: const Color(0xFF00F0FF), width: 1),
                                    ),
                                    child: Text(
                                      '${_playbackSpeed == 1.0 ? '1' : _playbackSpeed}x SPEED',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF00F0FF),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Video Progress Scrubber Bar
                        VideoProgressIndicator(
                          _videoController!,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: Color(0xFF00F0FF),
                            bufferedColor: Colors.white24,
                            backgroundColor: Colors.white10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget([String message = 'Unable to load media preview']) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.broken_image_rounded, color: Colors.white38, size: 64),
        const SizedBox(height: 12),
        Text(
          message,
          style: GoogleFonts.outfit(color: Colors.white54, fontSize: 14),
        ),
      ],
    );
  }
}

