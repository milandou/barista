import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vraie police de l'application : sans elle, les largeurs sont fausses.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final police = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/sfsimple.OTF'))
    ..addFont(rootBundle.load('assets/fonts/sfbold.OTF'));
  await police.load();
  await testMain();
}
