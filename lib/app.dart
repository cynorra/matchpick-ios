import 'package:flutter/material.dart';
import 'model.dart';
import 'screens/community.dart';
import 'screens/matches.dart';
import 'screens/profile.dart';
import 'screens/ranks.dart';
import 'shots.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets/fx.dart';
import 'widgets/nav.dart';

class MatchPickApp extends StatelessWidget {
  const MatchPickApp(this.model, {super.key});
  final Model model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: model,
        builder: (context, _) => MaterialApp(
          title: 'MatchPick',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: Home(model),
        ),
      );
}

class Home extends StatefulWidget {
  const Home(this.model, {super.key});
  final Model model;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _tab = shot == 'profile' ? 3 : 0;

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    final screen = switch (_tab) {
      0 => MatchesScreen(m),
      1 => CommunityScreen(m),
      2 => RanksScreen(m),
      _ => ProfileScreen(m),
    };
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          bottom: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 340),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            // The old screen leaves first, so two screens never overlap.
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: CurvedAnimation(parent: animation, curve: const Interval(0.45, 1)),
              child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(animation), child: child),
            ),
            child: KeyedSubtree(key: ValueKey(_tab), child: screen),
          ),
        ),
      ),
      bottomNavigationBar: ColoredBox(
        color: ink,
        child: NavBar(
          index: _tab,
          onSelected: (i) => setState(() => _tab = i),
          items: [
            (Icons.sports_soccer_outlined, Icons.sports_soccer, t('nav_matches')),
            (Icons.forum_outlined, Icons.forum_rounded, t('nav_community')),
            (Icons.emoji_events_outlined, Icons.emoji_events_rounded, t('nav_ranks')),
            (Icons.person_outline_rounded, Icons.person_rounded, t('nav_profile')),
          ],
        ),
      ),
    );
  }
}
