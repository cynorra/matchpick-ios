import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../ads.dart';
import '../data.dart';
import '../model.dart';
import '../shots.dart';
import '../strings.dart';
import '../theme.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen(this.model, {super.key});
  final Model model;
  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  late Future<List<Match>> _matches = widget.model.repository.matches();
  String _filter = shot == 'mine' ? 'mine' : 'all';

  Future<void> _reload() async {
    final next = widget.model.repository.matches();
    setState(() => _matches = next);
    await next.catchError((_) => <Match>[]);
  }

  Future<void> _pick(Match match, String choice) async {
    final messenger = ScaffoldMessenger.of(context);
    final sent = await widget.model.pick(match, choice);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2), content: Text(t(sent ? 'saved' : 'save_failed'))));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: FutureBuilder<List<Match>>(
            future: _matches,
            builder: (context, snap) {
              final all = snap.data ?? const <Match>[];
              final leagues = {for (final m in all) m.leagueId: m.league};
              final shown = all
                  .where((m) => switch (_filter) {
                        'all' => true,
                        'mine' => widget.model.picks.containsKey(m.id),
                        _ => m.leagueId == _filter,
                      })
                  .toList();
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  PageTitle(t('matches_title'), t('matches_subtitle')),
                  if (widget.model.uid == null)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(t('guest_hint'), style: const TextStyle(color: paperFaint))),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final entry in {'all': t('all'), 'mine': t('my_picks'), ...leagues}.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                              label: Text(entry.value),
                              selected: _filter == entry.key,
                              onSelected: (_) => setState(() => _filter = entry.key)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (snap.connectionState != ConnectionState.done)
                    const Center(child: CircularProgressIndicator())
                  else if (snap.hasError)
                    Column(children: [
                      Text(t('load_error')),
                      TextButton(onPressed: _reload, child: Text(t('retry'))),
                    ])
                  else if (shown.isEmpty)
                    Text(t('no_matches'), style: const TextStyle(color: paperDim)),
                  for (final match in shown) MatchCard(match, widget.model.picks[match.id], _pick),
                ]),
              );
            },
          ),
        ),
        const BannerSlot(),
      ]);
}

class MatchCard extends StatelessWidget {
  const MatchCard(this.match, this.pick, this.onPick, {super.key});
  final Match match;
  final String? pick;
  final void Function(Match, String) onPick;

  @override
  Widget build(BuildContext context) {
    final locked = match.locked(DateTime.now());
    final when = DateFormat('d MMM EEE, HH:mm', languageCode).format(match.kickoff);
    final state = match.finished
        ? t('finished')
        : match.status == 'LIVE'
            ? t('live')
            : locked
                ? t('locked')
                : '';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(match.league, style: const TextStyle(color: accent, fontWeight: FontWeight.w600))),
          Text(when, style: const TextStyle(color: paperDim, fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        Text(match.home, style: serif(19)),
        Text(match.away, style: serif(19)),
        if (match.stadium.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(match.stadium, style: const TextStyle(color: paperFaint, fontSize: 12))),
        const SizedBox(height: 12),
        Row(children: [
          for (final choice in const ['1', 'X', '2'])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      backgroundColor: pick == choice ? accentSoft : null,
                      side: BorderSide(color: pick == choice ? accent : line)),
                  onPressed: locked ? null : () => onPick(match, choice),
                  child: Text(choice,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: pick == choice ? accent : (locked ? paperFaint : paper))),
                ),
              ),
            ),
        ]),
        if (state.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                [state, if (match.result != null) t('result', [match.result!])].join(' · '),
                style: TextStyle(
                    fontSize: 12,
                    color: match.result != null && pick != null ? (pick == match.result ? ok : bad) : paperDim)),
          ),
      ]),
    );
  }
}
