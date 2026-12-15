import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stark/frontend/api_client.dart';

void main() {
  test('le client décode la réponse health', () async {
    final client = StarkApiClient(
      baseUrl: 'http://127.0.0.1:8080/',
      client: MockClient((request) async => http.Response(jsonEncode({'status': 'ok'}), 200)),
    );

    expect((await client.health())['status'], 'ok');
    client.close();
  });

  test('le client transforme une erreur HTTP en exception métier', () async {
    final client = StarkApiClient(
      baseUrl: 'http://127.0.0.1:8080',
      client: MockClient((request) async => http.Response(jsonEncode({'error': 'Stock insuffisant'}), 400)),
    );

    expect(() => client.createOrder('group', []), throwsA(isA<StarkApiException>()));
    client.close();
  });
}
