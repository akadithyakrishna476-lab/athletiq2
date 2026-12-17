import 'package:material_ui/material_ui.dart';

import '../models/athlete_onboarding_data.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';

/// Main athlete dashboard shown after completing onboarding or on returning login.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.athleteData,
    this.authService,
    this.firestoreService,
  });

  final AthleteOnboardingData athleteData;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  Future<void> _handleLogout(BuildContext context) async {
    final auth = authService ?? AuthService();
    try {
      await auth.signOut();
    } catch (_) {
      // Proceed to login screen even if sign-out fails.
    }
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          authService: authService,
          firestoreService: firestoreService,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = athleteData.fullName.trim().isNotEmpty
        ? athleteData.fullName.trim()
        : 'Athlete';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.darkNavy,
        foregroundColor: AppColors.white,
        elevation: 0,
        title: const Text(
          'AthletiQ Dashboard',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () => _handleLogout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: AppColors.cardNavy,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.inputBorder.withValues(alpha: 0.75),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.electricBlueBright,
                                  AppColors.electricBlue,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: AppColors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back, $displayName',
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'AthletiQ Athlete',
                                  style: TextStyle(
                                    color: AppColors.electricBlueBright,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.cardNavy,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.inputBorder.withValues(alpha: 0.75),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Athletic Profile',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (athleteData.gender != null)
                            _ProfileRow(
                              label: 'Gender',
                              value: athleteData.gender!,
                            ),
                          _ProfileRow(
                            label: 'Height / Weight',
                            value:
                                '${athleteData.heightCm} cm • ${athleteData.weightKg.toStringAsFixed(1)} kg',
                          ),
                          if (athleteData.mainGoal.trim().isNotEmpty)
                            _ProfileRow(
                              label: 'Personal Goal',
                              value: athleteData.mainGoal.trim(),
                            ),
                        ],
                      ),
                    ),
                    if (athleteData.athleticGoals.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.cardNavy,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color:
                                AppColors.inputBorder.withValues(alpha: 0.75),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Focus Goals',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: athleteData.athleticGoals
                                  .map(
                                    (goal) => Chip(
                                      label: Text(goal),
                                      backgroundColor: AppColors.electricBlue
                                          .withValues(alpha: 0.18),
                                      side: const BorderSide(
                                        color: AppColors.electricBlue,
                                      ),
                                      labelStyle: const TextStyle(
                                        color: AppColors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.mutedWhite,
                fontSize: 13.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
