import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class CustomVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String? thumbnailUrl;
  final double width; // opcional
  final double? height; // opcional
  final bool showFullScreenButton;

  const CustomVideoPlayer({
    Key? key,
    required this.videoUrl,
    required this.thumbnailUrl,
    this.width = double.infinity,
    this.height,
    this.showFullScreenButton = true,
  }) : super(key: key);

  @override
  State<CustomVideoPlayer> createState() => _CustomVideoPlayerState();
}

class _CustomVideoPlayerState extends State<CustomVideoPlayer> {
  late VideoPlayerController _controller;
  bool isFullScreen = false;
  bool showControls = false;
  bool isInitialized = false;
  Timer? _hideTimer;
  String? feedbackText;
  bool showThumbnail = true;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            isInitialized = true;
          });
          ///_controller.play();
        }
      });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => showControls = false);
    });
  }

  void _onPointerMove(_) {
    if (!showControls) setState(() => showControls = true);
    _startHideTimer();
  }

  void _showFeedback(String text) {
    setState(() => feedbackText = text);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => feedbackText = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final double targetHeight;
    final double targetWidth;

    if (isFullScreen) {
      targetWidth = screenSize.width;
      targetHeight = screenSize.height;
    } else {
      targetWidth = widget.width;
      targetHeight = widget.height ?? widget.width / (16 / 9);
    }

    return Container(
      clipBehavior: Clip.hardEdge,
      width: targetWidth,
      height: targetHeight,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: isFullScreen ? null : BorderRadius.circular(12),
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: MouseRegion(
          onEnter: (_) {
            setState(() => showControls = true);
            _startHideTimer();
          },
          onHover: _onPointerMove,
          onExit: (_) {
            _hideTimer?.cancel();
            setState(() => showControls = false);
          },
          child: GestureDetector(
            onDoubleTapDown: (details) {
              if (!isInitialized) return;
              final screenWidth = MediaQuery.of(context).size.width;
              if (details.globalPosition.dx < screenWidth / 2) {
                final newPosition = _controller.value.position - const Duration(seconds: 10);
                _controller.seekTo(newPosition > Duration.zero ? newPosition : Duration.zero);
                _showFeedback('-10s');
              } else {
                final maxPosition = _controller.value.duration;
                final newPosition = _controller.value.position + const Duration(seconds: 10);
                _controller.seekTo(newPosition < maxPosition ? newPosition : maxPosition);
                _showFeedback('+10s');
              }
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (showThumbnail && widget.thumbnailUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      widget.thumbnailUrl!,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),

                if (!showThumbnail && isInitialized)
                  FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: _controller.value.size.width,
                      height: _controller.value.size.height,
                      child: VideoPlayer(_controller),
                    ),
                  ),

                if (feedbackText != null)
                  Text(
                    feedbackText!,
                    style: const TextStyle(
                      fontSize: 48,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                if (!isInitialized && !showThumbnail)
                  const Center(child: CircularProgressIndicator(color: Colors.white)),

                if (showThumbnail)
                  IconButton(
                    icon: const Icon(Icons.play_circle_fill, size: 64, color: Colors.white),
                    onPressed: () {
                      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
                        ..initialize().then((_) {
                          if (mounted) {
                            setState(() {
                              isInitialized = true;
                              showThumbnail = false;
                            });
                            _controller.play();
                          }
                        });
                    },
                  ),

                if (!showThumbnail)
                  AnimatedOpacity(
                    opacity: showControls ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: _VideoControls(
                      controller: _controller,
                      isFullScreen: isFullScreen,
                      onClose: () {},
                      onToggleFullScreen: () {
                        setState(() => isFullScreen = !isFullScreen);
                      },
                      showFullScreenButton: widget.showFullScreenButton,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoControls extends StatefulWidget {
  final VideoPlayerController controller;
  final VoidCallback onClose;
  final bool isFullScreen;
  final VoidCallback onToggleFullScreen;
  final bool showFullScreenButton;

  const _VideoControls({
    Key? key,
    required this.controller,
    required this.onClose,
    required this.isFullScreen,
    required this.onToggleFullScreen,
    this.showFullScreenButton = true,
  }) : super(key: key);

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Botón cerrar
        /*Positioned(
          top: 8,
          right: 8,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 30),
            onPressed: widget.onClose,
          ),
        ),*/

        // Play/Pause
        Center(
          child: IconButton(
            icon: Icon(
              widget.controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
              color: Colors.white,
              size: 64,
            ),
            onPressed: () {
              setState(() {
                if (widget.controller.value.isPlaying) {
                  widget.controller.pause();
                } else {
                  widget.controller.play();
                }
              });
            },
          ),
        ),

        // Barra de progreso y botón expandir/restaurar
        Positioned(
          bottom: 10,
          left: 16,
          right: 16,
          child: Column(
            children: [
              VideoProgressIndicator(
                widget.controller,
                allowScrubbing: true,
                colors: VideoProgressColors(
                  playedColor: Colors.orange,
                  backgroundColor: Colors.grey.shade700,
                  bufferedColor: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(widget.controller.value.position),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  Row(
                    children: [
                      Text(
                        _formatDuration(widget.controller.value.duration),
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      const SizedBox(width: 8),
                      if (widget.showFullScreenButton)
                        IconButton(
                          icon: Icon(
                            widget.isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                            color: Colors.white,
                            size: 24,
                          ),
                          onPressed: widget.onToggleFullScreen,
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration position) {
    final twoDigits = (int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(position.inMinutes.remainder(60));
    final seconds = twoDigits(position.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}

