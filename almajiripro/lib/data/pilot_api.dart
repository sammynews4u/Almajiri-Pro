import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef PilotData = Map<String, dynamic>;

class PilotError implements Exception {
  const PilotError(this.message, {this.expired = false});
  final String message;
  final bool expired;
  @override
  String toString() => message;
}

abstract interface class PilotGateway {
  Future<PilotData> send(String action, [Map<String, String>? fields]);
  void close();
}

/// Mobile-only transport. Authenticate to a single build-time origin, keep
/// session material in memory and never follow redirects to another host.
class PilotApi implements PilotGateway {
  PilotApi(this.origin, {bool testLoopback = false}) {
    final loopback =
        testLoopback && origin.scheme == 'http' && origin.host == '127.0.0.1';
    if ((origin.scheme != 'https' && !loopback) ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        !['', '/'].contains(origin.path)) {
      throw const PilotError('Configure a trusted HTTPS portal origin.');
    }
  }
  final Uri origin;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  final _cookies = <String, Cookie>{};
  String _csrf = '';
  @override
  Future<PilotData> send(String action, [Map<String, String>? fields]) async {
    if (!RegExp('^[a-z]+\$').hasMatch(action)) {
      throw const PilotError('Unknown request.');
    }
    try {
      if (action == 'login') {
        _cookies.clear();
        _csrf = '';
        await _request('csrf', null).timeout(const Duration(seconds: 15));
      }
      return await _request(
        action,
        fields,
      ).timeout(const Duration(seconds: 20));
    } on PilotError {
      rethrow;
    } on Exception {
      throw const PilotError(
        'Connection interrupted. Refresh to check the result before retrying.',
      );
    } finally {
      if (action == 'logout') {
        _cookies.clear();
        _csrf = '';
      }
    }
  }

  Future<PilotData> _request(String action, Map<String, String>? fields) async {
    final uri = origin.resolve('/api/v1/$action/');
    final req = await _http.openUrl(fields == null ? 'GET' : 'POST', uri);
    req.followRedirects = false;
    req.cookies.addAll(_cookies.values);
    req.headers.set('Accept', 'application/json');
    if (fields != null) {
      req.headers.set('Origin', origin.origin);
      req.headers.set('X-CSRFToken', _csrf);
      req.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
        charset: 'utf-8',
      );
      final body = utf8.encode(Uri(queryParameters: fields).query);
      req.contentLength = body.length;
      req.add(body);
    }
    final resp = await req.close();
    final body = await resp.transform(utf8.decoder).join();
    for (final c in resp.cookies) {
      if (c.maxAge == 0) {
        _cookies.remove(c.name);
      } else {
        _cookies[c.name] = c;
      }
    }
    final data = resp.headers.contentType?.mimeType == 'application/json'
        ? jsonDecode(body) as PilotData
        : <String, dynamic>{};
    if (resp.statusCode != 200 || data.isEmpty) {
      final expired = [401, 403].contains(resp.statusCode);
      throw PilotError(
        data['error'] ??
            (expired
                ? 'Sign in again.'
                : 'Request unavailable. Refresh before retrying.'),
        expired: expired,
      );
    }
    _csrf = data['csrf'] ?? _csrf;
    return data;
  }

  @override
  void close() {
    _cookies.clear();
    _csrf = '';
    _http.close(force: true);
  }
}
