import 'dart:async';
import 'dart:convert';

import 'package:e_clearance_mobile/core/app_state.dart';
import 'package:e_clearance_mobile/core/network/api_client.dart';
import 'package:e_clearance_mobile/core/network/api_exception.dart';
import 'package:e_clearance_mobile/features/student/data/student_repository.dart';
import 'package:e_clearance_mobile/features/student/data/student_signup.dart';
import 'package:e_clearance_mobile/features/student/data/student_signup_repository.dart';
import 'package:e_clearance_mobile/features/student/screens/student_login_screen.dart';
import 'package:e_clearance_mobile/features/student/state/student_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

const _email = '99045040@students.riphah.edu.pk';
const _id = '11111111-1111-4111-8111-111111111111';
const _reference = 'SC-11111111111141118111111111111111';
final _proof = 'a' * 64;
const _startMessage =
    'If the address is eligible for signup, a verification code will be sent.';
const _password = ' Fictional sample password ';

http.Response _response(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json'},
);

ApiClient _client(MockClientHandler handler) => ApiClient(
  baseUrl: 'https://example.test/api/v1',
  httpClient: MockClient(handler),
);

const _profile = {
  'sapId': '000045',
  'studentName': 'Fictional Student',
  'registrationNumber': '000012',
  'fatherName': 'Fictional Parent',
  'program': 'Fictional Program',
  'semester': '08',
};

Map<String, Object?> _summary({bool completed = false}) => {
  'id': _id,
  'requestReference': _reference,
  'reason': 'degree completed',
  'status': completed ? 'COMPLETED' : 'IN_PROGRESS',
  'isActive': !completed,
  'submittedAt': '2026-12-02T08:00:00Z',
  'closedAt': completed ? '2026-12-02T09:00:00Z' : null,
};

List<Map<String, Object?>> _departments({
  bool earlierHold = false,
  bool completed = false,
}) {
  const roster = [
    ('LIBRARY', 'Library'),
    ('FEE_DUES', 'Fee & Dues'),
    ('STUDENT_SERVICE', 'Student Service'),
    ('LABORATORY', 'Laboratory'),
    ('COORDINATION_OFFICE', 'Coordination Office'),
  ];
  return [
    for (final (index, (code, name)) in roster.indexed)
      {
        'departmentCode': code,
        'displayName': name,
        'applicability': index == 3 ? 'NOT_REQUIRED' : 'REQUIRED',
        'status': index == 3
            ? 'NOT_REQUIRED'
            : completed
            ? 'CLEARED'
            : index == (earlierHold ? 0 : 1)
            ? 'ACTION_REQUIRED'
            : index == 0
            ? 'CLEARED'
            : 'WAITING',
        'remarks': index == (earlierHold ? 0 : 1) && !completed
            ? earlierHold
                  ? 'Library book outstanding.'
                  : 'Rs. 2,500 pending.'
            : null,
        'updatedAt': '2026-12-02T08:00:00Z',
      },
  ];
}

Map<String, Object?> _request({
  bool earlierHold = false,
  bool completed = false,
}) => {
  ..._summary(completed: completed),
  ..._profile,
  'departments': _departments(earlierHold: earlierHold, completed: completed),
};

Map<String, Object?> _dashboard({
  bool earlierHold = false,
  bool completed = false,
}) => {
  'profile': _profile,
  'activeRequest': completed ? null : _summary(),
  'departments': completed ? [] : _departments(earlierHold: earlierHold),
  'progress': completed
      ? null
      : {
          'requiredCount': 4,
          'clearedRequiredCount': earlierHold ? 0 : 1,
          'actionRequiredCount': 1,
          'notRequiredCount': 1,
          'undeterminedCount': 0,
        },
  'history': {
    'closedRequestCount': completed ? 1 : 0,
    'latestClosedRequest': completed ? _summary(completed: true) : null,
  },
};

