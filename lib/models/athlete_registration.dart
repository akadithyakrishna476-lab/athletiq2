/// Request payload and response model for athlete account registration.
class AthleteRegistrationRequest {
  const AthleteRegistrationRequest({
    required this.fullName,
    required this.email,
    required this.dateOfBirth,
    this.gender,
  });

  static const List<String> allowedGenders = [
    'Male',
    'Female',
    'Other',
    'Prefer not to say',
  ];

  final String fullName;
  final String email;
  final DateTime dateOfBirth;
  final String? gender;

  /// Formats [date] as ISO 8601 `YYYY-MM-DD` for backend storage.
  static String formatIsoDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Formats [date] as `DD/MM/YYYY` for display in the registration form.
  static String formatDisplayDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString().padLeft(4, '0');
    return '$day/$month/$year';
  }

  Map<String, dynamic> toJson() {
    final trimmedGender = gender?.trim();
    return {
      'full_name': fullName.trim(),
      'email': email.trim(),
      'date_of_birth': formatIsoDate(dateOfBirth),
      'gender':
          (trimmedGender != null && trimmedGender.isNotEmpty) ? trimmedGender : null,
    };
  }
}

/// Verified athlete profile returned by the FastAPI registration endpoint.
class AthleteRegistrationResponse {
  const AthleteRegistrationResponse({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.dateOfBirth,
    this.gender,
    required this.message,
  });

  final String uid;
  final String fullName;
  final String email;
  final DateTime dateOfBirth;
  final String? gender;
  final String message;

  factory AthleteRegistrationResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackUid,
    required AthleteRegistrationRequest fallbackRequest,
  }) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawDob = data['date_of_birth'] as String?;
    final parsedDob =
        rawDob != null ? DateTime.tryParse(rawDob) : null;

    return AthleteRegistrationResponse(
      uid: (data['uid'] as String?)?.trim().isNotEmpty == true
          ? (data['uid'] as String).trim()
          : fallbackUid,
      fullName: (data['full_name'] as String?)?.trim().isNotEmpty == true
          ? (data['full_name'] as String).trim()
          : fallbackRequest.fullName.trim(),
      email: (data['email'] as String?)?.trim().isNotEmpty == true
          ? (data['email'] as String).trim()
          : fallbackRequest.email.trim(),
      dateOfBirth: parsedDob ?? fallbackRequest.dateOfBirth,
      gender: data['gender'] as String? ?? fallbackRequest.gender,
      message: (json['message'] as String?)?.trim().isNotEmpty == true
          ? (json['message'] as String).trim()
          : 'Athlete profile created successfully',
    );
  }
}
