import 'package:campus_notify/ai/ai_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('API key dikirim lewat header, bukan query string', () async {
    FlutterSecureStorage.setMockInitialValues({'ai_api_key': 'test-key-123'});
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        '{"candidates":[{"content":{"parts":[{"text":"ok"}]}}]}',
        200,
      );
    });

    final service = AiService(client: client);
    final result = await service.ask('Halo');

    expect(result, 'ok');
    expect(captured.url.toString(), isNot(contains('key=')));
    expect(captured.headers['x-goog-api-key'], 'test-key-123');
    expect(captured.headers['Content-Type'], contains('application/json'));
  });

  test('pesan error tidak membocorkan API key', () async {
    FlutterSecureStorage.setMockInitialValues({
      'ai_api_key': 'super-secret-key',
    });
    final client = MockClient(
      (request) async => http.Response(
        '{"error":{"message":"invalid key super-secret-key"}}',
        400,
      ),
    );

    final service = AiService(client: client);

    await expectLater(
      service.ask('Halo'),
      throwsA(
        predicate<Object>(
          (error) => !error.toString().contains('super-secret-key'),
        ),
      ),
    );
  });

  test('API key kosong ditolak sebelum request', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final service = AiService(
      client: MockClient((request) async => http.Response('{}', 200)),
    );

    await expectLater(service.ask('Halo'), throwsA(isA<Exception>()));
  });
}
