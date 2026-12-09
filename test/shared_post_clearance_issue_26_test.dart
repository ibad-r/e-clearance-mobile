import 'dart:convert';
import 'dart:io';

import 'package:e_clearance_mobile/core/app_state.dart';
import 'package:e_clearance_mobile/core/auth/auth_repository.dart';
import 'package:e_clearance_mobile/core/auth/token_storage.dart';
import 'package:e_clearance_mobile/core/network/api_client.dart';
import 'package:e_clearance_mobile/core/network/api_exception.dart';
import 'package:e_clearance_mobile/core/routes.dart';
import 'package:e_clearance_mobile/core/theme/app_theme.dart';
import 'package:e_clearance_mobile/data/certificate_file_actions.dart';
import 'package:e_clearance_mobile/data/certificate_repository.dart';
import 'package:e_clearance_mobile/data/notifications_repository.dart';
import 'package:e_clearance_mobile/features/auth/screens/change_password_screen.dart';
import 'package:e_clearance_mobile/features/auth/screens/forgot_password_screen.dart';
import 'package:e_clearance_mobile/features/student/data/student_repository.dart';
import 'package:e_clearance_mobile/features/student/screens/student_notifications_screen.dart';
import 'package:e_clearance_mobile/features/student/state/student_state.dart';
import 'package:e_clearance_mobile/features/student/widgets/student_certificate_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

const _baseUrl = 'http://test/api/v1';
const _token = 'shared-bearer-token';
const _resetProof =
    'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210';

http.Response _json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _err(String code, String message) => {
  'error': {'code': code, 'message': message},
};

class _MemoryTokens extends TokenStorage {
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
  bool failOpen = false;

  @override
  Future<void> openPdf(CertificateDownloadResult pdf) async {
    if (failOpen) {
      throw const CertificateActionException(
        'No PDF viewer app is installed on this device.',
        code: 'NO_PDF_VIEWER',
      );
    }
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

void main() {
  group('CertificateRepository (binary PDF download)', () {
    test(
      'downloads binary PDF with bearer token, validates %PDF- header, and saves to disk',
      () async {
        String? authHeader;
        String? acceptHeader;
        final pdfBytes = '%PDF-1.4\n1 0 obj\n<<>>\nendobj\n%%EOF\n'.codeUnits;

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            authHeader = req.headers['Authorization'];
            acceptHeader = req.headers['Accept'];
            expect(
              req.url.path,
              '/api/v1/certificates/11111111-1111-4111-8111-111111111111/pdf',
            );
            return http.Response.bytes(
              pdfBytes,
              200,
              headers: {
                'content-type': 'application/pdf',
                'content-disposition': 'attachment; filename="CC-test-123.pdf"',
              },
            );
          }),
        )..authToken = _token;

        final repo = CertificateRepository(apiClient: api);
        final downloaded = await repo.downloadPdf(
          '11111111-1111-4111-8111-111111111111',
        );

        expect(authHeader, 'Bearer $_token');
        expect(acceptHeader, 'application/pdf');
        expect(downloaded.filename, 'CC-test-123.pdf');
        expect(downloaded.bytes, pdfBytes);

        final tempDir = await Directory.systemTemp.createTemp('cert_test_');
        addTearDown(() => tempDir.delete(recursive: true));
        final file = await repo.savePdf(downloaded, directory: tempDir);
        expect(await file.exists(), isTrue);
        expect(await file.readAsBytes(), pdfBytes);
      },
    );

    test('maps 404, 409, and 503 certificate API errors clearly', () async {
      for (final (status, code, snippet) in const [
        (404, 'NOT_FOUND', 'not found'),
        (409, 'CERTIFICATE_INELIGIBLE', 'not eligible'),
        (503, 'CERTIFICATE_UNAVAILABLE', 'unavailable'),
      ]) {
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient(
            (_) async => _json(status, _err(code, 'server message')),
          ),
        )..authToken = _token;
        final repo = CertificateRepository(apiClient: api);

        await expectLater(
          repo.downloadPdf('11111111-1111-4111-8111-111111111111'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having((e) => e.code, 'code', code)
                .having(
                  (e) => e.message.toLowerCase(),
                  'message',
                  contains(snippet),
                ),
          ),
        );
      }
    });

