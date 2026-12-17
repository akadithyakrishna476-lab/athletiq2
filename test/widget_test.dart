import 'package:athletiq/main.dart';
import 'package:athletiq/models/athlete_onboarding_data.dart';
import 'package:athletiq/screens/dashboard_screen.dart';
import 'package:athletiq/screens/login_screen.dart';
import 'package:athletiq/screens/onboarding/onboarding_flow_screen.dart';
import 'package:athletiq/screens/onboarding/onboarding_welcome_screen.dart';
import 'package:athletiq/screens/onboarding/profile_completion_screen.dart';
import 'package:athletiq/screens/onboarding/profile_generation_screen.dart';
import 'package:athletiq/screens/register_screen.dart';
import 'package:athletiq/services/auth_service.dart';
import 'package:athletiq/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuthService extends AuthService {
  final Map<String, String> registeredEmailToUid = {};
  final Map<String, String> emailToName = {};
  String? activeEmail;
  String? activeUid;
  int createCalls = 0;
  int signInCalls = 0;
  int signOutCalls = 0;

  @override
  String? get currentUserDisplayName =>
      activeEmail != null ? emailToName[activeEmail] : null;

  @override
  String? get currentUserEmail => activeEmail;

  @override
  Future<String> createAccountWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    createCalls++;
    final normalized = email.trim().toLowerCase();
    if (registeredEmailToUid.containsKey(normalized)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final uid = 'uid_${registeredEmailToUid.length + 1}';
    registeredEmailToUid[normalized] = uid;
    if (fullName != null) {
      emailToName[normalized] = fullName.trim();
    }
    activeEmail = normalized;
    activeUid = uid;
    return uid;
  }

  @override
  Future<String> signInAndGetUid({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    final normalized = email.trim().toLowerCase();
    final uid = registeredEmailToUid[normalized];
    if (uid == null) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    activeEmail = normalized;
    activeUid = uid;
    return uid;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    activeEmail = null;
    activeUid = null;
  }
}

class _FakeFirestoreService extends FirestoreService {
  final Map<String, Map<String, dynamic>> athletesByUid = {};
  bool shouldFailNextWrite = false;
  int createProfileCalls = 0;
  int saveCompleteCalls = 0;

  @override
  Future<void> createAthleteProfile({
    required String uid,
    required String fullName,
    required String email,
  }) async {
    createProfileCalls++;
    if (shouldFailNextWrite) {
      shouldFailNextWrite = false;
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Temporary network error',
      );
    }
    athletesByUid[uid] = {
      'uid': uid,
      'fullName': fullName.trim(),
      'email': email.trim(),
      'onboardingStatus': 'not_started',
    };
  }

  @override
  Future<Map<String, dynamic>?> getAthleteProfileData(String uid) async {
    return athletesByUid[uid];
  }

  @override
  Future<void> savePartialOnboardingProgress(AthleteOnboardingData data) async {
    athletesByUid[data.uid] = {
      ...athletesByUid[data.uid] ?? <String, dynamic>{},
      ...data.toFirestorePayload(
        status: 'in_progress',
        includeCreatedAt: !data.hasProfileCreatedAt,
      ),
    };
  }

  @override
  Future<void> saveCompleteOnboardingProfile(AthleteOnboardingData data) async {
    saveCompleteCalls++;
    if (shouldFailNextWrite) {
      shouldFailNextWrite = false;
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Temporary network error',
      );
    }
    athletesByUid[data.uid] = {
      ...athletesByUid[data.uid] ?? <String, dynamic>{},
      ...data.toFirestorePayload(
        status: 'completed',
        includeCreatedAt: !data.hasProfileCreatedAt,
      ),
    };
  }
}

Future<void> _pumpRegisterScreen(
  WidgetTester tester, {
  required _FakeAuthService authService,
  required _FakeFirestoreService firestoreService,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RegisterScreen(
                      authService: authService,
                      firestoreService: firestoreService,
                    ),
                  ),
                );
              },
              child: const Text('Open Register'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Open Register'));
  await tester.pumpAndSettle();
}

Future<void> _fillAndSubmitRegistration(
  WidgetTester tester, {
  required String fullName,
  required String email,
  required String password,
  required String confirmPassword,
}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), fullName);
  await tester.enterText(fields.at(1), email);
  await tester.enterText(fields.at(2), password);
  await tester.enterText(fields.at(3), confirmPassword);

  final registerButton = find.widgetWithText(ElevatedButton, 'Register');
  await tester.ensureVisible(registerButton);
  await tester.tap(registerButton);
  await tester.pumpAndSettle();
}

