import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/athlete_onboarding_data.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import 'profile_completion_screen.dart';

/// Full-screen profile creation screen that saves onboarding data to Firestore.
class ProfileGenerationScreen extends StatefulWidget {
  const ProfileGenerationScreen({
    super.key,
    required this.data,
    this.authService,
    this.firestoreService,
    this.minimumAnimationDuration = const Duration(milliseconds: 1800),
  });

  final AthleteOnboardingData data;
  final AuthService? authService;
  final FirestoreService? firestoreService;
  final Duration minimumAnimationDuration;

  @override
  State<ProfileGenerationScreen> createState() =>
      _ProfileGenerationScreenState();
}

class _ProfileGenerationScreenState extends State<ProfileGenerationScreen> {
  static const List<String> _messages = [
    'Understanding your athletic background.',
    'Organising your athlete details.',
    'Preparing your athletic profile.',
  ];

  late final FirestoreService _firestoreService =
      widget.firestoreService ?? FirestoreService();

  Timer? _messageTimer;
  int _messageIndex = 0;
  bool _isSaving = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startSavingProfile();
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    super.dispose();
  }

  void _startMessageRotation() {
    _messageTimer?.cancel();
    final stepMs = (widget.minimumAnimationDuration.inMilliseconds / 3)
        .round()
        .clamp(100, 1200);
    _messageTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      if (!mounted || !_isSaving) {
        timer.cancel();
        return;
      }
      if (_messageIndex < _messages.length - 1) {
        setState(() {
          _messageIndex++;
        });
      }
    });
  }

  Future<void> _startSavingProfile() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _messageIndex = 0;
    });

    _startMessageRotation();

    try {
      final saveFuture = _firestoreService.saveCompleteOnboardingProfile(
        widget.data,
      );
      final minDelayFuture = widget.minimumAnimationDuration > Duration.zero
          ? Future<void>.delayed(widget.minimumAnimationDuration)
          : Future<void>.value();

      await Future.wait([saveFuture, minDelayFuture]);
    } on FirebaseException catch (e) {
      _messageTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage =
            'Could not save your profile (${e.message ?? e.code}). Your answers are still safe—please retry.';
      });
      return;
    } catch (_) {
      _messageTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage =
            'Could not save your athletic profile. Please check your internet connection and try again.';
      });
      return;
    }

    _messageTimer?.cancel();
    if (!mounted) return;

    widget.data.onboardingStatus = 'completed';

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ProfileCompletionScreen(
          data: widget.data,
          authService: widget.authService,
          firestoreService: _firestoreService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.darkNavy,
                AppColors.navySurface,
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppColors.cardNavy,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.inputBorder.withValues(alpha: 0.75),
                      ),
                    ),
                    child: _isSaving
                        ? _buildGeneratingContent()
                        : _buildErrorContent(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGeneratingContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 112,
              height: 112,
              child: CircularProgressIndicator(
                strokeWidth: 4.5,
                backgroundColor: AppColors.inputBorder.withValues(alpha: 0.5),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.electricBlueBright,
                ),
              ),
            ),
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.electricBlueBright,
                    AppColors.electricBlue,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.electricBlue.withValues(alpha: 0.35),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: const Icon(
                Icons.directions_run_rounded,
                color: AppColors.white,
                size: 42,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          'Creating Your Athletic Profile...',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: Text(
            _messages[_messageIndex],
            key: ValueKey<int>(_messageIndex),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.electricBlueBright,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.errorRed.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.errorRed.withValues(alpha: 0.6),
            ),
          ),
          child: const Icon(
            Icons.cloud_off_rounded,
            color: AppColors.errorRed,
            size: 36,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Profile Save Failed',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _errorMessage ??
              'Could not save your profile right now. Your answers are preserved.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.mutedWhite,
            fontSize: 14,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _startSavingProfile,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.electricBlue,
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Retry Saving Profile',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.white,
              side: const BorderSide(color: AppColors.inputBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Back to Edit',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
