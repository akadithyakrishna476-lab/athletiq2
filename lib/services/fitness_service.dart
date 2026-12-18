import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/athlete_profile_models.dart';
import 'api_service.dart';
import 'auth_service.dart';

class FitnessService {
  FitnessService({
    ApiService? apiService,
    AuthService? authService,
    FirebaseFirestore? firestore,
  })  : _api = apiService ?? ApiService(),
        _auth = authService ?? AuthService(),
        _db = firestore ?? FirebaseFirestore.instance;

  final ApiService _api;
  final AuthService _auth;
  final FirebaseFirestore _db;

  static const String _collection = 'fitness_assessments';

  Future<FitnessAssessmentRecord> saveAssessment(
    FitnessAssessmentRecord record,
  ) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.postJson(
        '/api/fitness-assessment',
        body: record.toJson(),
        bearerToken: token,
      );
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        return FitnessAssessmentRecord.fromJson(data);
      }
    } catch (_) {
      // Fallback to Firestore
    }

    final docRef = _db.collection(_collection).doc();
    await docRef.set({
      'uid': record.uid,
      'category': record.category,
      'test_name': record.testName,
      'result_value': record.resultValue,
      'unit': record.unit,
      'notes': record.notes,
      'assessed_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
    return FitnessAssessmentRecord(
      id: docRef.id,
      uid: record.uid,
      category: record.category,
      testName: record.testName,
      resultValue: record.resultValue,
      unit: record.unit,
      notes: record.notes,
      assessedAt: DateTime.now(),
    );
  }

  Future<List<FitnessAssessmentRecord>> getAssessments(String uid) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.getJson(
        '/api/fitness-assessment',
        bearerToken: token,
      );
      final data = res['data'];
      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map(FitnessAssessmentRecord.fromJson)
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
        .map((d) => FitnessAssessmentRecord.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }
}
