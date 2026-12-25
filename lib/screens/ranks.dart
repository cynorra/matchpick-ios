import 'package:flutter/material.dart';
import '../data.dart';
import '../model.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/crest.dart';
import '../widgets/fx.dart';

class RanksScreen extends StatefulWidget {
  const RanksScreen(this.model, {super.key});
  final Model model;
  @override
  State<RanksScreen> createState() => _RanksScreenState();
}

class _RanksScreenState extends State<RanksScreen> {
  late Future<List<Player>> _players = widget.model.repository.ranking();

  Future<void> _reload() async {
    final next = widget.model.repository.ranking();
    setState(() => _players = next);
    await next.catchError((_) => <Player>[]);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _reload,
        color: accent,
        backgroundColor: surfaceHigh,
        child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
            children: [
              ScreenTitle(t('ranks_title'), t('ranks_subtitle')),
              FutureBuilder<List<Player>>(
                future: _players,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done && !snap.hasData) {
                    return const Skeleton(count: 6, height: 64);
                  }
                  if (snap.hasError) return Glass(child: Text(t('load_error')));
                  final players = snap.data!;
                  if (players.isEmpty) {
                    return Glass(
                        padding: const EdgeInsets.all(28),
                        child: Column(children: [
                          const Icon(Icons.emoji_events_rounded, size: 44, color: gold),
                          const SizedBox(height: 10),
                          Text(t('ranks_empty'), style: const TextStyle(color: paperDim)),
                        ]));
                  }
                  return Column(children: [
                    Appear(order: 1, child: _Podium(players.take(3).toList(), widget.model.uid)),
                    for (final (i, p) in players.indexed.skip(3))
                      Appear(
                        order: i - 1,
                        child: Glass(
                          glow: p.uid == widget.model.uid ? accent : null,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(children: [
                            SizedBox(width: 30, child: Text('${i + 1}', style: display(16, color: paperDim))),
                            Avatar(p.name, size: 36),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(p.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700))),
                            Text(t('points', [p.points]), style: display(15, color: accent)),
                          ]),
                        ),
                      ),
                  ]);
                },
              ),
            ]),
      );
}

/// The first three, on steps that rise into place.
class _Podium extends StatelessWidget {
  const _Podium(this.top, this.me);
  final List<Player> top;
  final String? me;

  Widget _step(int place) {
    if (place > top.length) return const Expanded(child: SizedBox.shrink());
    final p = top[place - 1];
    final color = const [gold, Color(0xFFC9D6EA), Color(0xFFE59A62)][place - 1];
    final height = const [128.0, 98.0, 82.0][place - 1];
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (place == 1) const Icon(Icons.workspace_premium_rounded, color: gold, size: 30),
          Avatar(p.name, size: place == 1 ? 68 : 54),
          const SizedBox(height: 8),
          Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13, color: p.uid == me ? accent : paper)),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: height),
            duration: Duration(milliseconds: 700 + place * 140),
            curve: Curves.easeOutBack,
            builder: (context, h, child) => Container(
              height: h < 0 ? 0 : h,
              width: double.infinity,
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: 0.42), color.withValues(alpha: 0.04)]),
                border: Border(top: BorderSide(color: color, width: 2)),
              ),
              child: child,
            ),
            child: OverflowBox(
              minHeight: 0,
              maxHeight: height,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(children: [
                  Text('$place', style: display(30, color: color)),
                  const SizedBox(height: 4),
                  Text(t('points', [p.points]),
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [_step(2), _step(1), _step(3)]),
      );
}
