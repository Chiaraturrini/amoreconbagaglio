import 'dart:typed_data';

import 'persisted_gallery_io.dart'
    if (dart.library.html) 'persisted_gallery_web.dart' as impl;

Future<List<Uint8List>> loadPersistedGallery() => impl.loadPersistedGallery();

Future<void> persistGalleryImage(Uint8List bytes) =>
    impl.persistGalleryImage(bytes);
