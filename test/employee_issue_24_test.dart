import 'dart:convert';

import 'package:e_clearance_mobile/core/app_state.dart';
import 'package:e_clearance_mobile/core/auth/auth_repository.dart';
import 'package:e_clearance_mobile/core/auth/token_storage.dart';
import 'package:e_clearance_mobile/core/network/api_client.dart';
import 'package:e_clearance_mobile/core/network/api_exception.dart';
import 'package:e_clearance_mobile/core/routes.dart';
import 'package:e_clearance_mobile/core/theme/app_theme.dart';
import 'package:e_clearance_mobile/data/certificate_file_actions.dart';
import 'package:e_clearance_mobile/data/certificate_repository.dart';
import 'package:e_clearance_mobile/data/employee_signup_repository.dart';
import 'package:e_clearance_mobile/models/clearance_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

const _baseUrl = 'http://test/api/v1';
const _testEmail = 'staff.member@example.edu';
const _testPassword = 'SafeTestPassword123';
const _testToken = 'test-access-token';
const _testProof =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

const _areas14 = [
  'HDS Department',
  'Finance Department',
  'Fees and Dues Department',
  'Computer Services Department',
  'Operations Department',
  'CMS Representative',
  'ORIC',
  'Store Section',
  'Warden / Hostel',
  'Lab In-charge / Office',
  'Information Services Department',
  'Ward In-charge / Nursing Division',
  'Pharmacy',
  'Head of Department (HOD)',
];

http.Response _json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _apiError(String code, String message) => {
  'error': {'code': code, 'message': message},
};

Map<String, dynamic> _case14Json({
  String id = '11111111-1111-4111-8111-111111111111',
  String requestCode = 'ECLR-2026-0042',
  int? blockedAt = 1,
  String issueReason = 'Pending HDS handover. Outstanding demo items: 3.',
  bool completed = false,
  String? certificateId,
}) {
  final stages = <Map<String, dynamic>>[];
  for (var i = 14; i >= 1; i--) {
    final status = completed
        ? (i == 14 ? 'NOT_APPLICABLE' : 'CLEARED')
        : blockedAt != null && i < blockedAt
        ? 'CLEARED'
        : blockedAt != null && i == blockedAt
        ? 'ACTION_REQUIRED'
        : 'WAITING';
    stages.add({
      'id': 'stage-$i',
      'departmentId':
          '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
      'departmentCode': 'DEPT_$i',
      'departmentName': _areas14[i - 1],
      'stepOrder': i,
      'isRequired': true,
      'status': status,
      'outstandingNote': status == 'ACTION_REQUIRED' ? issueReason : null,
      'startedAt': status == 'WAITING' ? null : '2026-10-01T08:00:00.000Z',
      'lastCheckedAt': status == 'WAITING' ? null : '2026-10-01T08:05:00.000Z',
      'clearedAt': status == 'CLEARED' ? '2026-10-01T08:06:00.000Z' : null,
    });
  }

  return {
    'id': id,
    'requestCode': requestCode,
    'employeeId': '22222222-2222-4222-8222-222222222222',
    'workflow': 'EMPLOYEE_SEQUENTIAL_V1',
    'currentDepartmentId': completed || blockedAt == null
        ? null
        : '00000000-0000-4000-8000-${blockedAt.toString().padLeft(12, '0')}',
    'certificateEligible': completed,
    'status': completed
        ? 'COMPLETED'
        : blockedAt != null
        ? 'ACTION_REQUIRED'
        : 'IN_PROGRESS',
    'reasonForLeaving': 'Contract Completion',
    'lastWorkingDate': '2026-10-15',
    'employeeRemarks': null,
    'initiatedAt': '2026-10-01T08:00:00.000Z',
    'submittedAt': '2026-10-01T08:00:00.000Z',
    'completedAt': completed ? '2026-10-02T09:00:00.000Z' : null,
    'cancelledAt': null,
    'stages': stages,
    'approvals': const [],
    'issues': [
      if (!completed && blockedAt != null)
        {
          'id': 'issue-$blockedAt',
          'requestStageId': 'stage-$blockedAt',
          'status': 'OPEN',
          'reason': issueReason,
          'openedAt': '2026-10-01T08:05:00.000Z',
          'resolvedAt': null,
        },
    ],
    'certificateId': certificateId,
    'progress': {
      'totalStages': 14,
      'clearedStages': completed ? 13 : (blockedAt != null ? blockedAt - 1 : 0),
      'outstandingStages': completed || blockedAt == null ? 0 : 1,
      'skippedStages': completed ? 1 : 0,
    },
  };
}

