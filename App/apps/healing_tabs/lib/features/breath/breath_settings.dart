import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../island/amu_journal.dart' show focusLength;
import 'breath_pace.dart';

Future<BreathPlan?> editBreathPlan(BuildContext context, BreathPlan initial) {
  var pattern = initial.pattern;
  var rounds = initial.rounds;
  return showModalBottomSheet<BreathPlan>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => StatefulBuilder(
      builder: (context, update) {
        final high = MediaQuery.highContrastOf(context);
        Widget adjust(bool more) => IconButton(
          tooltip: more ? '增加一轮' : '减少一轮',
          color: Colors.white,
          disabledColor: Colors.white38,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(48),
            backgroundColor: Colors.white12,
          ),
          onPressed: (more ? rounds < 10 : rounds > 1)
              ? () => update(() => rounds += more ? 1 : -1)
              : null,
          icon: Icon(more ? Icons.add_rounded : Icons.remove_rounded),
        );
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            enabled: !high,
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: high
                      ? const [Color(0xff183451), Color(0xff0d2137)]
                      : const [Color(0xdf294562), Color(0xe40c1e32)],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 18),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 15, 24, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '呼吸节奏',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '取消调整',
                            color: Colors.white,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (final choice in BreathPattern.values)
                        Semantics(
                          selected: choice == pattern,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            onTap: () => update(() => pattern = choice),
                            title: Text(
                              choice.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                choice.instruction,
                                style: const TextStyle(
                                  color: Color(0xffdae7f4),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            trailing: Icon(
                              choice == pattern
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: choice == pattern
                                  ? const Color(0xffd7f1ff)
                                  : Colors.white54,
                            ),
                          ),
                        ),
                      const Divider(height: 32, color: Colors.white24),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '练习轮数',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          adjust(false),
                          Flexible(
                            child: Semantics(
                              liveRegion: true,
                              child: Center(
                                child: Text(
                                  '$rounds 轮',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          adjust(true),
                        ],
                      ),
                      const SizedBox(height: 26),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 56),
                            foregroundColor: const Color(0xff10273e),
                            backgroundColor: const Color(0xfff1f8ff),
                          ),
                          onPressed: () => Navigator.pop(context, (
                            pattern: pattern,
                            rounds: rounds,
                          )),
                          child: Text(
                            '确定  ·  ${focusLength(pattern.seconds * rounds)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
