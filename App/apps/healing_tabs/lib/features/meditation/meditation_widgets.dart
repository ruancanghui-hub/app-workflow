import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/island_press.dart';
import 'meditation_guide.dart';

const _ink = Color(0xFF133642);
const _mist = Color(0xFFF1FBFA);
const meditationSurface = Color(0xFF112F3A);
const meditationTitle = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w500,
  letterSpacing: 2,
  color: Colors.white,
);

Duration motion(BuildContext context, [int ms = 300]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class MeditationScenery extends StatelessWidget {
  const MeditationScenery({
    super.key,
    required this.guide,
    required this.children,
    this.practicing = false,
  });

  final MeditationGuide guide;
  final bool practicing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: meditationSurface,
        body: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: AnimatedSwitcher(
                duration: motion(context, 590),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: Image.asset(
                  guide.image,
                  key: ValueKey(guide),
                  excludeFromSemantics: true,
                  cacheHeight: 1600,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            AnimatedContainer(
              duration: motion(context, 540),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, .22, .4, .65, 1],
                  colors: [
                    const Color(0x90061927),
                    const Color(0x99061927),
                    practicing
                        ? const Color(0x8C061927)
                        : const Color(0x15061927),
                    const Color(0xCD061927),
                    const Color(0xFB071F2D),
                  ],
                ),
              ),
            ),
            SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      return SingleChildScrollView(
                        key: ValueKey(practicing),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: DefaultTextStyle(
                            style: const TextStyle(
                              fontSize: 15,
                              color: Colors.white,
                              height: 1.45,
                              letterSpacing: .55,
                              shadows: [
                                Shadow(color: Colors.black45, blurRadius: 12),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: practicing ? 0 : 1, end: 1),
                              duration: motion(context, 490),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, body) => Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 12 * (1 - value)),
                                  child: body,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: children,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<T?> meditationSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (ctx) => ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        enabled: !MediaQuery.highContrastOf(ctx),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xEE24465A), Color(0xFF0A2131)],
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
              child: Column(
                children: [
                  Container(
                    height: 4,
                    width: 38,
                    decoration: BoxDecoration(
                      color: Colors.white38,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 20),
                  builder(ctx),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class MistGlass extends StatelessWidget {
  const MistGlass({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(30),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      enabled: !MediaQuery.highContrastOf(context),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x34DDF5FF), Color(0x19D6F5FF)],
          ),
        ),
        child: child,
      ),
    ),
  );
}

class MeditationAction extends StatelessWidget {
  const MeditationAction(
    this.title,
    this.onTap, {
    super.key,
    this.icon,
    this.selected,
    this.label,
  });
  final String title;
  final String? label;
  final VoidCallback onTap;
  final bool? selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final primary = selected == null;
    final tint = selected == false ? Colors.white : _ink;
    return IslandPress(
      label: label ?? title,
      selected: selected,
      onTap: onTap,
      child: AnimatedContainer(
        duration: motion(context, 210),
        constraints: BoxConstraints(minHeight: primary ? 56 : 48, minWidth: 48),
        padding: EdgeInsets.symmetric(
          horizontal: primary ? 18 : 4,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: selected == false ? Colors.transparent : _mist,
          borderRadius: BorderRadius.circular(32),
          boxShadow: selected == false
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x227EDCD3),
                    blurRadius: 20,
                    spreadRadius: -2,
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: tint, size: 24),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tint,
                  fontSize: primary ? 17 : 15,
                  fontWeight: FontWeight.w500,
                  shadows: const [],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
