import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

Future<void> prepareGalleryForPicker() async {
  if (Platform.isIOS || Platform.isAndroid) {
    await Permission.photos.request();
  }
}
