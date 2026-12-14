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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting();
  final model = Model(await SharedPreferences.getInstance(), Repository(), Account());
  runApp(MatchPickApp(model));
  WidgetsBinding.instance.addPostFrameCallback((_) => Ads.initialize());
}
