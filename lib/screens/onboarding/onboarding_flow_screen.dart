import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/athlete_onboarding_data.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import 'onboarding_steps.dart';
import 'profile_generation_screen.dart';

/// Multi-step conversational onboarding flow collecting 6 athlete questions.
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.initialData,
    this.initialStep = 0,
    this.authService,
    this.firestoreService,
  });

  final AthleteOnboardingData initialData;
  final int initialStep;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  late final AthleteOnboardingData _data = AthleteOnboardingData(
    uid: widget.initialData.uid,
    fullName: widget.initialData.fullName,
    email: widget.initialData.email,
    dateOfBirth: widget.initialData.dateOfBirth,
    gender: widget.initialData.gender,
    weightKg: widget.initialData.weightKg,
    heightCm: widget.initialData.heightCm,
    athleticGoals: widget.initialData.athleticGoals,
    mainGoal: widget.initialData.mainGoal,
    onboardingStatus: widget.initialData.onboardingStatus,
    hasProfileCreatedAt: widget.initialData.hasProfileCreatedAt,
  );

  late final FirestoreService _firestoreService =
      widget.firestoreService ?? FirestoreService();

  late final TextEditingController _nameController =
      TextEditingController(text: _data.fullName);
  late final TextEditingController _mainGoalController =
      TextEditingController(text: _data.mainGoal);

  late int _currentStep = widget.initialStep.clamp(
    0,
    AthleteOnboardingData.totalSteps - 1,
  );
  late final PageController _pageController = PageController(
    initialPage: _currentStep,
  );

  @override
  void dispose() {
    _nameController.dispose();
    _mainGoalController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool get _isCurrentStepValid {
    switch (_currentStep) {
      case 0:
        return _data.fullName.trim().length >= 2;
      case 1:
        return _data.dateOfBirth != null;
      case 2:
        return _data.gender != null && _data.gender!.isNotEmpty;
      case 3:
        return _data.weightKg > 0;
      case 4:
        return _data.heightCm > 0;
      case 5:
        // Goals and personal goal text are optional.
        return true;
      default:
        return false;
    }
  }

  void _syncTextControllersToData() {
    _data.fullName = _nameController.text.trim();
    _data.mainGoal = _mainGoalController.text.trim();
  }

  void _savePartialInBackground() {
    _syncTextControllersToData();
    unawaited(
      _firestoreService
          .savePartialOnboardingProgress(_data)
          .catchError((Object _) {}),
    );
  }

  Future<void> _handleBack() async {
    FocusScope.of(context).unfocus();
    _syncTextControllersToData();

    if (_currentStep > 0) {
      final previousStep = _currentStep - 1;
      setState(() => _currentStep = previousStep);
      await _pageController.animateToPage(
        previousStep,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleNext() async {
    if (!_isCurrentStepValid) return;

    FocusScope.of(context).unfocus();
    _syncTextControllersToData();

    if (_currentStep < AthleteOnboardingData.totalSteps - 1) {
      _savePartialInBackground();
      final nextStep = _currentStep + 1;
      setState(() => _currentStep = nextStep);
      await _pageController.animateToPage(
        nextStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    // Final step completed: proceed to Profile Generation screen where the
    // complete profile is saved to Cloud Firestore before showing completion.
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileGenerationScreen(
          data: _data,
          authService: widget.authService,
          firestoreService: _firestoreService,
        ),
      ),
    );
  }

  Widget _buildStepPage(int index) {
    Widget content;
    switch (index) {
      case 0:
        content = NameStepView(
          controller: _nameController,
          onChanged: (value) {
            setState(() {
              _data.fullName = value.trim();
            });
          },
          onSubmitted: _handleNext,
        );
      case 1:
        content = DateOfBirthStepView(
          selectedDate: _data.dateOfBirth,
          onDateSelected: (date) {
            setState(() {
              _data.dateOfBirth = date;
            });
          },
        );
      case 2:
        content = GenderStepView(
          selectedGender: _data.gender,
          onSelected: (gender) {
            setState(() {
              _data.gender = gender;
            });
          },
        );
      case 3:
        content = WeightStepView(
          weightKg: _data.weightKg,
          onChanged: (weight) {
            setState(() {
              _data.weightKg = weight;
            });
          },
        );
      case 4:
        content = HeightStepView(
          heightCm: _data.heightCm,
          onChanged: (height) {
            setState(() {
              _data.heightCm = height;
            });
          },
        );
      case 5:
        content = GoalsStepView(
          selectedGoals: _data.athleticGoals,
          mainGoalController: _mainGoalController,
          onToggleGoal: (goal) {
            setState(() {
              if (_data.athleticGoals.contains(goal)) {
                _data.athleticGoals.remove(goal);
              } else {
                _data.athleticGoals.add(goal);
              }
            });
          },
          onMainGoalChanged: (value) {
            _data.mainGoal = value.trim();
          },
        );
      default:
        content = const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth > 600 ? 32.0 : 20.0;
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 12,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: content,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalSteps = AthleteOnboardingData.totalSteps;
    final progress = (_currentStep + 1) / totalSteps;

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentStep > 0) {
          _handleBack();
        }
      },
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
            child: Column(
              children: [
                _buildTopBar(
                  stepNumber: _currentStep + 1,
                  totalSteps: totalSteps,
                  progress: progress,
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: totalSteps,
                    itemBuilder: (_, index) => _buildStepPage(index),
                  ),
                ),
                _buildBottomNextBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required int stepNumber,
    required int totalSteps,
    required double progress,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: _handleBack,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: progress),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) {
                      return LinearProgressIndicator(
                        value: value,
                        minHeight: 8,
                        backgroundColor: AppColors.cardNavy,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.electricBlue,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.cardNavy,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.inputBorder),
                ),
                child: Text(
                  '$stepNumber/$totalSteps',
                  style: const TextStyle(
                    color: AppColors.electricBlueBright,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNextBar() {
    final isEnabled = _isCurrentStepValid;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: isEnabled ? _handleNext : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.electricBlue,
                disabledBackgroundColor:
                    AppColors.inputBorder.withValues(alpha: 0.45),
                foregroundColor: AppColors.white,
                disabledForegroundColor: AppColors.hintWhite,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'NEXT',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