Future<void> _loginWith(
  WidgetTester tester, {
  required _FakeAuthService authService,
  required _FakeFirestoreService firestoreService,
  required String email,
  required String password,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: LoginScreen(
        authService: authService,
        firestoreService: firestoreService,
      ),
    ),
  );

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);

  final loginButton = find.widgetWithText(ElevatedButton, 'Login');
  await tester.ensureVisible(loginButton);
  await tester.tap(loginButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('LoginScreen displays AthletiQ branding and form controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AthletiQApp());

    expect(find.text('AthletiQ'), findsOneWidget);
    expect(find.text('Train Smarter. Perform Better.'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text("Don't have an account? "), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });

  testWidgets('Login validates empty fields and handles invalid credentials', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService();
    final firestoreService = _FakeFirestoreService();

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          firestoreService: firestoreService,
        ),
      ),
    );

    final loginButton = find.widgetWithText(ElevatedButton, 'Login');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pump();

    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'unknown@athletiq.com',
    );
    await tester.enterText(
      find.byType(TextFormField).last,
      'secret123',
    );

    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Invalid email or password. Please check your credentials and try again.',
      ),
      findsOneWidget,
    );
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets('Register button on LoginScreen navigates to RegisterScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AthletiQApp());

    final registerButton = find.text('Register');
    await tester.ensureVisible(registerButton);
    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(find.text('Join AthletiQ'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);
    expect(find.text('Already have an account? '), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('Forgot Password opens informational dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AthletiQApp());

    final forgotButton = find.text('Forgot Password?');
    await tester.ensureVisible(forgotButton);
    await tester.tap(forgotButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Password recovery will be available once backend authentication is integrated.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('LoginScreen renders without overflow on compact Android screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AthletiQApp());
    await tester.pumpAndSettle();

    expect(find.text('AthletiQ'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
  });

  testWidgets(
    'Registration succeeds for multiple new emails, saves Firestore by UID, and blocks duplicate email',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService();

      await _pumpRegisterScreen(
        tester,
        authService: authService,
        firestoreService: firestoreService,
      );
      await _fillAndSubmitRegistration(
        tester,
        fullName: 'Maya Lin',
        email: 'maya@example.com',
        password: 'Password123',
        confirmPassword: 'Password123',
      );

      expect(find.text('Registration successful! Please log in.'), findsOneWidget);
      expect(find.text('Open Register'), findsOneWidget);
      expect(firestoreService.athletesByUid.containsKey('uid_1'), isTrue);
      expect(
        firestoreService.athletesByUid.containsKey('maya@example.com'),
        isFalse,
      );
      expect(firestoreService.athletesByUid['uid_1']?['fullName'], 'Maya Lin');
      expect(
        firestoreService.athletesByUid['uid_1']?['onboardingStatus'],
        'not_started',
      );
      expect(authService.signOutCalls, 1);

      await tester.tap(find.text('Open Register'));
      await tester.pumpAndSettle();
      await _fillAndSubmitRegistration(
        tester,
        fullName: 'Maya Lin',
        email: 'maya@example.com',
        password: 'Password123',
        confirmPassword: 'Password123',
      );

      expect(
        find.text('An account with this email already exists. Please log in.'),
        findsOneWidget,
      );
      expect(firestoreService.athletesByUid.length, 1);

      await _fillAndSubmitRegistration(
        tester,
        fullName: 'Alex Rivera',
        email: 'alex@example.com',
        password: 'StrongPass9',
        confirmPassword: 'StrongPass9',
      );

      expect(find.text('Open Register'), findsOneWidget);
      expect(
        firestoreService.athletesByUid['uid_2']?['fullName'],
        'Alex Rivera',
      );
    },
  );

  testWidgets(
    'Registration validates invalid email, weak password, and mismatching passwords',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService();

      await _pumpRegisterScreen(
        tester,
        authService: authService,
        firestoreService: firestoreService,
      );

      await _fillAndSubmitRegistration(
        tester,
        fullName: 'Maya Lin',
        email: 'not-an-email',
        password: 'short',
        confirmPassword: 'different',
      );

      expect(find.text('Please enter a valid email address'), findsOneWidget);
      expect(
        find.text('Password must be at least 8 characters'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(authService.createCalls, 0);
      expect(firestoreService.createProfileCalls, 0);
    },
  );

  testWidgets(
    'Firestore failure after Auth creation allows retry without creating duplicate Auth account',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService()
        ..shouldFailNextWrite = true;

      await _pumpRegisterScreen(
        tester,
        authService: authService,
        firestoreService: firestoreService,
      );

      await _fillAndSubmitRegistration(
        tester,
        fullName: 'Sam Patel',
        email: 'sam@example.com',
        password: 'Password123',
        confirmPassword: 'Password123',
      );

      expect(authService.createCalls, 1);
      expect(firestoreService.createProfileCalls, 1);
      expect(find.text('Retry Saving Profile'), findsOneWidget);

      final retryButton = find.widgetWithText(
        ElevatedButton,
        'Retry Saving Profile',
      );
      await tester.ensureVisible(retryButton);
      await tester.tap(retryButton);
      await tester.pumpAndSettle();

      expect(authService.createCalls, 1);
      expect(firestoreService.createProfileCalls, 2);
      expect(
        firestoreService.athletesByUid['uid_1']?['fullName'],
        'Sam Patel',
      );
      expect(find.text('Open Register'), findsOneWidget);
    },
  );

  testWidgets(
    'Login routes new user to Welcome, incomplete user to resume onboarding, and completed user to Dashboard',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService();

      authService.registeredEmailToUid['new@athletiq.com'] = 'uid_new';
      authService.emailToName['new@athletiq.com'] = 'New Runner';
      firestoreService.athletesByUid['uid_new'] = {
        'uid': 'uid_new',
        'fullName': 'New Runner',
        'email': 'new@athletiq.com',
        'onboardingStatus': 'not_started',
      };

      // 1. New user -> Welcome screen
      await _loginWith(
        tester,
        authService: authService,
        firestoreService: firestoreService,
        email: 'new@athletiq.com',
        password: 'Password123',
      );
      expect(find.byType(OnboardingWelcomeScreen), findsOneWidget);
      expect(find.text('Hey, Athlete!'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);

      // 2. Incomplete profile -> resumes at first incomplete step (6/6)
      authService.registeredEmailToUid['resume@athletiq.com'] = 'uid_resume';
      firestoreService.athletesByUid['uid_resume'] = {
        'uid': 'uid_resume',
        'fullName': 'Resume Jumper',
        'email': 'resume@athletiq.com',
        'dateOfBirth': Timestamp.fromDate(DateTime(2002, 5, 10)),
        'gender': 'Female',
        'weightKg': 60.5,
        'heightCm': 172,
        'onboardingStatus': 'in_progress',
      };

      await _loginWith(
        tester,
        authService: authService,
        firestoreService: firestoreService,
        email: 'resume@athletiq.com',
        password: 'Password123',
      );
      expect(find.byType(OnboardingFlowScreen), findsOneWidget);
      expect(find.text('6/6'), findsOneWidget);
      expect(
        find.text('What would you like to improve?'),
        findsOneWidget,
      );

      // 3. Completed profile -> directly to Dashboard
      authService.registeredEmailToUid['pro@athletiq.com'] = 'uid_pro';
      firestoreService.athletesByUid['uid_pro'] = {
        'uid': 'uid_pro',
        'fullName': 'Pro Thrower',
        'email': 'pro@athletiq.com',
        'dateOfBirth': Timestamp.fromDate(DateTime(2000, 3, 15)),
        'gender': 'Male',
        'weightKg': 85.0,
        'heightCm': 188,
        'athleticGoals': ['Power', 'Athletic Technique'],
        'mainGoal': 'Throw 75m',
        'onboardingStatus': 'completed',
      };

      await _loginWith(
        tester,
        authService: authService,
        firestoreService: firestoreService,
        email: 'pro@athletiq.com',
        password: 'Password123',
      );
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Welcome back, Pro Thrower'), findsOneWidget);
      expect(find.text('AthletiQ Athlete'), findsOneWidget);
    },
  );

  testWidgets(
    'Complete 6-step onboarding flow validates, preserves answers on Back, allows optional goals, saves to Firestore, and opens Dashboard',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService();
      final initialData = AthleteOnboardingData(
        uid: 'uid_onboard',
        fullName: 'Maya Lin',
        email: 'maya@athletiq.com',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingWelcomeScreen(
            initialData: initialData,
            authService: authService,
            firestoreService: firestoreService,
          ),
        ),
      );

      expect(find.text('Hey, Athlete!'), findsOneWidget);
      await tester.ensureVisible(find.text('START'));
      await tester.tap(find.text('START'));
      await tester.pumpAndSettle();

      // Step 1: Name (pre-filled)
      expect(find.text('1/6'), findsOneWidget);
      expect(find.text("What's your full name?"), findsOneWidget);
      expect(find.text('Maya Lin'), findsOneWidget);

      // Clearing name disables NEXT; restoring re-enables NEXT.
      await tester.enterText(find.byType(TextFormField), '');
      await tester.pump();
      ElevatedButton nextButton =
          tester.widget(find.widgetWithText(ElevatedButton, 'NEXT'));
      expect(nextButton.onPressed, isNull);

      await tester.enterText(find.byType(TextFormField), 'Maya Lin');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();

      // Step 2: Date of Birth
      expect(find.text('2/6'), findsOneWidget);
      expect(find.text('When were you born?'), findsOneWidget);
      nextButton = tester.widget(find.widgetWithText(ElevatedButton, 'NEXT'));
      expect(nextButton.onPressed, isNull);

      await tester.tap(find.text('Tap to choose your birth date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();

      // Step 3: Gender
      expect(find.text('3/6'), findsOneWidget);
      expect(find.text("What's your gender?"), findsOneWidget);
      await tester.tap(find.text('Female'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();

      // Step 4: Weight
      expect(find.text('4/6'), findsOneWidget);
      expect(find.text("What's your current weight?"), findsOneWidget);

      // Test Back navigation preserves Gender selection and Name.
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('3/6'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();
      expect(find.text('4/6'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();

      // Step 5: Height
      expect(find.text('5/6'), findsOneWidget);
      expect(find.text("What's your current height?"), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pumpAndSettle();

      // Step 6: Optional Athletic Goals (Events & Experience steps removed).
      expect(find.text('6/6'), findsOneWidget);
      expect(find.text('What would you like to improve?'), findsOneWidget);
      expect(
        find.text('Which athletics event do you participate in?'),
        findsNothing,
      );
      expect(
        find.text("What's your athletic experience level?"),
        findsNothing,
      );

      // NEXT is enabled even with zero selections and empty personal goal.
      nextButton = tester.widget(find.widgetWithText(ElevatedButton, 'NEXT'));
      expect(nextButton.onPressed, isNotNull);

      await tester.tap(find.widgetWithText(ElevatedButton, 'NEXT'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      // Verify Profile Completion Screen appears after saving to Firestore.
      expect(find.byType(ProfileCompletionScreen), findsOneWidget);
      expect(find.text('Your Athletic Profile is Ready!'), findsOneWidget);
      expect(
        firestoreService.athletesByUid['uid_onboard']?['onboardingStatus'],
        'completed',
      );
      expect(
        firestoreService.athletesByUid['uid_onboard']?['athleticGoals'],
        isEmpty,
      );
      expect(
        firestoreService.athletesByUid['uid_onboard']?['gender'],
        'Female',
      );

      // Tap Go to Dashboard.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Go to Dashboard'));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Welcome back, Maya Lin'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileGenerationScreen handles Firestore errors without losing entered data and retries cleanly',
    (WidgetTester tester) async {
      final authService = _FakeAuthService();
      final firestoreService = _FakeFirestoreService()
        ..shouldFailNextWrite = true;
      final data = AthleteOnboardingData(
        uid: 'uid_retry',
        fullName: 'Noah Brooks',
        email: 'noah@athletiq.com',
        dateOfBirth: DateTime(2001, 7, 20),
        gender: 'Male',
        weightKg: 74.5,
        heightCm: 181,
        athleticGoals: ['Strength', 'Power'],
        mainGoal: 'Reach 18m',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileGenerationScreen(
            data: data,
            authService: authService,
            firestoreService: firestoreService,
            minimumAnimationDuration: Duration.zero,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profile Save Failed'), findsOneWidget);
      expect(find.text('Retry Saving Profile'), findsOneWidget);
      expect(find.text('Back to Edit'), findsOneWidget);

      await tester.tap(find.text('Retry Saving Profile'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileCompletionScreen), findsOneWidget);
      expect(
        firestoreService.athletesByUid['uid_retry']?['gender'],
        'Male',
      );
      expect(
        firestoreService.athletesByUid['uid_retry']?['weightKg'],
        74.5,
      );
      expect(
        firestoreService.athletesByUid['uid_retry']?['mainGoal'],
        'Reach 18m',
      );
    },
  );
}
