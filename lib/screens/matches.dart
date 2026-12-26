import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../ads.dart';
import '../data.dart';
import '../leagues.dart';
import '../model.dart';
import '../shots.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/crest.dart';
import '../widgets/fx.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen(this.model, {super.key});
  final Model model;
  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: _reload);
  Timer? _clock;

  String? get _country => WidgetsBinding.instance.platformDispatcher.locale.countryCode;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    // Moves a match that has just kicked off out of "next up".
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// The stored choice, else the league of the device's country.
  String _current(List<Match> all) {
    if (_filter != null) return _filter!;
    final saved = widget.model.prefs.getString('league');
    if (saved != null) return saved;
    final home = leagues.where((l) => l.country == _country).map((l) => l.id).firstOrNull;
    return all.any((m) => m.leagueId == home) ? home! : 'all';
  }

  void _select(String key) {
    if (key == 'picker') {
      _openPicker();
      return;
    }
    if (key != 'mine') widget.model.prefs.setString('league', key);
    setState(() => _filter = key);
  }

  Future<void> _openPicker() async {
    final all = await _matches.catchError((_) => <Match>[]);
    if (!mounted) return;
    final now = DateTime.now();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: surfaceHigh,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: ListView(children: [
          ListTile(title: Text(t('all')), onTap: () => Navigator.pop(context, 'all')),
          for (final region in regions(_country)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(regionName(region).toUpperCase(), style: caps.copyWith(color: accent)),
            ),
            for (final league in leagues.where((l) => l.region == region))
              Builder(builder: (context) {
                final next = all.where((m) => m.leagueId == league.id && !m.locked(now)).firstOrNull;
                return ListTile(
                  title: Text(league.name),
                  subtitle: Text(
                      next == null
                          ? t('no_upcoming')
                          : t('next_match_on', [DateFormat('d MMM', languageCode).format(next.kickoff)]),
                      style: const TextStyle(color: paperFaint, fontSize: 12)),
                  onTap: () => Navigator.pop(context, league.id),
                );
              }),
          ],
        ]),
      ),
    );
    if (chosen != null && mounted) _select(chosen);
  }

  late Future<List<Match>> _matches = widget.model.repository.matches();
  late Future<Player?> _player = _loadPlayer();
  String? _filter = shot == 'mine' ? 'mine' : null;

  Future<Player?> _loadPlayer() async {
    final uid = widget.model.uid;
    if (uid == null) return null;
    try {
      return await widget.model.repository.player(uid);
    } catch (e) {
      debugPrint('Player not loaded: $e');
      return null;
    }
  }

  Future<void> _reload() async {
    final next = widget.model.repository.matches();
    setState(() {
      _matches = next;
      _player = _loadPlayer();
    });
    await next.catchError((_) => <Match>[]);
  }

  Future<void> _pick(Match match, String choice) async {
    final sent = await widget.model.pick(match, choice);
    if (!mounted) return;
    toast(context, t(sent ? 'saved' : 'save_failed'), good: sent);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: FutureBuilder<List<Match>>(
            future: _matches,
            builder: (context, snap) {
              final all = snap.data ?? const <Match>[];
              final now = DateTime.now();
              final filter = _current(all);
              final shown = all
                  .where((m) => switch (filter) {
                        'all' => true,
                        'mine' => widget.model.picks.containsKey(m.id),
                        _ => m.leagueId == filter,
                      })
                  .toList();
              final open = all.where((m) => !m.locked(now)).toList();
              return RefreshIndicator(
                onRefresh: _reload,
                color: accent,
                backgroundColor: surfaceHigh,
                child: ListView(
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                    children: [
                      Appear(child: _Header(_player, signedIn: widget.model.uid != null)),
                      if (open.isNotEmpty)
                        Appear(
                            order: 1,
                            child: _Progress(
                                open.where((m) => widget.model.picks.containsKey(m.id)).length, open.length)),
                      if (widget.model.uid == null)
                        Appear(
                            order: 1,
                            child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Text(t('guest_hint'),
                                    style: const TextStyle(color: paperFaint, fontSize: 12.5, height: 1.4)))),
                      Appear(
                        order: 2,
                        child: Chips(
                            entries: {
                              'picker': '${t('leagues')}  ▾',
                              if (filter != 'all' && filter != 'mine') filter: leagueName(filter),
                              'all': t('all'),
                              'mine': t('my_picks'),
                            },
                            selected: filter,
                            onSelected: _select),
                      ),
                      const SizedBox(height: 18),
                      if (snap.connectionState != ConnectionState.done && !snap.hasData)
                        const Skeleton(height: 210)
                      else if (snap.hasError)
                        Glass(
                            child: Column(children: [
                          Text(t('load_error'), textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          AppButton(t('retry'), icon: Icons.refresh_rounded, onTap: _reload),
                        ]))
                      else if (shown.isEmpty)
                        Glass(
                            padding: const EdgeInsets.all(28),
                            child: Column(children: [
                              const Icon(Icons.sports_soccer, size: 40, color: paperFaint),
                              const SizedBox(height: 10),
                              Text(t('no_matches'),
                                  textAlign: TextAlign.center, style: const TextStyle(color: paperDim)),
                            ])),
                      for (final (i, match) in shown.indexed)
                        Appear(
                          key: ValueKey('$filter/${match.id}'),
                          order: i + 3,
                          child: MatchCard(match, widget.model.picks[match.id], _pick,
                              featured: i == 0 && !match.locked(now)),
                        ),
                    ]),
              );
            },
          ),
        ),
        const BannerSlot(),
      ]);
}

