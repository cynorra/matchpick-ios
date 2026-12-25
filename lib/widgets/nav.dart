import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'fx.dart';

/// A floating glass tab bar with a pill that slides to the current tab.
class NavBar extends StatelessWidget {
  const NavBar({super.key, required this.items, required this.index, required this.onSelected});
  final List<(IconData, IconData, String)> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                height: 68,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xB3121C33),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Stack(children: [
                  AnimatedAlign(
                    alignment: Alignment(-1 + 2 * index / (items.length - 1), 0),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    child: FractionallySizedBox(
                      widthFactor: 1 / items.length,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: const LinearGradient(colors: [Color(0x3319E6A5), Color(0x2212D6F0)]),
                          border: Border.all(color: const Color(0x4D19E6A5)),
                        ),
                      ),
                    ),
                  ),
                  Row(children: [
                    for (final (i, item) in items.indexed)
                      Expanded(
                        child: Pressable(
                          scale: 0.88,
                          onTap: () => onSelected(i),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            AnimatedScale(
                              scale: i == index ? 1.12 : 1,
                              duration: const Duration(milliseconds: 360),
                              curve: Curves.easeOutBack,
                              child: Icon(i == index ? item.$2 : item.$1,
                                  size: 23, color: i == index ? accent : paperDim),
                            ),
                            const SizedBox(height: 3),
                            Text(item.$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: i == index ? paper : paperFaint)),
                          ]),
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}
