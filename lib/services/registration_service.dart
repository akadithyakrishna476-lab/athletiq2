import '../models/athlete_registration.dart';
import 'api_service.dart';

/// Service responsible for registering athlete profiles with the FastAPI backend.
class RegistrationService {
  RegistrationService({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  static const String registerProfileEndpoint = '/api/auth/register-profile';

  final ApiService _apiService;

  /// Sends the athlete's registration profile to FastAPI using a verified Firebase ID token.
  ///
  /// If FastAPI responds with HTTP 401 and [refreshIdToken] is provided, refreshes
  /// the token once and retries automatically.
  Future<AthleteRegistrationResponse> registerProfile({
    required String uid,
    required String idToken,
    required AthleteRegistrationRequest request,
    Future<String?> Function()? refreshIdToken,
  }) async {
    try {
      final json = await _apiService.postJson(
        registerProfileEndpoint,
        body: request.toJson(),
        bearerToken: idToken,
      );
      return AthleteRegistrationResponse.fromJson(
        json,
        fallbackUid: uid,
        fallbackRequest: request,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401 && refreshIdToken != null) {
        final refreshedToken = await refreshIdToken();
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          final retryJson = await _apiService.postJson(
            registerProfileEndpoint,
            body: request.toJson(),
            bearerToken: refreshedToken,
          );
          return AthleteRegistrationResponse.fromJson(
            retryJson,
            fallbackUid: uid,
            fallbackRequest: request,
          );
        }
      }
      rethrow;
    }
  }
}