/// The wordmark and, for a signed-in player, points and streak.
class _Header extends StatelessWidget {
  const _Header(this.player, {required this.signedIn});
  final Future<Player?> player;
  final bool signedIn;

  Widget _stat(IconData icon, Color color, int value) => Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          CountUp(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                Text('MATCH', style: display(27, weight: FontWeight.w900).copyWith(fontStyle: FontStyle.italic)),
                ShaderMask(
                  shaderCallback: accentGradient.createShader,
                  child: Text('PICK ',
                      style: display(27, color: Colors.white, weight: FontWeight.w900)
                          .copyWith(fontStyle: FontStyle.italic)),
                ),
              ]),
            ),
          ),
          if (signedIn)
            FutureBuilder<Player?>(
              future: player,
              builder: (context, snap) => Row(children: [
                _stat(Icons.star_rounded, gold, snap.data?.points ?? 0),
                _stat(Icons.local_fire_department_rounded, const Color(0xFFFF8A3D), snap.data?.streak ?? 0),
              ]),
            ),
        ]),
      );
}

/// How many of the open matches have a pick.
class _Progress extends StatelessWidget {
  const _Progress(this.picked, this.total);
  final int picked, total;

  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.all(16),
        glow: picked == total ? accent : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(t('your_card'), style: caps)),
            Text('$picked / $total', style: display(17, color: accent)),
          ]),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(end: picked / total),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Container(
              height: 9,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(color: const Color(0x18FFFFFF), borderRadius: BorderRadius.circular(9)),
              child: FractionallySizedBox(
                widthFactor: v.clamp(0, 1),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: accentGradient,
                    borderRadius: BorderRadius.all(Radius.circular(9)),
                    boxShadow: [BoxShadow(color: Color(0x8019E6A5), blurRadius: 10)],
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
          Text(picked == total ? t('card_done') : t('picked_of', [picked, total]),
              style: const TextStyle(color: paperDim, fontSize: 12)),
        ]),
      );
}

class MatchCard extends StatelessWidget {
  const MatchCard(this.match, this.pick, this.onPick, {super.key, this.featured = false});
  final Match match;
  final String? pick;
  final void Function(Match, String) onPick;
  final bool featured;

