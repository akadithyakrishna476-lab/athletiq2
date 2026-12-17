import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/athlete_onboarding_data.dart';

/// Starter service for Cloud Firestore in AthletiQ.
///
/// Prepared for storing and reading athlete profiles, fitness assessments,
/// training plans, and performance records.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;

  static const String athletesCollection = 'athletes';
  static const String fitnessAssessmentsCollection = 'fitness_assessments';
  static const String trainingPlansCollection = 'training_plans';
  static const String performanceRecordsCollection = 'performance_records';

  CollectionReference<Map<String, dynamic>> get _athletes =>
      _db.collection(athletesCollection);

  CollectionReference<Map<String, dynamic>> _athleteSubcollection(
    String userId,
    String subcollection,
  ) {
    return _athletes.doc(userId).collection(subcollection);
  }

  /// Creates the initial athlete profile document using [uid] as the document ID.
  Future<void> createAthleteProfile({
    required String uid,
    required String fullName,
    required String email,
  }) {
    return _athletes.doc(uid).set({
      'uid': uid,
      'fullName': fullName.trim(),
      'email': email.trim(),
      'onboardingStatus': 'not_started',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Saves partial onboarding answers so incomplete profiles can resume later.
  Future<void> savePartialOnboardingProgress(AthleteOnboardingData data) {
    return _athletes.doc(data.uid).set(
          data.toFirestorePayload(
            status: 'in_progress',
            includeCreatedAt: !data.hasProfileCreatedAt,
          ),
          SetOptions(merge: true),
        );
  }

  /// Saves the completed athlete onboarding profile in `athletes/<uid>`.
  Future<void> saveCompleteOnboardingProfile(AthleteOnboardingData data) {
    return _athletes.doc(data.uid).set(
          data.toFirestorePayload(
            status: 'completed',
            includeCreatedAt: !data.hasProfileCreatedAt,
          ),
          SetOptions(merge: true),
        );
  }

  /// Fetches the athlete profile map for [uid], or `null` if not found.
  Future<Map<String, dynamic>?> getAthleteProfileData(String uid) async {
    final snapshot = await _athletes.doc(uid).get();
    return snapshot.data();
  }

  /// Creates or updates an athlete profile document for [userId].
  Future<void> saveAthleteProfile({
    required String userId,
    required Map<String, dynamic> profileData,
  }) {
    return _athletes.doc(userId).set(
      {
        ...profileData,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Fetches the athlete profile document for [userId].
  Future<DocumentSnapshot<Map<String, dynamic>>> getAthleteProfile(
    String userId,
  ) {
    return _athletes.doc(userId).get();
  }

  /// Adds a fitness assessment entry for [userId].
  Future<DocumentReference<Map<String, dynamic>>> addFitnessAssessment({
    required String userId,
    required Map<String, dynamic> assessmentData,
  }) {
    return _athleteSubcollection(userId, fitnessAssessmentsCollection).add({
      ...assessmentData,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Streams fitness assessments for [userId], newest first.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchFitnessAssessments(
    String userId,
  ) {
    return _athleteSubcollection(userId, fitnessAssessmentsCollection)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Adds a training plan entry for [userId].
  Future<DocumentReference<Map<String, dynamic>>> addTrainingPlan({
    required String userId,
    required Map<String, dynamic> planData,
  }) {
    return _athleteSubcollection(userId, trainingPlansCollection).add({
      ...planData,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Streams training plans for [userId], newest first.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchTrainingPlans(
    String userId,
  ) {
    return _athleteSubcollection(userId, trainingPlansCollection)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Adds a performance record entry for [userId].
  Future<DocumentReference<Map<String, dynamic>>> addPerformanceRecord({
    required String userId,
    required Map<String, dynamic> recordData,
  }) {
    return _athleteSubcollection(userId, performanceRecordsCollection).add({
      ...recordData,
      'recordedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Streams performance records for [userId], newest first.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchPerformanceRecords(
    String userId,
  ) {
    return _athleteSubcollection(userId, performanceRecordsCollection)
        .orderBy('recordedAt', descending: true)
        .snapshots();
  }
}
