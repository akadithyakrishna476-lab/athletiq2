import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/athlete_profile_models.dart';
import 'api_service.dart';
import 'auth_service.dart';

class DashboardService {
  DashboardService({
    ApiService? apiService,
    AuthService? authService,
    FirebaseFirestore? firestore,
  })  : _api = apiService ?? ApiService(),
        _auth = authService ?? AuthService(),
        _db = firestore ?? FirebaseFirestore.instance;

  final ApiService _api;
  final AuthService _auth;
  final FirebaseFirestore _db;

  Future<ProfileCompletionSummary> getProfileCompletion(String uid) async {
    final token = await _auth.getIdToken();
    try {
      final res = await _api.getJson(
        '/api/profile/completion',
        bearerToken: token,
      );
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        return ProfileCompletionSummary.fromJson(data);
      }
    } catch (_) {
      // Fallback to Firestore calculation
    }

    final anthroSnap = await _db
        .collection('anthropometric_profiles')
        .where('uid', isEqualTo: uid)
        .limit(1)
        .get();
    final fitnessSnap = await _db
        .collection('fitness_assessments')
        .where('uid', isEqualTo: uid)
        .get();
    final perfSnap = await _db
        .collection('event_performance')
        .where('uid', isEqualTo: uid)
        .limit(1)
        .get();

    final anthroPct = anthroSnap.docs.isNotEmpty ? 100 : 0;
    final categories = fitnessSnap.docs
        .map((d) => d.data()['category'] as String?)
        .whereType<String>()
        .toSet();
    final fitnessPct =
        fitnessSnap.docs.isNotEmpty ? ((categories.length / 5) * 100).round().clamp(0, 100) : 0;
    final perfPct = perfSnap.docs.isNotEmpty ? 100 : 0;
    final overallPct = ((anthroPct + fitnessPct + perfPct) / 3).round();

    String statusFor(int pct) {
      if (pct >= 100) return 'Completed';
      if (pct > 0) return 'In Progress';
      return 'Not Started';
    }

    return ProfileCompletionSummary(
      anthropometricPercentage: anthroPct,
      anthropometricStatus: statusFor(anthroPct),
      fitnessPercentage: fitnessPct,
      fitnessStatus: statusFor(fitnessPct),
      performancePercentage: perfPct,
      performanceStatus: statusFor(perfPct),
      overallPercentage: overallPct,
    );
  }
}
