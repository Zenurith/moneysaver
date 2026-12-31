import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/data/supabase_auth_repository.dart';
import 'package:pratical/features/auth/model/account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_device.dart';

const _user = {
  'id': '11111111-1111-1111-1111-111111111111',
  'aud': 'authenticated',
  'email': 'aina@example.com',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2026-12-24T00:00:00Z',
};

String _token() {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': _user['id'], 'exp': expires})}.c2ln';
}

Map<String, dynamic> _session() => {
  'access_token': _token(),
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'refresh',
  'user': _user,
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late Map<String, http.Response Function(http.Request)> routes;
  late List<http.Request> requests;
  late SupabaseClient client;
  late SupabaseAuthRepository repository;
  late FakeSavedCopy<Account> copy;

  setUp(() {
    requests = [];
    copy = FakeSavedCopy();
    routes = {
      '/auth/v1/token': (_) => _json(_session()),
      '/auth/v1/logout': (_) => http.Response('', 204),
      '/rest/v1/profiles': (_) => _json({'name': 'Aina', 'currency': 'MYR'}),
    };
    client = SupabaseClient(
      'https://test.invalid',
      'key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        final response = routes[request.url.path]!(request);
        // PostgREST errors are parsed using the originating request.
        return http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
    );
    repository = SupabaseAuthRepository(client, copy);
  });
  tearDown(() => client.dispose());

  Matcher fails(String message) => throwsA(
    isA<AppFailure>().having((e) => e.message, 'message', contains(message)),
  );
  const draft = SignUpDraft(
    name: 'Aina',
    email: 'aina@example.com',
    password: 'secret12',
    currency: 'MYR',
  );

  test('sign-in returns the account, and restore finds it again', () async {
    final account = await repository.signIn('aina@example.com', 'secret12');
    expect(account.name, 'Aina');
    expect(account.currency, 'MYR');
    expect(account.email, 'aina@example.com');
    expect((await repository.restore())!.id, account.id);
  });

  test('the account is remembered on this device until signing out', () async {
    expect(await repository.savedAccount(), isNull);
    final account = await repository.signIn('aina@example.com', 'secret12');
    routes['/rest/v1/profiles'] = (_) => throw http.ClientException('down');
    await expectLater(repository.restore(), throwsA(isA<OfflineFailure>()));
    expect((await repository.savedAccount())!.id, account.id);
    await repository.signOut();
    expect(copy.value, isNull);
    expect(await repository.savedAccount(), isNull);
  });

  test('restore without a session makes no request', () async {
    expect(await repository.restore(), isNull);
    expect(requests, isEmpty);
  });

  test('sign-up needing confirmation returns null and sends details', () async {
    routes['/auth/v1/signup'] = (_) => _json(_user);
    expect(await repository.signUp(draft), isNull);
    expect((jsonDecode(requests.single.body) as Map)['data'], {
      'name': 'Aina',
      'currency': 'MYR',
    });
  });

  for (final (code, message) in [
    ('invalid_credentials', 'incorrect'),
    ('email_not_confirmed', 'Confirm your email'),
    ('over_email_send_rate_limit', 'Too many attempts'),
    ('unknown_code', 'Something went wrong'),
  ]) {
    test('explains $code', () async {
      routes['/auth/v1/token'] = (_) =>
          _json({'error_code': code, 'msg': 'raw'}, 400);
      await expectLater(repository.signIn('a@b.co', 'x'), fails(message));
    });
  }

  test('explains a missing connection', () async {
    routes['/auth/v1/token'] = (_) => throw http.ClientException('down');
    await expectLater(repository.signIn('a@b.co', 'x'), fails('connection'));
  });

  test('a server problem is not reported as a missing connection', () async {
    routes['/auth/v1/token'] = (_) => _json({'msg': 'raw'}, 503);
    await expectLater(repository.signIn('a@b.co', 'x'), fails('problem'));
  });

  test('explains when the email sender fails', () async {
    routes['/auth/v1/recover'] = (_) => _json({
      'code': 500,
      'error_code': 'unexpected_failure',
      'msg': 'Error sending recovery email',
    }, 500);
    await expectLater(
      repository.sendResetCode('a@b.co'),
      fails('email could not be sent'),
    );
  });

  test('missing tables fail the sign-in and leave no session', () async {
    routes['/rest/v1/profiles'] = (_) =>
        _json({'code': 'PGRST205', 'message': 'raw'}, 404);
    await expectLater(repository.signIn('a@b.co', 'x'), fails('not set up'));
    expect(client.auth.currentSession, isNull);
  });

  test('restore keeps the session when the profile cannot load', () async {
    await repository.signIn('a@b.co', 'x');
    routes['/rest/v1/profiles'] = (_) => throw http.ClientException('down');
    await expectLater(repository.restore(), fails('connection'));
    expect(client.auth.currentSession, isNotNull);
  });

  group('password reset', () {
    setUp(() {
      routes['/auth/v1/verify'] = (_) => _json(_session());
      routes['/auth/v1/user'] = (_) => _json(_user);
    });
    Future<Account> reset([String password = 'newpass12']) =>
        repository.resetPassword(
          email: 'Aina@example.com',
          code: '123456',
          password: password,
        );
    List<String> paths() => [for (final r in requests) r.url.path];

    test('asks Supabase to email a code', () async {
      routes['/auth/v1/recover'] = (_) => _json({});
      await repository.sendResetCode('aina@example.com');
      expect(jsonDecode(requests.single.body)['email'], 'aina@example.com');
    });

    test('checks the code, changes the password and signs in', () async {
      expect((await reset()).name, 'Aina');
      expect(paths(), [
        '/auth/v1/verify',
        '/auth/v1/user',
        '/rest/v1/profiles',
      ]);
      final verify = jsonDecode(requests[0].body) as Map;
      expect(verify['type'], 'recovery');
      expect(verify['token'], '123456');
      expect(requests[1].method, 'PUT');
      expect(jsonDecode(requests[1].body)['password'], 'newpass12');
    });

    test('a wrong code changes nothing', () async {
      routes['/auth/v1/verify'] = (_) =>
          _json({'error_code': 'otp_expired', 'msg': 'raw'}, 403);
      await expectLater(reset(), fails('wrong or has expired'));
      expect(paths(), ['/auth/v1/verify']);
      expect(client.auth.currentSession, isNull);
    });

    test('a refused password can be retried without a new code', () async {
      routes['/auth/v1/user'] = (_) =>
          _json({'error_code': 'weak_password', 'msg': 'raw'}, 422);
      await expectLater(reset('password'), fails('stronger'));
      routes['/auth/v1/user'] = (_) => _json(_user);
      await reset();
      expect(paths().where((p) => p == '/auth/v1/verify'), hasLength(1));
    });

    test('reusing the current password still signs in', () async {
      routes['/auth/v1/user'] = (_) =>
          _json({'error_code': 'same_password', 'msg': 'raw'}, 422);
      expect((await reset()).name, 'Aina');
    });

    test('says the password changed if only the profile fails', () async {
      routes['/rest/v1/profiles'] = (_) => throw http.ClientException('down');
      await expectLater(reset(), fails('Your password was changed'));
      expect(client.auth.currentSession, isNull);
    });
  });

  group('account deletion', () {
    const rpc = '/rest/v1/rpc/delete_account';
    setUp(() async {
      await repository.signIn('aina@example.com', 'x');
      requests.clear();
      routes[rpc] = (_) => http.Response('', 204);
    });
    void refusePassword() =>
        routes['/auth/v1/token'] = (_) =>
            _json({'error_code': 'invalid_credentials', 'msg': 'raw'}, 400);
    bool deleted() => requests.any((r) => r.url.path == rpc);

    test('checks the password, deletes and signs out', () async {
      await repository.deleteAccount('secret');
      expect(
        [for (final r in requests.take(2)) r.url.path],
        ['/auth/v1/token', rpc],
      );
      final login = jsonDecode(requests.first.body) as Map;
      expect(login['email'], 'aina@example.com');
      expect(login['password'], 'secret');
      expect(client.auth.currentSession, isNull);
    });

    test('a wrong password deletes nothing', () async {
      refusePassword();
      routes['/auth/v1/user'] = (_) => _json(_user);
      await expectLater(
        repository.deleteAccount('wrong'),
        fails('password is incorrect'),
      );
      expect(deleted(), isFalse);
      expect(client.auth.currentSession, isNotNull);
    });

    test('a failed deletion keeps the session', () async {
      routes[rpc] = (_) => throw http.ClientException('down');
      await expectLater(
        repository.deleteAccount('secret'),
        fails('Cannot reach'),
      );
      expect(client.auth.currentSession, isNotNull);
    });

    test('a retry after a lost reply finishes signing out', () async {
      refusePassword();
      routes['/auth/v1/user'] = (_) =>
          _json({'error_code': 'user_not_found', 'msg': 'raw'}, 403);
      await repository.deleteAccount('secret');
      expect(client.auth.currentSession, isNull);
    });

    test('explains when the database function is missing', () async {
      routes[rpc] = (_) => _json({'code': 'PGRST202', 'message': 'raw'}, 404);
      await expectLater(
        repository.deleteAccount('secret'),
        fails('not set up yet'),
      );
    });
  });

  test('sign-out works offline and reports the session end', () async {
    await repository.signIn('a@b.co', 'x');
    routes['/auth/v1/logout'] = (_) => throw http.ClientException('down');
    final ended = expectLater(repository.sessionEnded, emits(anything));
    await repository.signOut();
    await ended;
    expect(client.auth.currentSession, isNull);
  });
}
