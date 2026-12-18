import 'package:material_ui/material_ui.dart';

import '../models/athlete_onboarding_data.dart';
import '../models/athlete_profile_models.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../services/firestore_service.dart';
import '../services/performance_service.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';
import 'onboarding/athlete_onboarding_screen.dart';
import 'performance/performance_profile_screen.dart';

/// Main athlete dashboard with 5-tab navigation and live Firestore/FastAPI data.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.athleteData,
    this.authService,
    this.firestoreService,
  });

  final AthleteOnboardingData athleteData;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DashboardService _dashboardService = DashboardService();
  final PerformanceService _perfService = PerformanceService();

  int _currentIndex = 0;
  bool _isLoading = true;
  ProfileCompletionSummary _completion = const ProfileCompletionSummary();
  EventPerformanceProfile? _performance;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    final uid = widget.athleteData.uid;
    try {
      final results = await Future.wait([
        _dashboardService.getProfileCompletion(uid),
        _perfService.getLatestPerformance(uid),
      ]);
      if (!mounted) return;
      setState(() {
        _completion = results[0] as ProfileCompletionSummary;
        _performance = results[1] as EventPerformanceProfile?;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogout() async {
    final auth = widget.authService ?? AuthService();
    try {
      await auth.signOut();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          authService: widget.authService,
          firestoreService: widget.firestoreService,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.darkNavy, AppColors.navySurface],
          ),
        ),
        child: SafeArea(
          child: IndexedStack(
            index: _currentIndex,
            children: [
              _buildHomeTab(),
              _buildModulesTab(),
              _buildTrainingTab(),
              _buildProgressTab(),
              _buildProfileTab(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.darkNavy,
        selectedItemColor: AppColors.electricBlueBright,
        unselectedItemColor: AppColors.hintWhite,
        selectedFontSize: 12,
        unselectedFontSize: 11.5,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Modules',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.directions_run_rounded),
            label: 'Training',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart_rounded),
            label: 'Progress',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final displayName = widget.athleteData.fullName.trim().isNotEmpty
        ? widget.athleteData.fullName.trim()
        : 'Athlete';

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      color: AppColors.electricBlueBright,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(displayName),
            const SizedBox(height: 18),
            _buildProfileOverviewCard(),
            const SizedBox(height: 16),
            _buildTodaysTrainingCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String displayName) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.electricBlueBright, AppColors.electricBlue],
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.bolt_rounded, color: AppColors.white, size: 28),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, $displayName!',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'Train Smarter. Perform Better.',
                style: TextStyle(color: AppColors.mutedWhite, fontSize: 13),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No new notifications.')),
            );
          },
          icon: const Icon(Icons.notifications_none_rounded, color: AppColors.white),
        ),
        IconButton(
          tooltip: 'Logout',
          onPressed: _handleLogout,
          icon: const Icon(Icons.logout_rounded, color: AppColors.mutedWhite),
        ),
      ],
    );
  }

  Widget _buildProfileOverviewCard() {
    return _sectionCard(
      title: 'Athlete Profile Overview',
      trailing: Text(
        _isLoading ? '...' : '${_completion.overallPercentage}%',
        style: const TextStyle(
          color: AppColors.electricBlueBright,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _completion.overallPercentage / 100.0,
              minHeight: 8,
              backgroundColor: AppColors.inputFill,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.electricBlueBright,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _statusRow('Anthropometric Profile', _completion.anthropometricStatus),
          const SizedBox(height: 6),
          _statusRow('Fitness Assessment Profile', _completion.fitnessStatus),
          const SizedBox(height: 6),
          _statusRow('Event & Performance Profile', _completion.performanceStatus),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AthleteOnboardingScreen(
                    athleteData: widget.athleteData,
                    authService: widget.authService,
                    firestoreService: widget.firestoreService,
                  ),
                ),
              );
              _loadDashboardData();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.electricBlue,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Continue Profile'),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(String label, String status) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.mutedWhite, fontSize: 13.5)),
        Text(
          status,
          style: TextStyle(
            color: status == 'Completed'
                ? AppColors.electricBlueBright
                : AppColors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTodaysTrainingCard() {
    return _sectionCard(
      title: "Today's Training",
      child: const Text(
        'No training plan scheduled for today. Complete your athlete profiles to unlock personalized training.',
        style: TextStyle(color: AppColors.mutedWhite, fontSize: 13.5, height: 1.4),
      ),
    );
  }

  Widget _buildPerformanceOverviewCard() {
    final p = _performance;
    return _sectionCard(
      title: 'Performance Overview',
      trailing: TextButton(
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  PerformanceProfileScreen(uid: widget.athleteData.uid),
            ),
          );
          _loadDashboardData();
        },
        child: const Text('Open', style: TextStyle(color: AppColors.electricBlueBright)),
      ),
      child: p == null
          ? const Text(
              'No athletics event or performance records saved yet.',
              style: TextStyle(color: AppColors.mutedWhite, fontSize: 13.5),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statusRow('Primary Event', p.primaryEvent),
                const SizedBox(height: 6),
                _statusRow(
                  'Personal Best',
                  p.personalBest != null ? '${p.personalBest} ${p.unit}' : '—',
                ),
                const SizedBox(height: 6),
                _statusRow(
                  'Latest Performance',
                  p.latestPerformance != null
                      ? '${p.latestPerformance} ${p.unit}'
                      : '—',
                ),
              ],
            ),
    );
  }

  Widget _buildModulesTab() {
    return AthleteOnboardingScreen(
      athleteData: widget.athleteData,
      authService: widget.authService,
      firestoreService: widget.firestoreService,
    );
  }

  Widget _buildTrainingTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Training',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _buildTodaysTrainingCard(),
      ],
    );
  }

  Widget _buildProgressTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Progress',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _buildProfileOverviewCard(),
        const SizedBox(height: 16),
        _buildPerformanceOverviewCard(),
      ],
    );
  }

  Widget _buildProfileTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Athlete Profile',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: widget.athleteData.fullName.isNotEmpty
              ? widget.athleteData.fullName
              : 'AthletiQ Athlete',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _statusRow('Email', widget.athleteData.email),
              const SizedBox(height: 6),
              _statusRow('Gender', widget.athleteData.gender ?? 'Not specified'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _handleLogout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.errorRed,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.inputBorder.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

}
