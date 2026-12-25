import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../links.dart';
import '../model.dart';
import '../moderation.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/crest.dart';
import '../widgets/fx.dart';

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

  void _say(String key) => toast(context, t(key));

  Future<bool> _acceptedRules() async {
    final prefs = widget.model.prefs;
    if (prefs.getBool('rules') ?? false) return true;
    final agreed = await confirm(context,
        title: t('rules_title'), body: t('rules_body'), yes: t('rules_accept'), no: t('cancel'));
    if (!agreed) return false;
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
      backgroundColor: Colors.transparent,
      builder: (context) {
        Widget item(IconData icon, String key, String value, {ButtonTone tone = ButtonTone.ghost}) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppButton(t(key), icon: icon, tone: tone, onTap: () => Navigator.pop(context, value)),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Glass(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (mine)
                  item(Icons.delete_outline_rounded, 'delete_post', 'delete', tone: ButtonTone.danger)
                else ...[
                  item(Icons.flag_outlined, 'report', 'report'),
                  item(Icons.block_rounded, 'block', 'block', tone: ButtonTone.danger),
                ],
              ]),
            ),
          ),
        );
      },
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
      color: accent,
      backgroundColor: surfaceHigh,
      child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          children: [
            ScreenTitle(t('community_title'), t('community_subtitle')),
            if (signedIn)
              Appear(
                order: 1,
                child: Glass(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    TextField(
                      controller: _input,
                      maxLength: 280,
                      maxLines: 4,
                      minLines: 2,
                      decoration: InputDecoration(hintText: t('post_hint')),
                    ),
                    const SizedBox(height: 6),
                    AppButton(t('post'), icon: Icons.send_rounded, onTap: _busy ? null : _publish),
                  ]),
                ),
              )
            else
              Appear(
                order: 1,
                child: Glass(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Icon(Icons.lock_outline_rounded, color: accent),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t('post_signin'), style: const TextStyle(color: paperDim, height: 1.4))),
                  ]),
                ),
              ),
            FutureBuilder<List<Post>>(
              future: _posts,
              builder: (context, snap) {
                // Earlier posts stay on screen while a like reloads the feed.
                if (snap.connectionState != ConnectionState.done && !snap.hasData) {
                  return const Skeleton(height: 120);
                }
                if (snap.hasError) return Glass(child: Text(t('load_error')));
                final posts = snap.data!
                    .where((p) => !widget.model.blocked.contains(p.authorId) && moderate(p.text) == null)
                    .toList();
                if (posts.isEmpty) {
                  return Glass(
                      padding: const EdgeInsets.all(28),
                      child: Column(children: [
                        const Icon(Icons.forum_rounded, size: 40, color: paperFaint),
                        const SizedBox(height: 10),
                        Text(t('feed_empty'), style: const TextStyle(color: paperDim)),
                      ]));
                }
                return Column(children: [
                  for (final (i, post) in posts.indexed)
                    Appear(
                      key: ValueKey(post.id),
                      order: i + 2,
                      child: _PostCard(
                        post,
                        onMenu: () => _menu(post),
                        onLike: signedIn ? () => _like(post) : () => _say('post_signin'),
                      ),
                    ),
                ]);
              },
            ),
          ]),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard(this.post, {required this.onMenu, required this.onLike});
  final Post post;
  final VoidCallback onMenu, onLike;

  @override
  Widget build(BuildContext context) {
    final author = moderate(post.author.padRight(3, '·')) == null ? post.author : 'Player';
    return Glass(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(author),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(author, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(DateFormat('d MMM HH:mm', languageCode).format(post.at),
                  style: const TextStyle(color: paperFaint, fontSize: 12)),
            ]),
          ),
          Pressable(
            label: 'menu',
            onTap: onMenu,
            child: const SizedBox(width: 44, height: 44, child: Icon(Icons.more_horiz_rounded, color: paperDim)),
          ),
        ]),
        const SizedBox(height: 12),
        Text(post.text, style: const TextStyle(fontSize: 15, height: 1.45)),
        const SizedBox(height: 12),
        Pressable(
          scale: 0.85,
          onTap: onLike,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              color: post.liked ? const Color(0x2EFF4D7D) : const Color(0x10FFFFFF),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: child),
                child: Icon(post.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    key: ValueKey(post.liked), size: 18, color: post.liked ? const Color(0xFFFF4D7D) : paperDim),
              ),
              const SizedBox(width: 7),
              Text('${post.likes}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ]),
    );
  }
}
