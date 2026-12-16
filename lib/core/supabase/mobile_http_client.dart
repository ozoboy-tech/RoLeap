import 'dart:async';
import 'dart:io';

import 'package:http/http.dart';
import 'package:http/io_client.dart';

/// Limite l'attente sans relancer automatiquement une demande d'e-mail.
/// Fermer le transport coupe aussi les lectures bloquées sur un réseau instable.
final class MobileHttpClient extends BaseClient {
  MobileHttpClient(this.host);
  final String host;

  static const _timeout = Duration(seconds: 20);
  static IOClient _open() =>
      IOClient(HttpClient()..connectionTimeout = _timeout);
  IOClient _client = _open();

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final url = request.url;
    if (url.scheme != 'https' ||
        url.host != host ||
        url.port != 443 ||
        url.userInfo.isNotEmpty) {
      throw ClientException('Destination refusée');
    }
    request.followRedirects = false;
    final client = _client;
    final timer = Timer(_timeout, () {
      if (identical(_client, client)) _client = _open();
      client.close();
    });
    try {
      final response = await client.send(request);
      // La limite couvre aussi la lecture du corps de la réponse.
      return StreamedResponse(
        _body(response, timer),
        response.statusCode,
        request: request,
        headers: response.headers,
        reasonPhrase: response.reasonPhrase,
        contentLength: response.contentLength,
      );
    } catch (_) {
      timer.cancel();
      rethrow;
    }
  }

  Stream<List<int>> _body(StreamedResponse response, Timer timer) async* {
    try {
      yield* response.stream;
    } finally {
      timer.cancel();
    }
  }

  @override
  void close() => _client.close();
}
