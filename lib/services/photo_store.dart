import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

abstract interface class PhotoSource {
  /// Path of the picture taken or chosen, or null if the person went back.
  Future<String?> pick({required bool camera});

  /// A picture taken just before Android closed the app, if there is one.
  Future<String?> recoverLost();
}

class DevicePhotoSource implements PhotoSource {
  final _picker = ImagePicker();

  @override
  Future<String?> pick({required bool camera}) async =>
      (await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      ))?.path;

  @override
  Future<String?> recoverLost() async =>
      (await _picker.retrieveLostData()).file?.path;
}

/// Keeps order photos in the app's private folder.
class PhotoStore {
  PhotoStore(this.directory);
  final Directory directory;

  File file(String fileName) => File(p.join(directory.path, fileName));

  /// Removes pictures. One that is already gone, or cannot be removed now, is
  /// no reason to stop.
  Future<void> remove(Iterable<String> fileNames) async {
    for (final name in fileNames) {
      try {
        await file(name).delete();
      } on FileSystemException {
        continue;
      }
    }
  }

  /// Copies a picture in and returns its new file name.
  Future<String> add(String sourcePath) async {
    await directory.create(recursive: true);
    final extension = p.extension(sourcePath).toLowerCase();
    final name =
        '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';
    await File(sourcePath).copy(file(name).path);
    return name;
  }
}
