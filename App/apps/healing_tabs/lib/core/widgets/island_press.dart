import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../haptics/healing_haptics.dart';

/// Scales the surface inside its hit target. Dragging a list, losing the
/// pointer or leaving the target restores the surface without activating it.
class IslandPress extends StatefulWidget {
  const IslandPress({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
    this.onLongPress,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final VoidCallback? onLongPress;
  final bool? selected;

  @override
  State<IslandPress> createState() => _IslandPressState();
}

class _IslandPressState extends State<IslandPress> {
  int? _pointer;
  bool _cancelled = false;
  bool _highlight = false;
  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _cancelled = false;
    setState(() => _pointer = event.pointer);
  }

  void _release() {
    if (_pointer != null) setState(() => _pointer = null);
  }

  void _cancel() {
    _cancelled = true;
    _release();
  }

  void _hold() {
    if (widget.onLongPress == null) return;
    HealingHaptics.light();
    widget.onLongPress!();
  }

  @override
  void didUpdateWidget(IslandPress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _pointer = null;
      _cancelled = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final pressed = _pointer != null;
    return FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (show) => setState(() => _highlight = show),
      shortcuts: {
        if (widget.onTap != null) ...{
          const SingleActivator(LogicalKeyboardKey.enter):
              const ActivateIntent(),
          const SingleActivator(LogicalKeyboardKey.space):
              const ActivateIntent(),
        },
        if (widget.onLongPress != null)
          const SingleActivator(LogicalKeyboardKey.enter, shift: true):
              const _HoldIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
        _HoldIntent: CallbackAction<_HoldIntent>(
          onInvoke: (_) {
            _hold();
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        enabled: _enabled,
        selected: widget.selected,
        label: widget.label,
        excludeSemantics: widget.label != null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress == null ? null : _hold,
        child: Listener(
          onPointerDown: _enabled ? _down : null,
          onPointerMove: (event) {
            if (_pointer == event.pointer &&
                !(Offset.zero & context.size!).contains(event.localPosition)) {
              _cancel();
            }
          },
          onPointerUp: (event) {
            if (event.pointer == _pointer) _release();
          },
          onPointerCancel: (event) {
            if (event.pointer == _pointer) _cancel();
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.onTap == null
                ? null
                : () {
                    if (!_cancelled) widget.onTap?.call();
                  },
            onTapCancel: _release,
            onLongPress: widget.onLongPress == null
                ? null
                : () {
                    _release();
                    if (!_cancelled) _hold();
                  },
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: _highlight
                    ? Border.all(color: const Color(0xff67bfe6), width: 2)
                    : null,
              ),
              child: AnimatedScale(
                scale: pressed && !reduce ? .963 : 1,
                duration: reduce
                    ? Duration.zero
                    : Duration(milliseconds: pressed ? 90 : 270),
                curve: pressed ? Curves.easeOut : Curves.easeOutBack,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldIntent extends Intent {
  const _HoldIntent();
}
