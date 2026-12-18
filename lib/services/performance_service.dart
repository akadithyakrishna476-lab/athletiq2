import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/athlete_profile_models.dart';
import 'api_service.dart';
import 'auth_service.dart';

class PerformanceService {
  PerformanceService({
    ApiService? apiService,
    AuthService? authService,
    FirebaseFirestore? firestore,
  })  : _api = apiService ?? ApiService(),
        _auth = authService ?? AuthService(),
        _db = firestore ?? FirebaseFirestore.instance;

  final ApiService _api;
  final AuthService _auth;
  final FirebaseFirestore _db;

  static const String _collection = 'event_performance';

  Future<EventPerformanceProfile> savePerformance(
    EventPerformanceProfile profile,
  ) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.postJson(
        '/api/event-performance',
        body: profile.toJson(),
        bearerToken: token,
      );
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        return EventPerformanceProfile.fromJson(data);
      }
    } catch (_) {
      // Fallback to Firestore
    }

    final docRef = profile.id.isNotEmpty
        ? _db.collection(_collection).doc(profile.id)
        : _db.collection(_collection).doc();
    await docRef.set({
      'uid': profile.uid,
      ...profile.toJson(),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return EventPerformanceProfile(
      id: docRef.id,
      uid: profile.uid,
      primaryEvent: profile.primaryEvent,
      secondaryEvents: profile.secondaryEvents,
      personalBest: profile.personalBest,
      latestPerformance: profile.latestPerformance,
      targetPerformance: profile.targetPerformance,
      unit: profile.unit,
      trainingExperience: profile.trainingExperience,
      competitions: profile.competitions,
    );
  }

  Future<EventPerformanceProfile?> getLatestPerformance(String uid) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.getJson(
        '/api/event-performance',
        bearerToken: token,
      );
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        return EventPerformanceProfile.fromJson(data);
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
    return EventPerformanceProfile.fromJson({'id': doc.id, ...doc.data()});
  }
}
