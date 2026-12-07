import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/errors.dart';

class Health {
  const Health({required this.ghostscript, required this.libreoffice, required this.maxUploadMb});

  factory Health.fromJson(Map<String, dynamic> json) {
    final caps = (json['capabilities'] as Map?) ?? const {};
    final limits = (json['limits'] as Map?) ?? const {};
    return Health(
      ghostscript: caps['ghostscript'] == true,
      libreoffice: caps['libreoffice'] == true,
      maxUploadMb: (limits['maxUploadMb'] as num?)?.toInt() ?? 100,
    );
  }

  final bool ghostscript;
  final bool libreoffice;
  final int maxUploadMb;
}

class UploadResult {
  const UploadResult(this.bytes, this.headers);
  final Uint8List bytes;
  final Map<String, String> headers;
}

/// Cliente da API do servidor do PDFPAINEL (`/api/health`, `/api/pdf/*`, `/api/convert/*`).
class ApiClient {
  ApiClient(this.baseUrl, {http.Client? client}) : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  ({DateTime at, Future<Health> health})? _cache;

  /// Estado e capacidades do servidor (com cache de 60 s).
  Future<Health> health({bool force = false}) {
    final c = _cache;
    if (!force && c != null && DateTime.now().difference(c.at) < const Duration(seconds: 60)) return c.health;
    final f = _fetchHealth();
    _cache = (at: DateTime.now(), health: f);
    f.catchError((_) {
      _cache = null;
      return const Health(ghostscript: false, libreoffice: false, maxUploadMb: 0);
    });
    return f;
  }

  Future<Health> _fetchHealth() async {
    if (baseUrl.isEmpty) throw const ApiClientError('Nenhum servidor configurado.');
    final res = await _client.get(Uri.parse('$baseUrl/api/health')).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw ApiClientError('HTTP ${res.statusCode}', status: res.statusCode);
    return Health.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Envia o arquivo para processamento, reportando o progresso do envio (0..1).
  Future<UploadResult> upload(
    String path, {
    required Uint8List bytes,
    required String filename,
    Map<String, String> fields = const {},
    void Function(double fraction)? onUploadProgress,
    bool Function()? isCancelled,
  }) async {
    final req = _ProgressRequest('POST', Uri.parse('$baseUrl$path'), onUploadProgress, isCancelled)
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    http.StreamedResponse res;
    try {
      res = await _client.send(req).timeout(const Duration(minutes: 15));
    } on ApiClientError {
      rethrow;
    } on TimeoutException {
      throw const ApiClientError('O servidor demorou demais para responder.');
    } catch (_) {
      if (isCancelled?.call() ?? false) throw const CancelledError();
      throw const ApiClientError('Falha de conexão com o servidor. Verifique sua internet.');
    }
    final body = await res.stream.toBytes();
    if (isCancelled?.call() ?? false) throw const CancelledError();
    if (res.statusCode >= 200 && res.statusCode < 300) return UploadResult(body, res.headers);
    var message = 'O servidor não conseguiu processar o arquivo.';
    String? code;
    try {
      final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
      final err = json['error'] as Map<String, dynamic>?;
      message = (err?['message'] as String?) ?? message;
      code = err?['code'] as String?;
    } catch (_) {
      if (res.statusCode == 413) message = 'O arquivo é grande demais para o servidor.';
    }
    throw ApiClientError(message, status: res.statusCode, code: code);
  }
}

/// Multipart que conta os bytes enviados (em plataformas nativas o envio é em fluxo).
class _ProgressRequest extends http.MultipartRequest {
  _ProgressRequest(super.method, super.url, this.onProgress, this.isCancelled);

  final void Function(double)? onProgress;
  final bool Function()? isCancelled;

  @override
  http.ByteStream finalize() {
    final stream = super.finalize();
    final total = contentLength;
    var sent = 0;
    return http.ByteStream(stream.transform(StreamTransformer.fromHandlers(handleData: (data, sink) {
      if (isCancelled?.call() ?? false) {
        sink.addError(const CancelledError());
        sink.close();
        return;
      }
      sent += data.length;
      if (total > 0) onProgress?.call(sent / total);
      sink.add(data);
    })));
  }
}
