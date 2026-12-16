import 'package:flutter/material.dart';

import 'game_style.dart';

/// Keeps one banner below the Navigator, including during route transitions.
class GameAppFrame extends StatelessWidget {
  const GameAppFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: child,
        ),
      ),
      const GlobalBannerSlot(),
    ],
  );
}

/// Layout placeholder; an ad provider can replace the inner content later.
class GlobalBannerSlot extends StatelessWidget {
  const GlobalBannerSlot({super.key});

  static const double bannerWidth = 320;
  static const double bannerHeight = 50;

  @override
  Widget build(BuildContext context) => Material(
    color: coal,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        maintainBottomViewPadding: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: bannerWidth),
              child: SizedBox(
                width: double.infinity,
                height: bannerHeight,
                child: Semantics(
                  label: '광고 배너 영역',
                  child: const ColoredBox(
                    color: panel,
                    child: Center(
                      child: Text(
                        '광고',
                        style: TextStyle(color: mist, fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
