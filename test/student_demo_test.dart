import 'package:e_clearance_mobile/core/app_state.dart';
import 'package:e_clearance_mobile/core/network/api_exception.dart';
import 'package:e_clearance_mobile/core/routes.dart';
import 'package:e_clearance_mobile/features/student/data/student_demo_auth.dart';
import 'package:e_clearance_mobile/features/student/data/student_demo_repository.dart';
import 'package:e_clearance_mobile/features/student/data/student_signup.dart';
import 'package:e_clearance_mobile/features/student/data/student_signup_mock.dart';
import 'package:e_clearance_mobile/features/student/state/student_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'signup uses validated email, expiring OTP and one-time proof',
    () async {
      var now = DateTime(2026, 10, 14);
      String? registeredEmail;
      StudentSignupProfile? registeredProfile;
      final signup = StudentSignupMock(
        now: () => now,
        latency: Duration.zero,
        register: (email, profile) async {
          registeredEmail = email;
          registeredProfile = profile;
        },
      );
      const email = '99039011@students.riphah.edu.pk';
      await expectLater(
        signup.start(email: 'outside@example.com'),
        throwsA(isA<ApiException>()),
      );
      await signup.start(email: '  ${email.toUpperCase()}  ');
      expect(signup.resendRemaining, StudentSignupMock.cooldown);
      await expectLater(
        signup.start(email: email),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
      await expectLater(
        signup.verify(email: email, otp: '000000'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'OTP_INVALID'),
        ),
      );
      now = now.add(const Duration(minutes: 5));
      await expectLater(
        signup.verify(email: email, otp: StudentSignupMock.code),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'OTP_EXPIRED'),
        ),
      );
      await signup.start(email: email);
      final verification = await signup.verify(
        email: email,
        otp: StudentSignupMock.code,
      );
      final proof = verification.proof;
      const password = 'demo-password';
      const registration = 'RIU-2022-CS-0187';
      final profile = StudentSignupProfile(
        signupProof: proof,
        password: password,
        confirmPassword: password,
        registrationNumber: registration,
        fatherName: 'Demo Parent',
        semester: '6th',
      );
      await signup.complete(profile);
      expect(registeredEmail, email);
      expect(registeredProfile?.toJson(), {
        'signupProof': proof,
        'password': password,
        'confirmPassword': password,
        'registrationNumber': registration,
        'fatherName': 'Demo Parent',
        'semester': '6th',
      });
      await expectLater(signup.complete(profile), throwsA(isA<ApiException>()));
    },
  );

  test(
    'saved mock clearance survives refresh, 503 and session restoration',
    () async {
      final demo = StudentDemoAuth(latency: Duration.zero);
      final login = await demo.login(
        StudentDemoAuth.sampleSapId,
        StudentDemoAuth.samplePassword,
      );
      final state = StudentState(
        repository: demo.repository!,
        email: login.email,
      );
      addTearDown(state.dispose);
      await state.loadProfile();
      state.draft
        ..fatherName = 'Demo Parent'
        ..reason = ClearanceReason.degreeCompleted;
      expect(await state.submitRequest(), SubmitOutcome.success);
      await state.refreshDashboard();
      final blocked = state.currentRequest!;
      expect(blocked.referenceNumber, 'SCR-2026-0318');
      expect(blocked.departments.map((item) => item.status), [
        DepartmentStatus.cleared,
        DepartmentStatus.actionRequired,
        DepartmentStatus.waiting,
        DepartmentStatus.waiting,
        DepartmentStatus.waiting,
      ]);
      expect(state.progress?.clearedRequiredCount, 1);
      expect(state.canRecheck, isTrue);

      await state.updateEvidence(StudentEvidenceStatus.submitted);
      await state.recheck();
      expect(state.currentRequest?.requestId, blocked.requestId);
      expect(state.recheckError, contains('unresolved'));
      await state.updateEvidence(StudentEvidenceStatus.rejected);
      await state.refreshDashboard();
      expect(state.evidence?.status, StudentEvidenceStatus.rejected);
      await state.updateEvidence(StudentEvidenceStatus.submitted);
      await state.updateEvidence(StudentEvidenceStatus.accepted);
      await state.refreshDashboard();
      expect(state.evidence?.status, StudentEvidenceStatus.accepted);
      expect(
        state.currentRequest!.departments[1].status,
        DepartmentStatus.actionRequired,
      );

      state.selectRecheckMode(StudentRecheckMode.unavailable);
      final firstCheck = state.recheck();
      expect(state.isRechecking, isTrue);
      await state.recheck();
      await firstCheck;
      expect(
        state.recheckError,
        contains('previous clearance status is still available'),
      );
      expect(
        state.currentRequest!.departments[1].status,
        DepartmentStatus.actionRequired,
      );
      await state.refreshDashboard();
      expect(state.currentRequest?.requestId, blocked.requestId);
      state.selectRecheckMode(StudentRecheckMode.auto);
      await state.recheck();
      expect(state.currentRequest, isNull);
      expect(state.canRecheck, isFalse);
      expect(state.displayRequest?.completed, isTrue);
      expect(state.displayRequest!.departments.map((item) => item.status), [
        DepartmentStatus.cleared,
        DepartmentStatus.cleared,
        DepartmentStatus.cleared,
        DepartmentStatus.notRequired,
        DepartmentStatus.cleared,
      ]);
      expect(state.certificateAvailable, isFalse);
      await state.confirmCertificate();
      expect(state.certificateAvailable, isTrue);
      await state.loadHistory();
      expect(state.history.first.requestId, blocked.requestId);
      expect(state.history.first.statusLabel, 'Completed');
      await state.loadDetail(blocked.requestId);
      expect(state.detail?.fatherName, 'Demo Parent');

      final restoredDemo = StudentDemoAuth(latency: Duration.zero);
      expect((await restoredDemo.restoreSession())?.email, login.email);
      final restored = StudentState(repository: restoredDemo.repository!);
      addTearDown(restored.dispose);
      await restored.refreshDashboard();
      expect(restored.displayRequest?.completed, isTrue);
      expect(restored.certificateAvailable, isTrue);
      await restoredDemo.logout();
      expect(await restoredDemo.restoreSession(), isNull);
      await restoredDemo.login(login.email, StudentDemoAuth.samplePassword);
    },
  );

  for (final size in const [Size(360, 740), Size(430, 932)]) {
    testWidgets('signup returns to login at ${size.width.toInt()} px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final demo = StudentDemoAuth(latency: Duration.zero);
      final app = AppState(studentDemo: demo);
      addTearDown(app.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: MaterialApp(
            initialRoute: AppRoutes.studentLogin,
            routes: AppRoutes.table,
          ),
        ),
      );

      Future<void> tap(String text) async {
        final widget = find.text(text).first;
        await Scrollable.ensureVisible(tester.element(widget), alignment: 0.5);
        await tester.pump();
        await tester.tap(widget);
        await tester.pumpAndSettle();
      }

      Future<void> enter(String key, String value) async {
        final widget = find.byKey(Key(key));
        await tester.ensureVisible(widget);
        await tester.enterText(widget, value);
      }

      await tap('Create Account');
      await enter('student-signup-email', 'wrong@example.com');
      await tap('Continue');
      expect(
        find.textContaining('Use your student university email'),
        findsOneWidget,
      );
      await enter('student-signup-email', '99039012@students.riphah.edu.pk');
      await tap('Continue');
      expect(find.text('Verify Your Email'), findsOneWidget);
      expect(find.textContaining('Resend OTP in'), findsOneWidget);
      await enter('student-signup-otp', '000000');
      await tap('Verify OTP');
      expect(find.textContaining('Incorrect OTP'), findsOneWidget);
      await tap('Simulate: code expired');
      expect(find.textContaining('This code has expired'), findsOneWidget);
      await tap('Resend OTP');
      await enter('student-signup-otp', StudentSignupMock.code);
      await tap('Verify OTP');
      expect(find.text('Email verified successfully.'), findsOneWidget);
      await tap('Continue');
      expect(find.text('Complete Your Profile'), findsOneWidget);
      await tap('Complete Registration');
      expect(find.text('Registration number is required.'), findsOneWidget);
      await enter('student-signup-registration', 'RIU-2022-CS-0187');
      await enter('student-signup-father', 'Demo Parent');
      final semester = find.byKey(const Key('student-signup-semester'));
      await tester.ensureVisible(semester);
      await tester.tap(semester);
      await tester.pumpAndSettle();
      await tap('6th');
      await enter('student-signup-password', 'demo-password');
      await enter('student-signup-confirm', 'wrong-password');
      await tap('Complete Registration');
      expect(find.text('Passwords do not match.'), findsOneWidget);
      await enter('student-signup-confirm', 'demo-password');
      await tap('Complete Registration');
      expect(find.text('Registration Successful'), findsOneWidget);
      expect(app.isStudentSignedIn, isFalse);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Student Login'), findsOneWidget);
      expect(app.isStudentSignedIn, isFalse);
      await tester.runAsync(() async {
        await app.studentLogin('99039012', 'demo-password');
        expect(app.studentDemo?.repository, isNotNull);
        expect((await demo.repository!.fetchProfile()).semester, '6th');
      });
      expect(tester.takeException(), isNull);
    });
  }
}
