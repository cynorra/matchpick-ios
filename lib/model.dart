import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'data.dart';
import 'strings.dart';

/// The app state the screens share.
class Model extends ChangeNotifier {
  Model(this.prefs, this.repository, this.account) {
    picks = Map<String, String>.from(jsonDecode(prefs.getString('picks') ?? '{}') as Map);
    labels = Map<String, String>.from(jsonDecode(prefs.getString('labels') ?? '{}') as Map);
    blocked = (prefs.getStringList('blocked') ?? const []).toSet();
    languageCode = language;
  }

  final SharedPreferences prefs;
  final Repository repository;
  final Account account;

  late Map<String, String> picks;

  /// Team names of predicted matches, for the history after a match is gone.
  late Map<String, String> labels;
  late Set<String> blocked;

  String get language =>
      prefs.getString('language') ??
      (WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'tr' ? 'tr' : 'en');

  Future<void> setLanguage(String code) async {
    await prefs.setString('language', code);
    languageCode = code;
    notifyListeners();
  }

  String? get uid => account.user?.uid;

  String get playerName {
    final name = account.user?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name.length > 30 ? name.substring(0, 30) : name;
    final id = uid;
    return id == null ? t('guest') : 'Player ${id.substring(0, 4)}';
  }

  /// Stores the pick on the phone, then sends it when signed in.
  /// Returns false when it could not be sent.
  Future<bool> pick(Match match, String choice) async {
    if (match.locked(DateTime.now()) || picks[match.id] == choice) return true;
    final isNew = !picks.containsKey(match.id);
    picks[match.id] = choice;
    labels[match.id] = '${match.home} - ${match.away}';
    await _save();
    notifyListeners();
    final id = uid;
    if (id == null) return true;
    try {
      await repository.savePrediction(id, match.id, choice, isNew: isNew);
      return true;
    } catch (e) {
      debugPrint('Pick not sent: $e');
      return false;
    }
  }

  Future<void> _save() async {
    await prefs.setString('picks', jsonEncode(picks));
    await prefs.setString('labels', jsonEncode(labels));
  }

  /// After sign-in: creates the profile, brings back earlier picks and sends
  /// guest picks for matches that have not started.
  Future<void> syncAfterSignIn() async {
    final id = uid;
    if (id == null) return;
    try {
      await repository.ensureProfile(id, playerName);
      final remote = {for (final p in await repository.predictions(id)) p.matchId: p.pick};
      for (final match in await repository.matches()) {
        final local = picks[match.id];
        if (local != null && !remote.containsKey(match.id) && !match.locked(DateTime.now())) {
          await repository.savePrediction(id, match.id, local, isNew: true);
        }
      }
      picks.addAll(remote);
      await _save();
    } catch (e) {
      debugPrint('Sync failed: $e');
    }
    notifyListeners();
  }

  Future<void> block(String authorId) async {
    blocked.add(authorId);
    await prefs.setStringList('blocked', blocked.toList());
    notifyListeners();
  }

  /// Forgets what belonged to the signed-out or deleted account.
  Future<void> clearPicks() async {
    picks = {};
    labels = {};
    await _save();
    notifyListeners();
  }
}
