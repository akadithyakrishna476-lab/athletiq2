import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/athlete_profile_models.dart';
import 'api_service.dart';
import 'auth_service.dart';

class AnthropometricService {
  AnthropometricService({
    ApiService? apiService,
    AuthService? authService,
    FirebaseFirestore? firestore,
  })  : _api = apiService ?? ApiService(),
        _auth = authService ?? AuthService(),
        _db = firestore ?? FirebaseFirestore.instance;

  final ApiService _api;
  final AuthService _auth;
  final FirebaseFirestore _db;

  static const String _collection = 'anthropometric_profiles';

  Future<AnthropometricProfile> saveProfile(AnthropometricProfile profile) async {
    final currentUid = _auth.currentUser?.uid ?? profile.uid;
    if (currentUid.isEmpty) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unauthenticated',
        message: 'User not authenticated. Please log in again.',
      );
    }
    final token = await _auth.getIdToken();
    try {
      final res = await _api.postJson(
        '/api/anthropometric',
        body: profile.toJson(),
        bearerToken: token,
      );
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        return AnthropometricProfile.fromJson(data);
      }
    } catch (_) {
      // Fallback to direct Firestore write if backend is unreachable.
    }

    final bmi =
        AnthropometricProfile.calculateBmi(profile.weightKg, profile.heightCm);
    final docRef = profile.id.isNotEmpty
        ? _db.collection(_collection).doc(profile.id)
        : _db.collection(_collection).doc();
    await docRef.set({
      'uid': currentUid,
      ...profile.toJson(),
      'status': profile.isDraft ? 'draft' : 'completed',
      'bmi': bmi,
      if (profile.id.isEmpty) 'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return AnthropometricProfile(
      id: docRef.id,
      uid: currentUid,
      athleteName: profile.athleteName,
      age: profile.age,
      gender: profile.gender,
      heightCm: profile.heightCm,
      weightKg: profile.weightKg,
      bmi: bmi,
      sittingHeightCm: profile.sittingHeightCm,
      armSpanCm: profile.armSpanCm,
      armLengthCm: profile.armLengthCm,
      legLengthCm: profile.legLengthCm,
      chestCircumferenceCm: profile.chestCircumferenceCm,
      waistCircumferenceCm: profile.waistCircumferenceCm,
      hipCircumferenceCm: profile.hipCircumferenceCm,
      thighCircumferenceCm: profile.thighCircumferenceCm,
      calfCircumferenceCm: profile.calfCircumferenceCm,
      bicepsCircumferenceCm: profile.bicepsCircumferenceCm,
      forearmCircumferenceCm: profile.forearmCircumferenceCm,
      isDraft: profile.isDraft,
      updatedAt: DateTime.now(),
    );
  }

  Future<AnthropometricProfile?> getLatestProfile(String uid) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.getJson('/api/anthropometric', bearerToken: token);
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        return AnthropometricProfile.fromJson(data);
      }
    } catch (_) {
      // Fallback to Firestore
    }

    final snap = await _db
        .collection(_collection)
        .where('uid', isEqualTo: uid)
        .get();
    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.last;
    return AnthropometricProfile.fromJson({'id': doc.id, ...doc.data()});
  }

  Future<List<AnthropometricProfile>> getHistory(String uid) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.getJson(
        '/api/anthropometric/history',
        bearerToken: token,
      );
      final data = res['data'];
      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map(AnthropometricProfile.fromJson)
            .toList();
      }
    } catch (_) {
      // Fallback to Firestore
    }

    final snap = await _db
        .collection(_collection)
        .where('uid', isEqualTo: uid)
        .get();
    return snap.docs
        .map((d) => AnthropometricProfile.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }
}
