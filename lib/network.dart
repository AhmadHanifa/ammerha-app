import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:http/retry.dart';

http.Client boundedClient() => RetryClient(
  _Timed(),
  retries: 1,
  when: (r) => r.request?.method == 'GET' && [502, 503, 504].contains(r.statusCode),
  whenError: (_, _) => false,
);

class _Timed extends http.BaseClient {
  final _inner = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest req) async {
    final limit = Duration(seconds: req.url.path.contains('/storage/') ? 45 : 12);
    final stop = Completer<void>();
    final timer = Timer(limit, stop.complete);
    try {
      final copy = http.AbortableStreamedRequest(req.method, req.url, abortTrigger: stop.future)
        ..headers.addAll(req.headers)
        ..contentLength = req.contentLength
        ..followRedirects = req.followRedirects
        ..maxRedirects = req.maxRedirects;
      final stream = req.finalize();
      unawaited(
        copy.sink
            .addStream(stream)
            .then(
              (_) => copy.sink.close(),
              onError: (Object e) {
                copy.sink.addError(e);
                return copy.sink.close();
              },
            ),
      );
      final res = await _inner.send(copy).timeout(limit);
      return http.StreamedResponse(
        _body(res.stream, timer, limit),
        res.statusCode,
        headers: res.headers,
        contentLength: res.contentLength,
        request: req,
        reasonPhrase: res.reasonPhrase,
        isRedirect: res.isRedirect,
        persistentConnection: res.persistentConnection,
      );
    } catch (_) {
      timer.cancel();
      rethrow;
    }
  }

  Stream<List<int>> _body(Stream<List<int>> body, Timer timer, Duration limit) async* {
    try {
      yield* body.timeout(limit);
    } finally {
      timer.cancel();
    }
  }

  @override
  void close() => _inner.close();
}