  Widget _team(String name) => Expanded(
        child: Column(children: [
          Crest(name, size: featured ? 68 : 50),
          const SizedBox(height: 10),
          Text(name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: display(featured ? 17 : 14.5, weight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final locked = match.locked(DateTime.now());
    final when = DateFormat('d MMM EEE', languageCode).format(match.kickoff);
    final time = DateFormat('HH:mm').format(match.kickoff);
    final live = match.status == 'LIVE';
    final state = match.finished
        ? t('finished')
        : live
            ? t('live')
            : locked
                ? t('locked')
                : '';
    final won = match.result != null && pick != null ? pick == match.result : null;
    return Glass(
      glow: featured ? accent : (live ? bad : null),
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        if (featured)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.bolt_rounded, size: 15, color: accent),
              const SizedBox(width: 4),
              Text(t('next_up'), style: caps.copyWith(color: accent)),
              const SizedBox(width: 8),
              Countdown(match.kickoff, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
        Row(children: [
          Expanded(
              child: Text(match.league == 'Süper Lig' ? 'SÜPER LİG' : match.league.toUpperCase(),
                  overflow: TextOverflow.ellipsis, style: caps.copyWith(color: accent))),
          if (live) const _LiveBadge() else Text(when, style: caps.copyWith(letterSpacing: 0.4)),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _team(match.home),
          SizedBox(
            width: 76,
            child: Padding(
              padding: EdgeInsets.only(top: featured ? 18 : 10),
              child: Column(children: [
                Text(time, style: display(featured ? 24 : 19)),
                const SizedBox(height: 4),
                Text('VS', style: caps.copyWith(color: paperFaint)),
              ]),
            ),
          ),
          _team(match.away),
        ]),
        if (match.stadium.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(match.stadium,
                  textAlign: TextAlign.center, style: const TextStyle(color: paperFaint, fontSize: 11.5))),
        const SizedBox(height: 14),
        Row(children: [
          for (final (choice, caption) in [('1', t('home')), ('X', t('draw')), ('2', t('away'))])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PickButton(
                  key: ValueKey('pick_${match.id}_$choice'),
                  choice: choice,
                  caption: caption,
                  selected: pick == choice,
                  onTap: locked ? null : () => onPick(match, choice),
                ),
              ),
            ),
        ]),
        if (state.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(
                  won == null ? Icons.lock_rounded : (won ? Icons.check_circle_rounded : Icons.cancel_rounded),
                  size: 15,
                  color: won == null ? paperDim : (won ? ok : bad)),
              const SizedBox(width: 6),
              Flexible(
                child: Text([state, if (match.result != null) t('result', [match.result!])].join(' · '),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: won == null ? paperDim : (won ? ok : bad))),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: const Color(0x33FF3B4E), borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Loop(
            period: const Duration(milliseconds: 800),
            reverse: true,
            builder: (context, v) => Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: bad.withValues(alpha: 0.35 + 0.65 * v))),
          ),
          const SizedBox(width: 6),
          Text(t('live'), style: caps.copyWith(color: bad)),
        ]),
      );
}

/// 1, X or 2. Fills with light and throws sparks when chosen.
class PickButton extends StatefulWidget {
  const PickButton(
      {super.key, required this.choice, required this.caption, required this.selected, required this.onTap});
  final String choice, caption;
  final bool selected;
  final VoidCallback? onTap;
  @override
  State<PickButton> createState() => _PickButtonState();
}

class _PickButtonState extends State<PickButton> with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  @override
  void didUpdateWidget(PickButton old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) {
      HapticFeedback.mediumImpact();
      _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final off = widget.onTap == null && !selected;
    return Pressable(
      scale: 0.9,
      onTap: widget.onTap,
      child: CustomPaint(
        foregroundPainter: _Sparks(_burst),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: selected
                    ? const [accent, aqua]
                    : const [Color(0x17FFFFFF), Color(0x08FFFFFF)]),
            border: Border.all(color: selected ? const Color(0x99FFFFFF) : const Color(0x1FFFFFFF)),
            boxShadow: [
              BoxShadow(
                  color: accent.withValues(alpha: selected ? 0.55 : 0),
                  blurRadius: 22,
                  spreadRadius: -6,
                  offset: const Offset(0, 8))
            ],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(widget.choice,
                textScaler: TextScaler.noScaling,
                style: display(21, color: selected ? accentOn : (off ? paperFaint : paper))),
            const SizedBox(height: 2),
            Text(widget.caption,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: selected ? accentOn : (off ? paperFaint : paperDim))),
          ]),
        ),
      ),
    );
  }
}

class _Sparks extends CustomPainter {
  _Sparks(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value == 0 || t.value == 1) return;
    final v = Curves.easeOutCubic.transform(t.value);
    final center = size.center(Offset.zero);
    for (var i = 0; i < 14; i++) {
      final angle = i * math.pi * 2 / 14;
      final at = center +
          Offset(math.cos(angle) * size.width * (0.35 + 0.4 * v), math.sin(angle) * size.height * (0.4 + 0.55 * v));
      canvas.drawCircle(at, (i.isEven ? 3.4 : 2.2) * (1 - v),
          Paint()..color = (i.isEven ? accent : gold).withValues(alpha: 1 - v));
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => false;
}
