import 'prepare_gallery_stub.dart'
    if (dart.library.io) 'prepare_gallery_io.dart' as impl;

Future<void> prepareGalleryForPicker() => impl.prepareGalleryForPicker();
