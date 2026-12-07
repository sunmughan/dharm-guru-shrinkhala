import 'package:flutter/material.dart';

import '../core/theme/design_tokens.dart';
import '../services/sound_service.dart';

bool _isTestBinding() =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

/// Smooth staggered entrance motion (fade + gentle slide-up + subtle scale).
/// Renders immediately in widget tests so no pending timers are left behind.
class SacredEntrance extends StatefulWidget {
  const SacredEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 18.0,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<SacredEntrance> createState() => _SacredEntranceState();
}

class _SacredEntranceState extends State<SacredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _opacity;
  Animation<Offset>? _slide;
  Animation<double>? _scale;

  @override
  void initState() {
    super.initState();
    if (_isTestBinding()) return;
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final CurvedAnimation curve = CurvedAnimation(
      parent: _controller!,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100.0),
      end: Offset.zero,
    ).animate(curve);
    _scale = Tween<double>(begin: 0.97, end: 1.0).animate(curve);

    if (widget.delay == Duration.zero) {
      _controller!.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller?.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) return widget.child;
    return FadeTransition(
      opacity: _opacity!,
      child: SlideTransition(
        position: _slide!,
        child: ScaleTransition(
          scale: _scale!,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Tactile spring scale-down on tap, optionally playing a soft temple chime.
class SacredScaleTap extends StatefulWidget {
  const SacredScaleTap({
    super.key,
    required this.child,
    required this.onTap,
    this.playSound = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool playSound;

  @override
  State<SacredScaleTap> createState() => _SacredScaleTapState();
}

class _SacredScaleTapState extends State<SacredScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.playSound) {
                SoundService.instance.playTap();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Subtle breathing golden aura around cosmic hero/brand widgets.
class SacredPulseGlow extends StatefulWidget {
  const SacredPulseGlow({
    super.key,
    required this.child,
    this.glowColor = AppColors.cosmicGold,
  });

  final Widget child;
  final Color glowColor;

  @override
  State<SacredPulseGlow> createState() => _SacredPulseGlowState();
}

class _SacredPulseGlowState extends State<SacredPulseGlow>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (_isTestBinding()) return;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) return widget.child;
    return AnimatedBuilder(
      animation: _controller!,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeInOut.transform(_controller!.value);
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.glowColor.withValues(alpha: 0.18 + 0.18 * t),
                blurRadius: 16 + 12 * t,
                spreadRadius: 1 + 3 * t,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Smooth cosmic page transition (fade + gentle slide + subtle scale-in/out).
class CosmicPageRoute<T> extends PageRouteBuilder<T> {
  CosmicPageRoute({
    required WidgetBuilder builder,
    bool playRevealSound = false,
  }) : super(
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) {
            if (playRevealSound) {
              SoundService.instance.playReveal();
            }
            return builder(context);
          },
          transitionsBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            final CurvedAnimation curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}
