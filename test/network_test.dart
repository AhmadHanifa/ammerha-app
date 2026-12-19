import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ammerha/network.dart';

void main() {
  test('transient read retries once, write is never replayed', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final client = boundedClient();
    addTearDown(() async {
      client.close();
      await server.close(force: true);
    });
    int reads = 0, writes = 0;
    server.listen((req) async {
      await req.drain<void>();
      if (req.method == 'GET') {
        reads++;
        req.response.statusCode = reads == 1 ? 503 : 200;
      } else {
        writes++;
        req.response.statusCode = 503;
      }
      req.response.write('ok');
      await req.response.close();
    });
    final uri = Uri.parse('http://127.0.0.1:${server.port}/');
    expect((await client.get(uri)).statusCode, 200);
    expect((await client.post(uri, body: 'data')).statusCode, 503);
    expect([reads, writes], [2, 1]);
  });
}
