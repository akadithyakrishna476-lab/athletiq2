import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../models/athlete_registration.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/registration_service.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';

/// Registration screen for creating a new AthletiQ athlete account.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.authService,
    this.firestoreService,
    this.registrationService,
  });

  final AuthService? authService;
  final FirestoreService? firestoreService;
  final RegistrationService? registrationService;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _dobController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();
  late final FirestoreService _firestoreService =
      widget.firestoreService ?? FirestoreService();

  DateTime? _selectedDob;
  String? _selectedGender;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  // Tracks a Firebase Auth account that succeeded before backend profile creation
  // failed, so retrying saves the profile without creating a duplicate Auth user.
  String? _pendingProfileUid;
  AthleteRegistrationRequest? _pendingRequest;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    if (_isLoading || _pendingProfileUid != null) return;
    FocusScope.of(context).unfocus();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final defaultInitial = DateTime(now.year - 20, now.month, now.day);
    final initialDate = _selectedDob != null && !_selectedDob!.isAfter(today)
        ? _selectedDob!
        : defaultInitial;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1920, 1, 1),
      lastDate: today,
      helpText: 'SELECT DATE OF BIRTH',
      builder: (dialogContext, child) {
        return Theme(
          data: Theme.of(dialogContext).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.electricBlue,
              onPrimary: AppColors.white,
              surface: AppColors.cardNavy,
              onSurface: AppColors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: AppColors.cardNavy,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null && mounted) {
      final normalized = DateTime(picked.year, picked.month, picked.day);
      setState(() {
        _selectedDob = normalized;
        _dobController.text =
            AthleteRegistrationRequest.formatDisplayDate(normalized);
      });
    }
  }

  Future<void> _handleRegister() async {
    if (_isLoading) return;

    if (_pendingProfileUid != null) {
      await _retrySavingPendingProfile();
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final dob = _selectedDob;
    if (dob == null) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final request = AthleteRegistrationRequest(
      fullName: fullName,
      email: email,
      dateOfBirth: dob,
      gender: _selectedGender,
    );

    String? createdUid;
    try {
      createdUid = await _authService.createAccountWithEmail(
        email: email,
        password: password,
        fullName: fullName,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = _mapAuthException(e);
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to create your account right now. Please try again.';
      });
      return;
    }

    await _saveProfileAndFinish(
      uid: createdUid,
      request: request,
    );
  }

  Future<void> _retrySavingPendingProfile() async {
    final uid = _pendingProfileUid;
    final request = _pendingRequest;
    if (uid == null || request == null) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    await _saveProfileAndFinish(
      uid: uid,
      request: request,
    );
  }

  Future<void> _saveProfileAndFinish({
    required String uid,
    required AthleteRegistrationRequest request,
  }) async {
    late final AthleteRegistrationResponse profileResponse;
    try {
      final canonicalEmail =
          (_authService.currentUserEmail?.trim().isNotEmpty == true)
              ? _authService.currentUserEmail!.trim()
              : request.email.trim();

      profileResponse = await _firestoreService.registerAthleteProfile(
        uid: uid,
        fullName: request.fullName,
        email: canonicalEmail,
        dateOfBirth: request.dateOfBirth,
        gender: request.gender,
      );
    } on FirebaseException catch (e) {
      debugPrint('Firestore profile save failed [${e.code}]: ${e.message}');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _pendingProfileUid = uid;
        _pendingRequest = request;
        _errorMessage =
            'Your account was created, but saving your athlete profile failed: ${_mapFirestoreException(e)} Please tap Retry Saving Profile.';
      });
      return;
    } catch (e) {
      debugPrint('Unexpected profile save error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _pendingProfileUid = uid;
        _pendingRequest = request;
        _errorMessage =
            'Your account was created, but saving your athlete profile failed. Please check your connection and tap Retry Saving Profile.';
      });
      return;
    }

    try {
      await _authService.signOut();
    } catch (_) {
      // Non-fatal: user will still be directed to LoginScreen.
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _pendingProfileUid = null;
      _pendingRequest = null;
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${profileResponse.message}. Please log in.'),
          backgroundColor: AppColors.electricBlue,
        ),
      );

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          authService: _authService,
          firestoreService: _firestoreService,
        ),
      ),
      (_) => false,
    );
  }

  void _navigateToLogin() {
    if (_isLoading) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginScreen(
            authService: widget.authService,
            firestoreService: widget.firestoreService,
          ),
        ),
      );
    }
  }

  String _mapFirestoreException(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'Firestore permission denied. Please ensure you are signed in.';
      case 'unavailable':
      case 'network-request-failed':
        return 'Network unavailable. Please check your internet connection.';
      case 'unauthenticated':
        return 'Authentication session expired. Please try again.';
      case 'already-exists':
        return e.message ?? 'Profile already exists for this account.';
      default:
        final message = e.message?.trim();
        if (message != null && message.isNotEmpty) {
          return message;
        }
        return 'Unable to save profile to Firestore.';
    }
  }

  String _mapAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Please log in.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Email/password registration is not enabled for this app.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        final message = e.message?.trim();
        if (message != null && message.isNotEmpty) {
          return message;
        }
        return 'Registration failed. Please try again.';
    }
  }

  InputDecoration _buildInputDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final borderRadius = BorderRadius.circular(14);

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.hintWhite),
      filled: true,
      fillColor: AppColors.inputFill,
      prefixIcon: Icon(prefixIcon, color: AppColors.electricBlueBright),
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.inputBorder),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(
          color: AppColors.inputBorder.withValues(alpha: 0.5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.electricBlue, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.errorRed, width: 1.8),
      ),
      errorStyle: const TextStyle(color: AppColors.errorRed),
    );
  }

  Widget _buildFieldBlock({
    required String label,
    required Widget field,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.mutedWhite,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        field,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPendingProfile = _pendingProfileUid != null;
    final fieldsEnabled = !_isLoading && !hasPendingProfile;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.darkNavy,
        foregroundColor: AppColors.white,
        elevation: 0,
        title: const Text(
          'Create Account',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
                  constraints.maxWidth > 600 ? 32.0 : 24.0;

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 16,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 32).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(),
                          const SizedBox(height: 24),
                          _buildRegisterCard(
                            fieldsEnabled: fieldsEnabled,
                            hasPendingProfile: hasPendingProfile,
                          ),
                          const SizedBox(height: 20),
                          _buildLoginPrompt(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.electricBlueBright,
                AppColors.electricBlue,
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.electricBlue.withValues(alpha: 0.32),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.bolt_rounded,
            color: AppColors.white,
            size: 34,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Join AthletiQ',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Create your athlete profile to unlock anthropometric and fitness tracking.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.mutedWhite,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterCard({
    required bool fieldsEnabled,
    required bool hasPendingProfile,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.inputBorder.withValues(alpha: 0.75),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildFieldBlock(
              label: 'Full Name',
              field: TextFormField(
                controller: _fullNameController,
                enabled: fieldsEnabled,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: AppColors.white),
                cursorColor: AppColors.electricBlueBright,
                decoration: _buildInputDecoration(
                  hint: 'Enter your full name',
                  prefixIcon: Icons.person_outline_rounded,
                ),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.isEmpty) {
                    return 'Please enter your full name';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldBlock(
              label: 'Email Address',
              field: TextFormField(
                controller: _emailController,
                enabled: fieldsEnabled,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: AppColors.white),
                cursorColor: AppColors.electricBlueBright,
                decoration: _buildInputDecoration(
                  hint: 'Enter your email address',
                  prefixIcon: Icons.email_outlined,
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) {
                    return 'Please enter your email address';
                  }
                  if (!_emailRegex.hasMatch(email)) {
                    return 'Please enter a valid email address';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldBlock(
              label: 'Date of Birth',
              field: TextFormField(
                controller: _dobController,
                enabled: fieldsEnabled,
                readOnly: true,
                showCursor: false,
                onTap: fieldsEnabled ? _pickDateOfBirth : null,
                style: const TextStyle(color: AppColors.white),
                decoration: _buildInputDecoration(
                  hint: 'DD/MM/YYYY',
                  prefixIcon: Icons.calendar_today_outlined,
                  suffixIcon: IconButton(
                    tooltip: 'Select date of birth',
                    onPressed: fieldsEnabled ? _pickDateOfBirth : null,
                    icon: const Icon(
                      Icons.date_range_outlined,
                      color: AppColors.mutedWhite,
                    ),
                  ),
                ),
                validator: (_) {
                  final dob = _selectedDob;
                  if (dob == null) {
                    return 'Please select your date of birth';
                  }
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  if (dob.isAfter(today)) {
                    return 'Date of birth cannot be in the future';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldBlock(
              label: 'Gender (Optional)',
              field: DropdownButtonFormField<String>(
                initialValue: _selectedGender,
                isExpanded: true,
                dropdownColor: AppColors.cardNavy,
                iconEnabledColor: AppColors.mutedWhite,
                iconDisabledColor: AppColors.hintWhite,
                style: const TextStyle(color: AppColors.white, fontSize: 16),
                hint: const Text(
                  'Select gender',
                  style: TextStyle(color: AppColors.hintWhite),
                ),
                decoration: _buildInputDecoration(
                  hint: 'Select gender',
                  prefixIcon: Icons.wc_rounded,
                ),
                items: AthleteRegistrationRequest.allowedGenders
                    .map(
                      (gender) => DropdownMenuItem<String>(
                        value: gender,
                        child: Text(gender),
                      ),
                    )
                    .toList(),
                onChanged: fieldsEnabled
                    ? (value) {
                        setState(() {
                          _selectedGender = value;
                        });
                      }
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldBlock(
              label: 'Password',
              field: TextFormField(
                controller: _passwordController,
                enabled: fieldsEnabled,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: AppColors.white),
                cursorColor: AppColors.electricBlueBright,
                decoration: _buildInputDecoration(
                  hint: 'Minimum 6 characters',
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    tooltip:
                        _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: _isLoading
                        ? null
                        : () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.mutedWhite,
                    ),
                  ),
                ),
                validator: (value) {
                  final password = value ?? '';
                  if (password.isEmpty) {
                    return 'Please enter a password';
                  }
                  if (password.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldBlock(
              label: 'Confirm Password',
              field: TextFormField(
                controller: _confirmPasswordController,
                enabled: fieldsEnabled,
                obscureText: _obscureConfirmPassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _handleRegister(),
                style: const TextStyle(color: AppColors.white),
                cursorColor: AppColors.electricBlueBright,
                decoration: _buildInputDecoration(
                  hint: 'Re-enter your password',
                  prefixIcon: Icons.shield_outlined,
                  suffixIcon: IconButton(
                    tooltip: _obscureConfirmPassword
                        ? 'Show password'
                        : 'Hide password',
                    onPressed: _isLoading
                        ? null
                        : () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.mutedWhite,
                    ),
                  ),
                ),
                validator: (value) {
                  final confirmPassword = value ?? '';
                  if (confirmPassword.isEmpty) {
                    return 'Please confirm your password';
                  }
                  if (confirmPassword != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.errorRed.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.errorRed.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.errorRed,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleRegister,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.electricBlue,
                  disabledBackgroundColor:
                      AppColors.electricBlue.withValues(alpha: 0.5),
                  foregroundColor: AppColors.white,
                  disabledForegroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isLoading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            hasPendingProfile
                                ? 'Saving Profile...'
                                : 'Creating Account...',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hasPendingProfile
                                ? 'Retry Saving Profile'
                                : 'Create Account',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginPrompt() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Already have an account? ',
          style: TextStyle(
            color: AppColors.mutedWhite,
            fontSize: 14,
          ),
        ),
        TextButton(
          onPressed: _isLoading ? null : _navigateToLogin,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.electricBlueBright,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Login',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