void main() {
  test(
    'signup preserves JSON contract and uses only public requests',
    () async {
      var now = DateTime.utc(2026, 12, 2);
      final requests = <http.Request>[];
      final api = _client((request) async {
        requests.add(request);
        final route = request.url.pathSegments.last;
        return switch (route) {
          'start' => _response({'message': _startMessage}, 202),
          'verify' => _response({'signupProof': _proof, 'expiresIn': 78}),
          'complete' => _response({
            'message': 'Student signup completed.',
          }, 201),
          _ => throw StateError('Unexpected signup route'),
        };
      })..authToken = 'prior-session';
      final signup = StudentSignupRepository(api, now: () => now);
      expect(
        StudentSignupRepository.validateEmail(
          'student@students.demo.riphah.edu',
        ),
        isNotNull,
      );
      expect(
        StudentSignupRepository.validateEmail(
          'user@students.riphah.edu.pk.example.test',
        ),
        isNotNull,
      );
      expect(
        StudentSignupRepository.validateEmail(
          ' student.name@STUDENTS.RIPHAH.EDU.PK ',
        ),
        isNull,
      );
      expect(
        await signup.start(email: ' ${_email.toUpperCase()} '),
        _startMessage,
      );
      expect(signup.resendRemaining, const Duration(seconds: 60));
      now = now.add(const Duration(seconds: 60));
      expect(signup.resendRemaining, Duration.zero);
      expect(signup.codeExpired, isFalse);
      final result = await signup.verify(email: _email, otp: '001234');
      expect(result.proof, _proof);
      expect(result.expiresAt, now.add(const Duration(seconds: 78)));
      await signup.complete(
        StudentSignupProfile(
          signupProof: result.proof,
          password: _password,
          confirmPassword: _password,
          registrationNumber: ' 000012 ',
          fatherName: ' Fictional Parent ',
          semester: ' 08 ',
        ),
      );
      now = now.add(const Duration(minutes: 4));
      expect(signup.codeExpired, isTrue);
      await signup.start(email: _email);
      expect(signup.codeExpired, isFalse);
      expect(requests.map((r) => r.url.path), [
        '/api/v1/auth/student/signup/start',
        '/api/v1/auth/student/signup/verify',
        '/api/v1/auth/student/signup/complete',
        '/api/v1/auth/student/signup/start',
      ]);
      for (final request in requests) {
        expect(request.method, 'POST');
        expect(request.headers['authorization'], isNull);
        expect(request.headers['content-type'], startsWith('application/json'));
      }
      expect(jsonDecode(requests[0].body), {'email': _email});
      expect(jsonDecode(requests[1].body), {'email': _email, 'otp': '001234'});
      expect(jsonDecode(requests[2].body), {
        'signupProof': _proof,
        'password': _password,
        'confirmPassword': _password,
        'registrationNumber': '000012',
        'fatherName': 'Fictional Parent',
        'semester': '08',
      });
      expect(api.authToken, 'prior-session');
    },
  );

  test(
    'live recheck preserves a 503, handles an earlier hold and closes history',
    () async {
      var rechecks = 0;
      var details = 0;
      var lists = 0;
      var dashboardReads = 0;
      final unavailable = Completer<http.Response>();
      final api = _client((request) async {
        expect(request.headers['authorization'], 'Bearer student-session');
        expect(request.url.hasQuery, isFalse);
        final path = request.url.path;
        if (path.endsWith('/recheck')) {
          expect(path, '/api/v1/student/requests/$_id/recheck');
          expect(request.method, 'POST');
          expect(request.bodyBytes, isEmpty);
          expect(request.headers['content-type'], isNull);
          rechecks++;
          if (rechecks == 1) return unavailable.future;
          return _response({
            'data': _request(earlierHold: true, completed: rechecks == 3),
          });
        }
        expect(request.method, 'GET');
        if (path.endsWith('/dashboard')) {
          dashboardReads++;
          return _response({
            'data': _dashboard(
              earlierHold: rechecks == 2,
              completed: rechecks == 3,
            ),
          });
        }
        if (path.endsWith('/requests')) {
          lists++;
          return _response({
            'data': rechecks == 3 ? [_summary(completed: true)] : [],
          });
        }
        expect(path, '/api/v1/student/requests/$_id');
        details++;
        return _response({'data': _request(completed: rechecks == 3)});
      })..authToken = 'student-session';
      final state = StudentState(repository: StudentRepository(api));
      addTearDown(state.dispose);
      await state.refreshStatus();
      expect(details, 1);
      await state.loadDetail(_id);
      expect(state.blockingDepartment?.name, 'Fee & Dues');
      expect(
        state.currentRequest?.departments[2].status,
        DepartmentStatus.waiting,
      );
      expect(
        state.currentRequest?.departments[3].status,
        DepartmentStatus.notRequired,
      );
      expect(state.canRecheck, isTrue);
      final saved = state.currentRequest;
      final pending = state.recheck();
      expect(state.isRechecking, isTrue);
      await state.recheck();
      unavailable.complete(
        _response({
          'error': {'code': 'RECHECK_UNAVAILABLE', 'message': 'Retry later'},
        }, 503),
      );
      await pending;
      expect(rechecks, 1);
      expect(state.currentRequest, same(saved));
      expect(state.recheckError, contains('previous clearance status'));
      await state.recheck();
      expect(state.blockingDepartment?.name, 'Library');
      expect(
        state.detail?.departments.first.reason,
        'Library book outstanding.',
      );
      expect(state.progress?.clearedRequiredCount, 0);
      await state.recheck();
      expect(state.recheckError, isNull);
      expect(state.currentRequest, isNull);
      expect(state.displayRequest?.completed, isTrue);
      expect(state.history.single.requestId, _id);
      expect(state.detail?.overallStatus, 'Completed');
      expect(state.canRecheck, isFalse);
      expect(state.certificateAvailable, isFalse);
      expect(dashboardReads, 3);
      expect(lists, 2);
    },
  );

  test('public failures do not expire a saved session', () async {
    var unauthorized = false;
    final api = _client((request) async {
      expect(request.headers['authorization'], isNull);
      return _response({
        'error': {'code': 'INVALID_SIGNUP_CODE', 'message': 'Invalid code'},
      }, 401);
    })..authToken = 'prior-session';
    api.onUnauthorized = () => unauthorized = true;
    await expectLater(
      StudentSignupRepository(api).verify(email: _email, otp: '000123'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_SIGNUP_CODE',
        ),
      ),
    );
    expect(unauthorized, isFalse);
  });

  testWidgets(
    'live signup shows the generic response and returns to login after 201',
    (tester) async {
      final app = AppState(
        apiClient: _client((request) async {
          final path = request.url.pathSegments.last;
          final data = jsonDecode(request.body) as Map;
          expect(request.headers['authorization'], isNull);
          if (path == 'start') {
            expect(data, {'email': _email});
            return _response({'message': _startMessage}, 202);
          }
          if (path == 'verify') {
            if (data['otp'] != '001234') {
              return _response({
                'error': {
                  'code': 'INVALID_SIGNUP_CODE',
                  'message': 'Invalid code',
                },
              }, 400);
            }
            return _response({'signupProof': _proof, 'expiresIn': 600});
          }
          expect(path, 'complete');
          expect(data['semester'], '08');
          expect(data['registrationNumber'], '000012');
          expect(data['password'], _password);
          return _response({'message': 'Student signup completed.'}, 201);
        }),
      );
      addTearDown(app.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: const MaterialApp(home: StudentLoginScreen()),
        ),
      );
      Future<void> tap(String text) async {
        final target = find.text(text).first;
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        await tester.pump();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> fill(String key, String value) async {
        final target = find.byKey(Key(key));
        await tester.ensureVisible(target);
        await tester.enterText(target, value);
      }

      await tap('Create Account');
      await fill('student-signup-email', 'student@students.demo.riphah.edu');
      await tap('Continue');
      expect(
        find.text('Use your @students.riphah.edu.pk email address.'),
        findsOneWidget,
      );
      await fill('student-signup-email', _email);
      await tap('Continue');
      expect(find.text(_startMessage), findsOneWidget);
      expect(find.textContaining('Resend OTP in'), findsOneWidget);
      expect(find.text('Simulate: code expired'), findsNothing);
      await fill('student-signup-otp', '000000');
      await tap('Verify OTP');
      expect(
        find.textContaining('Invalid or expired verification code'),
        findsOneWidget,
      );
      await fill('student-signup-otp', '001234');
      await tap('Verify OTP');
      await tap('Continue');
      await fill('student-signup-registration', ' 000012 ');
      await fill('student-signup-father', 'Fictional Parent');
      await fill('student-signup-semester', ' 08 ');
      await fill('student-signup-password', _password);
      await fill('student-signup-confirm', _password);
      await tap('Complete Registration');
      expect(find.text('Registration Successful'), findsOneWidget);
      await tap('Go to Login');
      expect(find.text('Student Login'), findsOneWidget);
      expect(find.text(_email), findsOneWidget);
      expect(app.isStudentSignedIn, isFalse);
    },
  );
}
