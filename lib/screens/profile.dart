import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ads.dart';
import '../data.dart';
import '../links.dart';
import '../model.dart';
import '../reminders.dart';
import '../strings.dart';
import '../theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen(this.model, {super.key});
  final Model model;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Player? _player;
  List<Prediction> _history = [];
  bool _busy = false;

  Model get model => widget.model;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = model.uid;
    if (uid == null) return;
    try {
      final player = await model.repository.player(uid);
      final history = await model.repository.predictions(uid);
      if (mounted) {
        setState(() {
          _player = player;
          _history = history;
        });
      }
    } catch (e) {
      debugPrint('Profile not loaded: $e');
    }
  }

  void _say(String key) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(t(key))));

  Future<void> _run(Future<void> Function() action, String failure) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('$failure: $e');
      if (mounted) _say(failure);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signIn(Future<void> Function() provider) => _run(() async {
        await provider();
        await model.syncAfterSignIn();
        await _load();
      }, 'sign_in_failed');

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('delete_account')),
        content: Text(t('delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('delete'))),
        ],
      ),
    );
    if (sure != true) return;
    await _run(() async {
      await model.account.delete(model.repository.deleteAll);
      await model.clearPicks();
      _player = null;
      _history = [];
    }, 'delete_failed');
  }

  Future<void> _reminder(bool on) async {
    var enabled = false;
    if (on) {
      enabled = await Reminders.enable();
    } else {
      await Reminders.disable();
    }
    await model.prefs.setBool('reminder', enabled);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = model.uid != null;
    return ListView(padding: const EdgeInsets.all(20), children: [
      PageTitle(model.playerName),
      if (!signedIn) ...[
        Text(t('sign_in_why'), style: const TextStyle(color: paperDim)),
        const SizedBox(height: 14),
        FilledButton.icon(
            onPressed: _busy ? null : () => _signIn(model.account.signInWithApple),
            icon: const Icon(Icons.apple),
            label: Text(t('sign_in_apple'))),
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: _busy ? null : () => _signIn(model.account.signInWithGoogle),
            child: Text(t('sign_in_google'))),
        const SizedBox(height: 18),
      ],
      Row(children: [
        _Stat('${_player?.points ?? 0}', t('total_points')),
        _Stat('${_player?.streak ?? 0}', t('streak')),
        _Stat('${model.picks.length}', t('picks_count')),
      ]),
      const SizedBox(height: 16),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t('reminder')),
          value: model.prefs.getBool('reminder') ?? false,
          onChanged: _reminder),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t('language')),
        trailing: SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'en', label: Text('EN')), ButtonSegment(value: 'tr', label: Text('TR'))],
          selected: {languageCode},
          onSelectionChanged: (s) => model.setLanguage(s.first),
        ),
      ),
      ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t('privacy')),
          onTap: () => launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication)),
      ListTile(contentPadding: EdgeInsets.zero, title: Text(t('ad_privacy')), onTap: Ads.showPrivacyOptions),
      if (signedIn) ...[
        const SizedBox(height: 8),
        Text(t('history'), style: serif(20)),
        const SizedBox(height: 8),
        if (_history.isEmpty) Text(t('history_empty'), style: const TextStyle(color: paperDim)),
        for (final p in _history.take(30))
          Panel(
            child: Row(children: [
              Expanded(child: Text('${model.labels[p.matchId] ?? p.matchId}  ·  ${p.pick}')),
              Text(t('status_${p.status}'),
                  style: TextStyle(color: p.status == 'WON' ? ok : (p.status == 'LOST' ? bad : paperDim))),
            ]),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                      await model.account.signOut();
                      await model.clearPicks();
                      _player = null;
                      _history = [];
                    }, 'sign_in_failed'),
            child: Text(t('sign_out'))),
        TextButton(
            onPressed: _busy ? null : _delete,
            child: Text(t('delete_account'), style: const TextStyle(color: bad))),
      ],
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: serif(26, color: accent)),
          Text(label, style: const TextStyle(color: paperDim, fontSize: 12)),
        ]),
      );
}
