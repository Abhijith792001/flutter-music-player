import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';

/// Synchronized heart icon button with a subtle scale-pop animation on like.
class HeartButton extends ConsumerStatefulWidget {
  const HeartButton({
    super.key,
    required this.track,
    this.size = 22,
  });

  final Track track;
  final double size;

  @override
  ConsumerState<HeartButton> createState() => _HeartButtonState();
}

class _HeartButtonState extends ConsumerState<HeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.32)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.32, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    final liked =
        await ref.read(likedSongsProvider.notifier).toggleLike(widget.track);
    if (liked && mounted) {
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLiked = ref.watch(isTrackLikedProvider(widget.track.id));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: ScaleTransition(
          scale: _scale,
          child: Icon(
            isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: isLiked ? AppColors.accentGreen : AppColors.textPrimary,
            size: widget.size,
          ),
        ),
      ),
    );
  }
}