    testWidgets(
      'StudentCertificateCard downloads Student request PDF and shows retry on 503',
      (tester) async {
        var attempt = 0;
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/pdf')) {
              attempt++;
              if (attempt == 1) {
                return _json(
                  503,
                  _err('CERTIFICATE_UNAVAILABLE', 'Unavailable'),
                );
              }
              return http.Response.bytes(
                '%PDF-1.4\n%student\n'.codeUnits,
                200,
                headers: {
                  'content-type': 'application/pdf',
                  'content-disposition':
                      'attachment; filename="CC-student-1.pdf"',
                },
              );
            }
            return _json(200, {
              'data': {'items': [], 'unreadCount': 0, 'nextOffset': null},
            });
          }),
        )..authToken = _token;

        final certActions = _FakeCertActions();
        final appState = AppState(
          apiClient: api,
          certificateActions: certActions,
          auth: AuthRepository(apiClient: api, tokenStorage: _MemoryTokens()),
        );
        final studentState = StudentState(
          repository: StudentRepository(api),
          notifications: NotificationFeedController(
            repository: appState.notificationsRepository,
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AppState>.value(value: appState),
              ChangeNotifierProvider<StudentState>.value(value: studentState),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: StudentCertificateCard(
                  requestId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Download Certificate PDF'));
        await tester.pumpAndSettle();
        expect(find.textContaining('temporarily unavailable'), findsOneWidget);
        expect(find.text('Retry Download PDF'), findsOneWidget);

        await tester.tap(find.text('Retry Download PDF'));
        await tester.pumpAndSettle();
        expect(certActions.opened, ['CC-student-1.pdf']);
        expect(find.text('Open PDF'), findsOneWidget);

        await tester.tap(find.text('Save to Downloads'));
        await tester.pumpAndSettle();
        expect(certActions.saved, ['CC-student-1.pdf']);
        expect(
          find.textContaining('Saved to Downloads/CC-student-1.pdf'),
          findsOneWidget,
        );

        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(certActions.shared, ['CC-student-1.pdf']);

        // Also verifies clear error message when no PDF viewer is installed.
        certActions.failOpen = true;
        await tester.tap(find.text('Open PDF'));
        await tester.pumpAndSettle();
        expect(find.textContaining('No PDF viewer app'), findsOneWidget);
      },
    );
  });

  group('NotificationsRepository & role isolation', () {
    test(
      'paginates with nextOffset, tracks unreadCount, and refreshes after markRead/markAllRead',
      () async {
        final readIds = <String>{};
        final requests = <Uri>[];

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            requests.add(req.url);
            if (req.method == 'POST' && req.url.path.endsWith('/read')) {
              final parts = req.url.pathSegments;
              readIds.add(parts[parts.length - 2]);
              return http.Response('', 204);
            }
            if (req.method == 'POST' && req.url.path.endsWith('/read-all')) {
              readIds.addAll(['n1', 'n2', 'n3']);
              return http.Response('', 204);
            }
            final offset = int.parse(req.url.queryParameters['offset'] ?? '0');
            final unreadOnly = req.url.queryParameters['unread'] == 'true';
            final all = [
              {
                'id': 'n1',
                'type': 'SUBMITTED',
                'title': 'Submitted',
                'message': 'Request submitted.',
                'createdAt': '2026-10-01T10:00:00.000Z',
                'readAt': readIds.contains('n1')
                    ? '2026-10-01T10:05:00.000Z'
                    : null,
              },
              {
                'id': 'n2',
                'type': 'ACTION_REQUIRED',
                'title': 'Action required',
                'message': 'Finance hold.',
                'createdAt': '2026-10-01T09:00:00.000Z',
                'readAt': readIds.contains('n2')
                    ? '2026-10-01T10:05:00.000Z'
                    : null,
              },
              {
                'id': 'n3',
                'type': 'CERTIFICATE_ISSUED',
                'title': 'Certificate issued',
                'message': 'PDF ready.',
                'createdAt': '2026-10-01T08:00:00.000Z',
                'readAt': readIds.contains('n3')
                    ? '2026-10-01T10:05:00.000Z'
                    : null,
              },
            ];
            final filtered = unreadOnly
                ? all.where((e) => e['readAt'] == null).toList()
                : all;
            final slice = filtered.skip(offset).take(2).toList();
            final nextOffset = offset + 2 < filtered.length ? offset + 2 : null;
            final unreadCount = all.where((e) => e['readAt'] == null).length;
            return _json(200, {
              'data': {
                'items': slice,
                'unreadCount': unreadCount,
                'nextOffset': nextOffset,
              },
            });
          }),
        )..authToken = _token;

        final ctrl = NotificationFeedController(
          repository: NotificationsRepository(apiClient: api),
          pageSize: 2,
        );
        await ctrl.refresh();
        expect(ctrl.items.map((e) => e.id).toList(), ['n1', 'n2']);
        expect(ctrl.unreadCount, 3);
        expect(ctrl.nextOffset, 2);

        await ctrl.loadMore();
        expect(ctrl.items.map((e) => e.id).toList(), ['n1', 'n2', 'n3']);
        expect(ctrl.nextOffset, isNull);

        await ctrl.markRead('n1');
        expect(ctrl.unreadCount, 2);

        await ctrl.setUnreadOnly(true);
        expect(ctrl.items.map((e) => e.id).toList(), ['n2', 'n3']);

        await ctrl.markAllRead();
        expect(ctrl.unreadCount, 0);
        expect(ctrl.items, isEmpty);
      },
    );

    testWidgets(
      'Student and Employee notification controllers stay strictly isolated',
      (tester) async {
        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            final isStudent = req.headers['Authorization'] == 'Bearer stu-tok';
            return _json(200, {
              'data': {
                'items': [
                  {
                    'id': isStudent ? 'stu-n1' : 'emp-n1',
                    'type': 'CLEARED',
                    'title': isStudent
                        ? 'Student Fee Cleared'
                        : 'Employee HDS Cleared',
                    'message': isStudent
                        ? 'Student message'
                        : 'Employee message',
                    'createdAt': '2026-10-01T10:00:00.000Z',
                    'readAt': null,
                  },
                ],
                'unreadCount': 1,
                'nextOffset': null,
              },
            });
          }),
        );

        final appState = AppState(
          apiClient: api,
          auth: AuthRepository(apiClient: api, tokenStorage: _MemoryTokens()),
        );

        // Employee session loads Employee notification.
        api.authToken = 'emp-tok';
        await appState.employeeNotifications.refresh();
        expect(
          appState.employeeNotifications.items.single.title,
          'Employee HDS Cleared',
        );

        // Logout clears Employee notifications completely.
        await appState.logout();
        expect(appState.employeeNotifications.items, isEmpty);
        expect(appState.employeeNotifications.unreadCount, 0);

        // Student session uses its own isolated controller.
        api.authToken = 'stu-tok';
        final studentFeed = NotificationFeedController(
          repository: appState.notificationsRepository,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: StudentNotificationsScreen(controller: studentFeed),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Student Fee Cleared'), findsOneWidget);
        expect(find.text('Employee HDS Cleared'), findsNothing);
        expect(appState.employeeNotifications.items, isEmpty);
      },
    );
  });

  group('Change Password (POST /api/v1/auth/change-password)', () {
    testWidgets(
      'validates 12-char rule, shows 400 PASSWORD_CHANGE_REJECTED, and logs out on 204',
      (tester) async {
        var attempt = 0;
        final tokens = _MemoryTokens();
        await tokens.save(_token);

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            expect(req.url.path, '/api/v1/auth/change-password');
            attempt++;
            if (attempt == 1) {
              return _json(
                400,
                _err('PASSWORD_CHANGE_REJECTED', 'Unable to change password'),
              );
            }
            return http.Response('', 204);
          }),
        )..authToken = _token;

        final state = AppState(
          apiClient: api,
          auth: AuthRepository(apiClient: api, tokenStorage: tokens),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.light,
              initialRoute: '/test-change-password',
              routes: {
                ...AppRoutes.table,
                '/test-change-password': (_) =>
                    const ChangePasswordScreen(returnRoute: AppRoutes.login),
              },
            ),
          ),
        );

        // Short password rejected client-side before network call.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'OldPassword123!',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'short');
        await tester.enterText(find.byType(TextFormField).at(2), 'short');
        await tester.tap(find.text('Update Password'));
        await tester.pump();
        expect(find.textContaining('at least 12 characters'), findsOneWidget);
        expect(attempt, 0);

        // Valid input -> first attempt returns 400 PASSWORD_CHANGE_REJECTED.
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'BrandNewPassword123',
        );
        await tester.enterText(
          find.byType(TextFormField).at(2),
          'BrandNewPassword123',
        );
        await tester.tap(find.text('Update Password'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Unable to change password'),
          findsOneWidget,
        );

        // Second attempt returns 204 -> clears token and returns to Login.
        await tester.tap(find.text('Update Password'));
        await tester.pumpAndSettle();
        expect(api.authToken, isNull);
        expect(await tokens.read(), isNull);
        expect(find.text('Log in'), findsOneWidget);
      },
    );
  });

  group('Forgot Password / OTP recovery flow', () {
    testWidgets(
      'completes start -> verify (invalid then valid) -> reset -> returns to login',
      (tester) async {
        final paths = <String>[];
        var verifyAttempt = 0;

        final api = ApiClient(
          baseUrl: _baseUrl,
          httpClient: MockClient((req) async {
            paths.add(req.url.path);
            if (req.url.path.endsWith('/auth/forgot-password/start')) {
              return _json(202, {
                'message':
                    'If recovery is available for this account, a code will be sent.',
              });
            }
            if (req.url.path.endsWith('/auth/forgot-password/verify')) {
              verifyAttempt++;
              if (verifyAttempt == 1) {
                return _json(400, _err('INVALID_RECOVERY', 'Unable to verify'));
              }
              return _json(200, {
                'data': {'resetProof': _resetProof, 'expiresIn': 300},
              });
            }
            if (req.url.path.endsWith('/auth/forgot-password/reset')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              expect(body['resetProof'], _resetProof);
              return http.Response('', 204);
            }
            return _json(404, _err('NOT_FOUND', 'Not found'));
          }),
        );

        final state = AppState(
          apiClient: api,
          auth: AuthRepository(apiClient: api, tokenStorage: _MemoryTokens()),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.light,
              initialRoute: '/test-forgot-password',
              routes: {
                ...AppRoutes.table,
                '/test-forgot-password': (_) => const ForgotPasswordScreen(
                  returnRoute: AppRoutes.studentLogin,
                ),
              },
            ),
          ),
        );

        // Step 1: Enter email and request recovery code.
        await tester.enterText(
          find.byType(TextFormField),
          'student@students.riphah.edu.pk',
        );
        await tester.tap(find.text('Send Recovery Code'));
        await tester.pumpAndSettle();
        expect(find.text('Verify Recovery Code'), findsOneWidget);
        expect(
          find.textContaining('If recovery is available for this account'),
          findsOneWidget,
        );

        // Step 2a: Wrong OTP -> shows INVALID_RECOVERY error.
        await tester.enterText(find.byType(TextField), '000000');
        await tester.tap(find.text('Verify Code'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Invalid or expired recovery code'),
          findsOneWidget,
        );

        // Step 2b: Valid OTP -> advances to Set New Password.
        await tester.enterText(find.byType(TextField), '123456');
        await tester.tap(find.text('Verify Code'));
        await tester.pumpAndSettle();
        expect(find.text('Set New Password'), findsOneWidget);

        // Step 3: Enter valid 12+ char password and reset -> returns to Student Login.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'RecoveredPassword123',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'RecoveredPassword123',
        );
        await tester.tap(find.text('Reset Password'));
        await tester.pumpAndSettle();

        expect(find.text('Student Login'), findsOneWidget);
        expect(paths, [
          '/api/v1/auth/forgot-password/start',
          '/api/v1/auth/forgot-password/verify',
          '/api/v1/auth/forgot-password/verify',
          '/api/v1/auth/forgot-password/reset',
        ]);
      },
    );
  });
}
