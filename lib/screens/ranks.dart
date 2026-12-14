import 'package:flutter/material.dart';
import '../data.dart';
import '../model.dart';
import '../strings.dart';
import '../theme.dart';

class RanksScreen extends StatefulWidget {
  const RanksScreen(this.model, {super.key});
  final Model model;
  @override
  State<RanksScreen> createState() => _RanksScreenState();
}

class _RanksScreenState extends State<RanksScreen> {
  late Future<List<Player>> _players = widget.model.repository.ranking();

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => setState(() => _players = widget.model.repository.ranking()),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          PageTitle(t('ranks_title'), t('ranks_subtitle')),
          FutureBuilder<List<Player>>(
            future: _players,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) return Text(t('load_error'));
              if (snap.data!.isEmpty) return Text(t('ranks_empty'), style: const TextStyle(color: paperDim));
              return Column(children: [
                for (final (i, p) in snap.data!.indexed)
                  Panel(
                    child: Row(children: [
                      SizedBox(width: 36, child: Text('${i + 1}', style: serif(18, color: accent))),
                      Expanded(
                          child: Text(p.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: p.uid == widget.model.uid ? FontWeight.w800 : FontWeight.w500))),
                      Text(t('points', [p.points])),
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      );
}
