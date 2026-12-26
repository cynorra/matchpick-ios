import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ads.dart';
import '../data.dart';
import '../links.dart';
import '../model.dart';
import '../reminders.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/crest.dart';
import '../widgets/fx.dart';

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

  void _say(String key) => toast(context, t(key));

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
    final sure = await confirm(context,
        title: t('delete_account'), body: t('delete_body'), yes: t('delete'), no: t('cancel'), danger: true);
    if (!sure) return;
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

  Widget _row(IconData icon, String label, {Widget? trailing, VoidCallback? onTap}) => Pressable(
        scale: 0.98,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            trailing ?? const Icon(Icons.chevron_right_rounded, color: paperFaint),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final signedIn = model.uid != null;
    return ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
        children: [
          Appear(
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: accentGradient,
                    boxShadow: [BoxShadow(color: Color(0x6619E6A5), blurRadius: 30, spreadRadius: -6)]),
                child: Avatar(model.playerName, size: 84),
              ),
              const SizedBox(height: 12),
              Text(model.playerName, textAlign: TextAlign.center, style: display(26)),
              const SizedBox(height: 18),
            ]),
          ),
          Appear(
            order: 1,
            child: Row(children: [
              _Stat(Icons.star_rounded, gold, _player?.points ?? 0, t('total_points')),
              const SizedBox(width: 10),
              _Stat(Icons.local_fire_department_rounded, const Color(0xFFFF8A3D), _player?.streak ?? 0, t('streak')),
              const SizedBox(width: 10),
              _Stat(Icons.sports_soccer, accent, model.picks.length, t('picks_count')),
            ]),
          ),
          if (!signedIn)
            Appear(
              order: 2,
              child: Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(t('sign_in_why'),
                      textAlign: TextAlign.center, style: const TextStyle(color: paperDim, height: 1.45)),
                  const SizedBox(height: 16),
                  AppButton(t('sign_in_apple'),
                      icon: Icons.apple,
                      tone: ButtonTone.light,
                      onTap: _busy ? null : () => _signIn(model.account.signInWithApple)),
                  const SizedBox(height: 10),
                  AppButton(t('sign_in_google'),
                      tone: ButtonTone.ghost, onTap: _busy ? null : () => _signIn(model.account.signInWithGoogle)),
                ]),
              ),
            ),
          Appear(
            order: 3,
            child: Glass(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('settings'), style: caps),
                const SizedBox(height: 4),
                _row(Icons.notifications_active_rounded, t('reminder'),
                    trailing: Switch.adaptive(
                        value: model.prefs.getBool('reminder') ?? false,
                        activeTrackColor: accent,
                        onChanged: _reminder)),
                _row(Icons.translate_rounded, t('language'),
                    trailing: SizedBox(
                        width: 126,
                        child: Chips(
                        entries: const {'en': 'EN', 'tr': 'TR'},
                        selected: languageCode,
                        onSelected: model.setLanguage))),
                _row(Icons.shield_outlined, t('privacy'),
                    onTap: () => launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication)),
                if (Ads.privacyOptionsRequired) _row(Icons.tune_rounded, t('ad_privacy'), onTap: Ads.showPrivacyOptions),
                _row(Icons.mail_outline_rounded, t('contact'),
                    onTap: () => launchUrl(Uri(scheme: 'mailto', path: supportEmail, query: 'subject=MatchPick'))),
              ]),
            ),
          ),
          if (signedIn) ...[
            const SizedBox(height: 8),
            Text(t('history'), style: display(20)),
            const SizedBox(height: 12),
            if (_history.isEmpty) Glass(child: Text(t('history_empty'), style: const TextStyle(color: paperDim))),
            for (final (i, p) in _history.take(30).indexed)
              Appear(
                order: i + 4,
                child: Glass(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(gradient: accentGradient, borderRadius: BorderRadius.circular(12)),
                      child: Text(p.pick, style: display(16, color: accentOn)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(model.labels[p.matchId] ?? p.matchId,
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                    const SizedBox(width: 8),
                    Text(t('status_${p.status}'),
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: p.status == 'WON' ? ok : (p.status == 'LOST' ? bad : paperDim))),
                  ]),
                ),
              ),
            const SizedBox(height: 4),
            AppButton(t('sign_out'),
                icon: Icons.logout_rounded,
                tone: ButtonTone.ghost,
                onTap: _busy
                    ? null
                    : () => _run(() async {
                          await model.account.signOut();
                          await model.clearPicks();
                          _player = null;
                          _history = [];
                        }, 'sign_in_failed')),
            const SizedBox(height: 10),
            AppButton(t('delete_account'),
                icon: Icons.delete_outline_rounded, tone: ButtonTone.danger, onTap: _busy ? null : _delete),
          ],
        ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          child: Column(children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            CountUp(value, style: display(24)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: paperDim, fontSize: 11.5)),
          ]),
        ),
      );
}
