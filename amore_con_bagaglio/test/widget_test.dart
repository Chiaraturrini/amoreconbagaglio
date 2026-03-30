import 'dart:io';

import 'package:amore_con_bagaglio/gallery_constants.dart';
import 'package:amore_con_bagaglio/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final Directory dir = Directory.systemTemp.createTempSync('amore_hive_test');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>(kSettingsBoxName);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('app shows home title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MyApp(testBypassAuth: true, useFirebaseCloud: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('Amore con bagaglio'), findsOneWidget);
  });
}