class _MemoryTokenStorage extends TokenStorage {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> save(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

class _FakeCertActions implements CertificateFileActions {
  final List<String> opened = [];
  final List<String> shared = [];
  final List<String> saved = [];

  @override
  Future<void> openPdf(CertificateDownloadResult pdf) async {
    opened.add(pdf.filename);
  }

  @override
  Future<void> sharePdf(CertificateDownloadResult pdf) async {
    shared.add(pdf.filename);
  }

  @override
  Future<String> saveToDownloads(CertificateDownloadResult pdf) async {
    saved.add(pdf.filename);
    return 'Downloads/${pdf.filename}';
  }
}

Widget _app(AppState state, {String initialRoute = AppRoutes.login}) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: Consumer<AppState>(
      builder: (context, s, _) => MaterialApp(
        key: ValueKey(initialRoute),
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: s.themeMode,
        initialRoute: initialRoute,
        routes: AppRoutes.table,
      ),
    ),
  );
}

void main() {
  group('EmployeeSignupRepository (PR #48 contract)', () {
    test(
      'start, verify, and complete hit only Employee signup endpoints',
      () async {
        final paths = <String>[];
        final bodies = <Map<String, dynamic>>[];

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            paths.add(req.url.path);
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            if (req.url.path.endsWith('/auth/employee/signup/start')) {
              return _json(202, {
                'message':
                    'If the address is eligible for signup, a verification code will be sent.',
              });
            }
            if (req.url.path.endsWith('/auth/employee/signup/verify')) {
              return _json(200, {'signupProof': _testProof, 'expiresIn': 600});
            }
            if (req.url.path.endsWith('/auth/employee/signup/complete')) {
              return _json(201, {
                'message':
                    'Employee signup completed. Sign in with your account.',
              });
            }
            return _json(404, _apiError('NOT_FOUND', 'Not found'));
          }),
        );

        final repo = EmployeeSignupRepository(api);
        final startMsg = await repo.start(email: '  $_testEmail  ');
        expect(startMsg, contains('verification code'));
        expect(repo.resendRemaining.inSeconds, greaterThan(0));

        final verification = await repo.verify(
          email: _testEmail,
          otp: '654321',
        );
        expect(verification.signupProof, _testProof);

        final doneMsg = await repo.complete(
          signupProof: verification.signupProof,
          password: _testPassword,
          confirmPassword: _testPassword,
        );
        expect(doneMsg, contains('completed'));

        expect(paths, [
          '/api/v1/auth/employee/signup/start',
          '/api/v1/auth/employee/signup/verify',
          '/api/v1/auth/employee/signup/complete',
        ]);
        expect(paths.any((p) => p.contains('/student/')), isFalse);
        expect(bodies[0], {'email': _testEmail});
        expect(bodies[1], {'email': _testEmail, 'otp': '654321'});
        expect(bodies[2], {
          'signupProof': _testProof,
          'password': _testPassword,
          'confirmPassword': _testPassword,
        });
      },
    );

    test(
      '503 SIGNUP_UNAVAILABLE surfaces clear Mailpit/unavailable error',
      () async {
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient(
            (_) async => _json(
              503,
              _apiError(
                'SIGNUP_UNAVAILABLE',
                'Employee signup is temporarily unavailable',
              ),
            ),
          ),
        );
        final repo = EmployeeSignupRepository(api);

        await expectLater(
          repo.start(email: _testEmail),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 503)
                .having((e) => e.message, 'message', contains('Mailpit')),
          ),
        );
      },
    );

    test(
      'password shorter than 12 characters is rejected before network call',
      () async {
        var calls = 0;
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((_) async {
            calls++;
            return _json(201, {'message': 'ok'});
          }),
        );
        final repo = EmployeeSignupRepository(api);

        await expectLater(
          repo.complete(
            signupProof: _testProof,
            password: 'short',
            confirmPassword: 'short',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.isValidation,
              'isValidation',
              true,
            ),
          ),
        );
        expect(calls, 0);
      },
    );
  });

  group('Employee signup UI flow', () {
    testWidgets('full signup flow navigates to Login only after backend 201', (
      tester,
    ) async {
      final api = ApiClient(
        baseUrl: _baseUrl,
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/auth/employee/signup/start')) {
            return _json(202, {
              'message':
                  'If the address is eligible for signup, a verification code will be sent.',
            });
          }
          if (req.url.path.endsWith('/auth/employee/signup/verify')) {
            return _json(200, {'signupProof': _testProof, 'expiresIn': 600});
          }
          if (req.url.path.endsWith('/auth/employee/signup/complete')) {
            return _json(201, {
              'message':
                  'Employee signup completed. Sign in with your account.',
            });
          }
          return _json(404, _apiError('NOT_FOUND', 'Not found'));
        }),
      );
      final state = AppState(
        apiClient: api,
        auth: AuthRepository(
          apiClient: api,
          tokenStorage: _MemoryTokenStorage(),
        ),
      );

      await tester.pumpWidget(_app(state));
      await tester.ensureVisible(find.text('Create Account'));
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      expect(find.text('Create Employee Account'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), _testEmail);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Verify Your Email'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Set Password'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, _testPassword);
      await tester.enterText(find.byType(TextFormField).last, _testPassword);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Account Created Successfully'), findsOneWidget);
      await tester.tap(find.text('Go to Login'));
      await tester.pumpAndSettle();

      expect(find.text('E-Clearance'), findsOneWidget);
      expect(
        find.text('Account created. Log in with your new password.'),
        findsOneWidget,
      );
    });
  });

  group('14-area sequential clearance, Recheck API, and NO evidence upload', () {
    testWidgets(
      'Recheck Clearance calls POST /employee/cases/{caseId}/recheck and never shows evidence upload',
      (tester) async {
        final requests = <http.Request>[];
        var recheckCount = 0;
        var currentCase = _case14Json(
          blockedAt: 1,
          issueReason: 'Pending HDS handover. Outstanding demo items: 3.',
        );

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            requests.add(req);
            if (req.url.path.endsWith('/auth/login')) {
              return _json(200, {
                'data': {
                  'accessToken': _testToken,
                  'user': {
                    'id': 'u1',
                    'email': _testEmail,
                    'fullName': 'Test Faculty',
                    'role': 'EMPLOYEE',
                  },
                },
              });
            }
            if (req.url.path.endsWith('/employee/profile')) {
              return _json(200, {
                'data': {
                  'employeeNumber': 'EMP-2026-0101',
                  'fullName': 'Test Faculty',
                  'designation': 'Lecturer',
                  'facultyCode': 'FC',
                  'departmentName': 'Faculty of Computing',
                  'joiningDate': '2022-09-01',
                  'category': 'FACULTY',
                },
              });
            }
            if (req.method == 'GET' &&
                req.url.path.endsWith('/employee/cases')) {
              return _json(200, {
                'data': [currentCase],
              });
            }
            if (req.method == 'GET' &&
                req.url.path.contains('/employee/cases/')) {
              return _json(200, {'data': currentCase});
            }
            if (req.method == 'POST' && req.url.path.endsWith('/recheck')) {
              recheckCount++;
              if (recheckCount == 1) {
                // Still unresolved with updated reason.
                currentCase = _case14Json(
                  blockedAt: 1,
                  issueReason:
                      'Pending HDS handover. Outstanding demo items: 2.',
                );
              } else {
                // HDS cleared, Finance becomes active, later areas remain WAITING.
                currentCase = _case14Json(
                  blockedAt: 2,
                  issueReason:
                      'Pending Finance adjustment. Outstanding demo items: 1.',
                );
              }
              return _json(200, {'data': currentCase});
            }
            return _json(404, _apiError('NOT_FOUND', 'Not found'));
          }),
        );

        final certActions = _FakeCertActions();
        final state = AppState(
          apiClient: api,
          certificateActions: certActions,
          auth: AuthRepository(
            apiClient: api,
            tokenStorage: _MemoryTokenStorage(),
          ),
        );
        await state.login(_testEmail, _testPassword);

        // Verify all 14 areas are parsed in exact stepOrder order.
        expect(
          state.activeRequest!.steps.map((s) => s.department).toList(),
          _areas14,
        );

        await tester.pumpWidget(_app(state, initialRoute: AppRoutes.progress));
        await tester.pumpAndSettle();

        final viewIssue = find.text('View Issue');
        await tester.scrollUntilVisible(viewIssue, 250);
        await Scrollable.ensureVisible(
          tester.element(viewIssue),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(viewIssue);
        await tester.pumpAndSettle();

        expect(find.text('Department Details'), findsOneWidget);
        expect(find.text('HDS Department'), findsAtLeastNWidgets(1));
        expect(find.text('Recheck Clearance'), findsOneWidget);

        // Strict business rule: zero evidence upload controls.
        expect(find.textContaining('Upload Evidence'), findsNothing);
        expect(find.textContaining('Attach File'), findsNothing);
        expect(find.textContaining('Submit Evidence'), findsNothing);

        // First recheck: still ACTION_REQUIRED with refreshed backend reason.
        await tester.tap(find.text('Recheck Clearance'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Outstanding demo items: 2.'),
          findsAtLeastNWidgets(1),
        );

        // Second recheck: HDS becomes CLEARED, Finance becomes active.
        await tester.tap(find.text('Recheck Clearance'));
        await tester.pumpAndSettle();
        expect(find.text('Cleared'), findsAtLeastNWidgets(1));
        expect(find.textContaining('Finance Department'), findsOneWidget);
        expect(state.activeRequest!.steps[0].status, StepStatus.cleared);
        expect(state.activeRequest!.steps[1].status, StepStatus.outstanding);
        expect(
          state.activeRequest!.steps
              .skip(2)
              .every((s) => s.status == StepStatus.locked),
          isTrue,
        );

        // Verify exact POST /recheck payloads and zero /resolutions calls.
        final recheckReqs = requests
            .where((r) => r.method == 'POST' && r.url.path.endsWith('/recheck'))
            .toList();
        expect(recheckReqs, hasLength(2));
        expect(jsonDecode(recheckReqs.first.body), {
          'departmentId': '00000000-0000-4000-8000-000000000001',
        });
        expect(
          requests.any((r) => r.url.path.contains('/resolutions')),
          isFalse,
        );
      },
    );
  });

  group('Completion, Certificate, History, Notifications, Profile', () {
    testWidgets(
      'Completed case renders Completion, Certificate Preview, History, Alerts, and Profile theme switcher',
      (tester) async {
        final completedCase = _case14Json(
          completed: true,
          certificateId: 'CERT-2026-0042-RIU',
        );
        final olderCase = _case14Json(
          id: '33333333-3333-4333-8333-333333333333',
          requestCode: 'ECLR-2025-0087',
          completed: true,
          certificateId: 'CERT-2025-0087-RIU',
        );

        var notificationsRead = false;
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/auth/login')) {
              return _json(200, {
                'data': {
                  'accessToken': _testToken,
                  'user': {
                    'id': 'u1',
                    'email': _testEmail,
                    'fullName': 'Test Faculty',
                    'role': 'EMPLOYEE',
                  },
                },
              });
            }
            if (req.url.path.endsWith('/employee/profile')) {
              return _json(200, {
                'data': {
                  'employeeNumber': 'EMP-2026-0115',
                  'fullName': 'Test Faculty',
                  'designation': 'Assistant Professor',
                  'facultyCode': 'FC',
                  'departmentName': 'Faculty of Computing',
                  'joiningDate': '2021-01-10',
                  'category': 'FACULTY',
                },
              });
            }
            if (req.url.path.endsWith('/employee/cases')) {
              return _json(200, {
                'data': [completedCase, olderCase],
              });
            }
            if (req.method == 'GET' &&
                req.url.path.endsWith('/notifications')) {
              return _json(200, {
                'data': {
                  'items': [
                    {
                      'id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                      'type': 'COMPLETED',
                      'title': 'Clearance completed',
                      'message': 'All 14 areas are cleared.',
                      'createdAt': '2026-10-02T09:00:00.000Z',
                      'readAt': notificationsRead
                          ? '2026-10-02T09:05:00.000Z'
                          : null,
                    },
                  ],
                  'unreadCount': notificationsRead ? 0 : 1,
                  'nextOffset': null,
                },
              });
            }
            if (req.method == 'POST' &&
                req.url.path.endsWith('/notifications/read-all')) {
              notificationsRead = true;
              return http.Response('', 204);
            }
            if (req.method == 'GET' && req.url.path.endsWith('/pdf')) {
              return http.Response.bytes(
                '%PDF-1.4\n%test\n'.codeUnits,
                200,
                headers: {
                  'content-type': 'application/pdf',
                  'content-disposition':
                      'attachment; filename="CERT-2026-0042-RIU.pdf"',
                },
              );
            }
            return _json(200, {'data': completedCase});
          }),
        );
        final certActions = _FakeCertActions();
        final state = AppState(
          apiClient: api,
          certificateActions: certActions,
          auth: AuthRepository(
            apiClient: api,
            tokenStorage: _MemoryTokenStorage(),
          ),
        );
        await state.login(_testEmail, _testPassword);

        // 1. Completion -> Certificate Preview
        await tester.pumpWidget(
          _app(state, initialRoute: AppRoutes.completion),
        );
        await tester.pumpAndSettle();
        expect(find.text('Clearance Completed'), findsAtLeastNWidgets(1));
        expect(find.text('14/14'), findsOneWidget);

        await tester.tap(find.text('View Digital Certificate'));
        await tester.pumpAndSettle();
        expect(find.text('Certificate of Clearance'), findsOneWidget);
        expect(find.text('CERT-2026-0042-RIU'), findsOneWidget);
        expect(find.text('1. HDS Department'), findsOneWidget);

        await tester.tap(find.text('Download Certificate PDF'));
        await tester.pumpAndSettle();
        expect(certActions.opened, ['CERT-2026-0042-RIU.pdf']);
        expect(find.text('Open PDF'), findsOneWidget);

        await tester.tap(find.text('Save to Downloads'));
        await tester.pumpAndSettle();
        expect(certActions.saved, ['CERT-2026-0042-RIU.pdf']);
        expect(
          find.textContaining('Saved to Downloads/CERT-2026-0042-RIU.pdf'),
          findsOneWidget,
        );

        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(certActions.shared, ['CERT-2026-0042-RIU.pdf']);

        // 2. History (real GET /employee/cases list)
        await tester.pumpWidget(
          _app(state, initialRoute: AppRoutes.employeeHistory),
        );
        await tester.pumpAndSettle();
        expect(find.text('ECLR-2026-0042'), findsOneWidget);
        expect(find.text('ECLR-2025-0087'), findsOneWidget);

        // 3. Notifications (persistent backend feed, Mark all read works)
        await tester.pumpWidget(
          _app(state, initialRoute: AppRoutes.employeeNotifications),
        );
        await tester.pumpAndSettle();
        expect(find.text('Notifications'), findsOneWidget);
        expect(state.unreadNotificationCount, 1);
        await tester.tap(find.text('Mark all read'));
        await tester.pumpAndSettle();
        expect(state.unreadNotificationCount, 0);

        // 4. Profile & Appearance switcher
        await tester.pumpWidget(
          _app(state, initialRoute: AppRoutes.employeeProfile),
        );
        await tester.pumpAndSettle();
        expect(find.text('EMP-2026-0115'), findsOneWidget);
        final darkOption = find.text('Dark');
        await tester.scrollUntilVisible(darkOption, 200);
        await Scrollable.ensureVisible(
          tester.element(darkOption),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(darkOption);
        await tester.pump();
        expect(state.themeMode, ThemeMode.dark);
      },
    );
  });
}
