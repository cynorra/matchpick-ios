import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:matchpick/account.dart';
import 'package:matchpick/app.dart';
import 'package:matchpick/data.dart';
import 'package:matchpick/model.dart';
import 'package:matchpick/moderation.dart';
import 'package:matchpick/widgets/fx.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixture(String id, DateTime at, {String status = 'SCHEDULED'}) => {
      'id': id,
      'leagueId': 'epl',
      'leagueName': 'Premier League',
      'homeTeamName': 'Home $id',
      'awayTeamName': 'Away $id',
      'stadiumName': 'Ground',
      'matchTimestamp': at.millisecondsSinceEpoch ~/ 1000,
      'status': status,
    };

Future<(FakeFirebaseFirestore, Model)> setUpModel({MockFirebaseAuth? auth}) async {
  SharedPreferences.setMockInitialValues({'language': 'en'});
  final db = FakeFirebaseFirestore();
  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1)).toUtc().toIso8601String().substring(0, 10);
  await db.collection('daily_bundles').doc(yesterday).set({
    'fixtures': [fixture('next', now.add(const Duration(days: 1))), fixture('started', now.subtract(const Duration(hours: 1)))],
  });
  final model = Model(await SharedPreferences.getInstance(), Repository(db), Account(auth: auth ?? MockFirebaseAuth()));
  return (db, model);
}

void main() {
  setUpAll(() {
    ambientMotion = false;
    return initializeDateFormatting();
  });

  test('the latest bundle is used and a started match is closed', () async {
    final (_, model) = await setUpModel();
    final matches = await model.repository.matches();
    expect(matches.map((m) => m.id), ['next', 'started']);
    expect(matches.last.locked(DateTime.now()), isTrue);
    expect(await model.pick(matches.last, '1'), isTrue);
    expect(model.picks, isEmpty);
  });

  test('a signed-in pick is stored once and can be changed', () async {
    final (db, model) = await setUpModel(auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u1234', email: 'a@b.c')));
    final next = (await model.repository.matches()).first;
    await model.pick(next, '1');
    await model.pick(next, 'X');
    final docs = (await db.collection('predictions').get()).docs;
    expect(docs.single.id, 'next_u1234');
    expect(docs.single['pick'], 'X');
    expect(docs.single['status'], 'PENDING');
  });

  test('the public profile has no e-mail address', () async {
    final (db, model) = await setUpModel(auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u1234', email: 'a@b.c')));
    await model.syncAfterSignIn();
    final profile = (await db.collection('users').doc('u1234').get()).data()!;
    expect(profile.containsKey('email'), isFalse);
    expect(profile['totalPoints'], 0);
  });

  test('deleting the account removes picks, posts, likes and the profile', () async {
    final (db, model) = await setUpModel();
    final repo = model.repository;
    await repo.ensureProfile('me', 'Me');
    await repo.savePrediction('me', 'next', '1', isNew: true);
    await repo.publish('me', 'Me', 'my post');
    await repo.publish('you', 'You', 'their post');
    final theirs = (await db.collection('feed_posts').where('authorId', isEqualTo: 'you').get()).docs.single.id;
    await repo.like(theirs, 'me', true);
    await repo.deleteAll('me');
    expect((await db.collection('predictions').get()).docs, isEmpty);
    expect((await db.collection('users').get()).docs, isEmpty);
    final left = (await db.collection('feed_posts').get()).docs.single;
    expect(left['likedBy'], isEmpty);
    expect(left['likesCount'], 0);
  });

  test('moderation', () {
    expect(moderate('Great match tonight'), isNull);
    expect(moderate('siktir git'), 'mod_words');
    expect(moderate('see www.spam.site'), 'mod_spam');
    expect(moderate('a'), 'mod_short');
  });

  testWidgets('a guest sees matches and can predict', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final (_, model) = await setUpModel();
    await tester.pumpWidget(MatchPickApp(model));
    await tester.pumpAndSettle();
    expect(find.text('Home next'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('pick_next_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick_next_2')));
    await tester.pumpAndSettle();
    expect(model.picks, {'next': '2'});
  });
}
