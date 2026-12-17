import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

/// Starter service for Firebase Storage in AthletiQ.
///
/// Prepared for uploading and retrieving athlete images and training videos.
class StorageService {
  StorageService({FirebaseStorage? storage}) : _storageOverride = storage;

  final FirebaseStorage? _storageOverride;

  FirebaseStorage get _storage => _storageOverride ?? FirebaseStorage.instance;

  /// Uploads an athlete image [file] under `athletes/<userId>/images/<fileName>`
  /// and returns its download URL.
  Future<String> uploadAthleteImage({
    required String userId,
    required File file,
    required String fileName,
  }) async {
    final ref = _storage.ref('athletes/$userId/images/$fileName');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  /// Uploads an athlete training video [file] under
  /// `athletes/<userId>/videos/<fileName>` and returns its download URL.
  Future<String> uploadAthleteVideo({
    required String userId,
    required File file,
    required String fileName,
  }) async {
    final ref = _storage.ref('athletes/$userId/videos/$fileName');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  /// Retrieves the download URL for a file at [storagePath].
  Future<String> getFileDownloadUrl(String storagePath) {
    return _storage.ref(storagePath).getDownloadURL();
  }

  /// Deletes the file at [storagePath].
  Future<void> deleteFile(String storagePath) {
    return _storage.ref(storagePath).delete();
  }
}
