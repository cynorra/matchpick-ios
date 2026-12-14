import 'package:cloud_firestore/cloud_firestore.dart';

class Match {
  Match(this.id, this.leagueId, this.league, this.home, this.away, this.stadium, this.kickoff, this.status, this.result);

  factory Match.fromMap(Map<String, dynamic> m) => Match(
      m['id'] as String? ?? '',
      m['leagueId'] as String? ?? '',
      m['leagueName'] as String? ?? '',
      m['homeTeamName'] as String? ?? '',
      m['awayTeamName'] as String? ?? '',
      m['stadiumName'] as String? ?? '',
      DateTime.fromMillisecondsSinceEpoch(((m['matchTimestamp'] as num?)?.toInt() ?? 0) * 1000),
      m['status'] as String? ?? 'SCHEDULED',
      m['result_pick'] as String?);

  final String id, leagueId, league, home, away, stadium, status;
  final DateTime kickoff;
  final String? result;

  bool get finished => status == 'FINISHED';

  /// Picks close at kick-off, whatever the stored status says.
  bool locked(DateTime now) => status != 'SCHEDULED' || !kickoff.isAfter(now);
}

class Player {
  Player(this.uid, this.name, this.points, this.streak);
  final String uid, name;
  final int points, streak;
}

class Post {
  Post(this.id, this.authorId, this.author, this.text, this.likes, this.liked, this.at);
  final String id, authorId, author, text;
  final int likes;
  final bool liked;
  final DateTime at;
}

class Prediction {
  Prediction(this.matchId, this.pick, this.status, this.at);
  final String matchId, pick, status;
  final DateTime at;
}

DateTime _time(Object? value) => value is Timestamp ? value.toDate() : DateTime.now();

class Repository {
  Repository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  static String _day(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);

  /// Matches still open for picks come first, soonest at the top; then the
  /// started and finished ones, latest at the top.
  static int _order(Match a, Match b, DateTime now) {
    final closed = a.locked(now);
    if (closed != b.locked(now)) return closed ? 1 : -1;
    return closed ? b.kickoff.compareTo(a.kickoff) : a.kickoff.compareTo(b.kickoff);
  }

  /// The newest daily bundle. Each one covers the next few days, and today's
  /// appears only once the sync job has run.
  Future<List<Match>> matches({DateTime? now}) async {
    final today = now ?? DateTime.now();
    for (var back = 0; back < 4; back++) {
      final doc = await _db.collection('daily_bundles').doc(_day(today.subtract(Duration(days: back)))).get();
      final list = doc.data()?['fixtures'] as List<dynamic>?;
      if (list == null || list.isEmpty) continue;
      return [for (final m in list) Match.fromMap(Map<String, dynamic>.from(m as Map))]
        ..removeWhere((m) => m.kickoff.isBefore(today.subtract(const Duration(hours: 36))))
        ..sort((a, b) => _order(a, b, today));
    }
    return [];
  }

  Future<List<Prediction>> predictions(String uid) async {
    final snap = await _db.collection('predictions').where('userId', isEqualTo: uid).get();
    return [
      for (final d in snap.docs)
        Prediction(d['fixtureId'] as String, d['pick'] as String, d.data()['status'] as String? ?? 'PENDING',
            _time(d.data()['createdAt']))
    ]..sort((a, b) => b.at.compareTo(a.at));
  }

  Future<void> savePrediction(String uid, String matchId, String pick, {required bool isNew}) async {
    final ref = _db.collection('predictions').doc('${matchId}_$uid');
    if (isNew) {
      await ref.set({
        'fixtureId': matchId,
        'userId': uid,
        'pick': pick,
        'status': 'PENDING',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.update({'pick': pick, 'createdAt': FieldValue.serverTimestamp()});
    }
  }

  /// Creates the public profile once. No e-mail address goes into it: the
  /// collection is readable by everyone for the ranking.
  Future<void> ensureProfile(String uid, String name) async {
    final ref = _db.collection('users').doc(uid);
    if ((await ref.get()).exists) return;
    await ref.set({
      'uid': uid,
      'displayName': name,
      'country': 'GLOBAL',
      'totalPoints': 0,
      'currentStreak': 0,
      'bestStreak': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Player _player(String id, Map<String, dynamic> d) => Player(
      id,
      d['displayName'] as String? ?? 'Player',
      (d['totalPoints'] as num?)?.toInt() ?? 0,
      (d['currentStreak'] as num?)?.toInt() ?? 0);

  Future<Player?> player(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.exists ? _player(doc.id, doc.data()!) : null;
  }

  Future<List<Player>> ranking() async {
    final snap = await _db.collection('users').orderBy('totalPoints', descending: true).limit(50).get();
    return [for (final d in snap.docs) _player(d.id, d.data())]..removeWhere((p) => p.points <= 0);
  }

  Future<List<Post>> posts(String? uid) async {
    final snap = await _db.collection('feed_posts').orderBy('createdAt', descending: true).limit(40).get();
    return [
      for (final d in snap.docs)
        Post(
            d.id,
            d.data()['authorId'] as String? ?? '',
            d.data()['authorName'] as String? ?? 'Player',
            d.data()['text'] as String? ?? '',
            (d.data()['likesCount'] as num?)?.toInt() ?? 0,
            (d.data()['likedBy'] as List<dynamic>? ?? const []).contains(uid),
            _time(d.data()['createdAt']))
    ];
  }

  Future<void> publish(String uid, String name, String text) => _db.collection('feed_posts').add({
        'authorId': uid,
        'authorName': name,
        'authorPhoto': '',
        'text': text,
        'region': 'GLOBAL',
        'attachedPick': null,
        'likesCount': 0,
        'likedBy': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> like(String postId, String uid, bool liked) => _db.collection('feed_posts').doc(postId).update({
        'likesCount': FieldValue.increment(liked ? 1 : -1),
        'likedBy': liked ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid]),
      });

  Future<void> deletePost(String postId) => _db.collection('feed_posts').doc(postId).delete();

  /// Removes everything this user owns.
  Future<void> deleteAll(String uid) async {
    final predictions = await _db.collection('predictions').where('userId', isEqualTo: uid).get();
    final posts = await _db.collection('feed_posts').where('authorId', isEqualTo: uid).get();
    for (final doc in [...predictions.docs, ...posts.docs]) {
      await doc.reference.delete();
    }
    final liked = await _db.collection('feed_posts').where('likedBy', arrayContains: uid).get();
    for (final doc in liked.docs) {
      await like(doc.id, uid, false);
    }
    await _db.collection('users').doc(uid).delete();
  }
}
