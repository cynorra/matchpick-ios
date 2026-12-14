import 'package:flutter/material.dart';
import 'model.dart';
import 'screens/community.dart';
import 'screens/matches.dart';
import 'screens/profile.dart';
import 'screens/ranks.dart';
import 'shots.dart';
import 'strings.dart';
import 'theme.dart';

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
    final screens = <Widget>[MatchesScreen(m), CommunityScreen(m), RanksScreen(m), ProfileScreen(m)];
    return Scaffold(
      body: SafeArea(bottom: false, child: screens[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.sports_soccer), label: t('nav_matches')),
          NavigationDestination(icon: const Icon(Icons.forum_outlined), label: t('nav_community')),
          NavigationDestination(icon: const Icon(Icons.emoji_events_outlined), label: t('nav_ranks')),
          NavigationDestination(icon: const Icon(Icons.person_outline), label: t('nav_profile')),
        ],
      ),
    );
  }
}
