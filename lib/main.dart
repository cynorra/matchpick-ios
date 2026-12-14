import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'ads.dart';
import 'app.dart';
import 'data.dart';
import 'model.dart';
import 'shots.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting();
  final model = Model(await SharedPreferences.getInstance(), Repository(), Account());
  if (screenshotMode) {
    await model.setLanguage(shotLanguage == 'tr' ? 'tr' : 'en');
    if (shot == 'mine') {
      // Sample picks of a guest, kept on the simulator only.
      final upcoming = (await model.repository.matches()).where((m) => !m.locked(DateTime.now())).take(3).toList();
      for (var i = 0; i < upcoming.length; i++) {
        await model.pick(upcoming[i], const ['1', 'X', '2'][i]);
      }
    }
  }
  runApp(MatchPickApp(model));
  if (screenshotMode) return;
  WidgetsBinding.instance.addPostFrameCallback((_) => Ads.initialize());
}
