import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../links.dart';
import '../model.dart';
import '../moderation.dart';
import '../strings.dart';
import '../theme.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen(this.model, {super.key});
  final Model model;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late Future<List<Post>> _posts = widget.model.repository.posts(widget.model.uid);
  final _input = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _posts = widget.model.repository.posts(widget.model.uid));

  void _say(String key) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(t(key))));

  Future<bool> _acceptedRules() async {
    final prefs = widget.model.prefs;
    if (prefs.getBool('rules') ?? false) return true;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('rules_title')),
        content: Text(t('rules_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t('rules_accept'))),
        ],
      ),
    );
    if (agreed != true) return false;
    await prefs.setBool('rules', true);
    return true;
  }

  Future<void> _publish() async {
    final text = _input.text.trim();
    final problem = moderate(text);
    if (problem != null) return _say(problem);
    if (!await _acceptedRules() || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.model.repository.publish(widget.model.uid!, widget.model.playerName, text);
      _input.clear();
      _reload();
    } catch (e) {
      debugPrint('Post failed: $e');
      if (mounted) _say('post_failed');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _like(Post post) async {
    try {
      await widget.model.repository.like(post.id, widget.model.uid!, !post.liked);
      _reload();
    } catch (e) {
      debugPrint('Like failed: $e');
    }
  }

  Future<void> _menu(Post post) async {
    final mine = post.authorId == widget.model.uid;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (mine)
            ListTile(title: Text(t('delete_post')), onTap: () => Navigator.pop(context, 'delete'))
          else ...[
            ListTile(title: Text(t('report')), onTap: () => Navigator.pop(context, 'report')),
            ListTile(title: Text(t('block')), onTap: () => Navigator.pop(context, 'block')),
          ],
        ]),
      ),
    );
    if (action == 'delete') {
      await widget.model.repository.deletePost(post.id);
      _reload();
    } else if (action == 'report') {
      // Reporting also hides the author from this person.
      await widget.model.block(post.authorId);
      await launchUrl(Uri(
          scheme: 'mailto',
          path: supportEmail,
          query: 'subject=${Uri.encodeComponent('MatchPick report ${post.id}')}&body=${Uri.encodeComponent(post.text)}'));
    } else if (action == 'block') {
      await widget.model.block(post.authorId);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.model.uid != null;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        PageTitle(t('community_title'), t('community_subtitle')),
        if (signedIn) ...[
          TextField(
            controller: _input,
            maxLength: 280,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(
                hintText: t('post_hint'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
          ),
          FilledButton(onPressed: _busy ? null : _publish, child: Text(t('post'))),
          const SizedBox(height: 16),
        ] else
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(t('post_signin'), style: const TextStyle(color: paperFaint))),
        FutureBuilder<List<Post>>(
          future: _posts,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) return Text(t('load_error'));
            final posts = snap.data!
                .where((p) => !widget.model.blocked.contains(p.authorId) && moderate(p.text) == null)
                .toList();
            if (posts.isEmpty) return Text(t('feed_empty'), style: const TextStyle(color: paperDim));
            return Column(children: [
              for (final post in posts)
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                          child: Text(moderate(post.author.padRight(3, '·')) == null ? post.author : 'Player',
                              style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text(DateFormat('d MMM HH:mm', languageCode).format(post.at),
                          style: const TextStyle(color: paperFaint, fontSize: 12)),
                      IconButton(icon: const Icon(Icons.more_horiz), onPressed: () => _menu(post)),
                    ]),
                    Text(post.text),
                    TextButton.icon(
                      onPressed: signedIn ? () => _like(post) : () => _say('post_signin'),
                      icon: Icon(post.liked ? Icons.favorite : Icons.favorite_border, size: 18),
                      label: Text('${post.likes}'),
                    ),
                  ]),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
