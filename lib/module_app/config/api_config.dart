/// Shared API configuration for local development and online builds.
/// Set CAMPUSHUB_API_BASE_URL to an HTTPS origin for an online APK.
/// Default builds use localhost. A LAN or emulator host must be selected explicitly.
class ApiConfig {
  ApiConfig._();

  static const String publicBaseUrl = String.fromEnvironment(
    'CAMPUSHUB_API_BASE_URL',
  );
  static const bool usesPublicServer = publicBaseUrl != '';
  static final String? _onlineBaseUrl = _readPublicBaseUrl();

  static String? _readPublicBaseUrl() {
    if (!usesPublicServer) return null;
    final uri = Uri.tryParse(publicBaseUrl.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError(
        'CAMPUSHUB_API_BASE_URL must be an HTTPS origin without credentials, '
        'a path, query, or fragment.',
      );
    }
    return uri.origin;
  }

  /// Local development through the PC loopback or Android USB forwarding.
  /// Override it at launch with `--dart-define=CAMPUSHUB_HOST_IP=<IP>`.
  static const String hostIp = String.fromEnvironment(
    'CAMPUSHUB_HOST_IP',
    defaultValue: '127.0.0.1',
  );

  static const int port = 8000;
  static const int chatPort = 8001;

  /// Set automatically when the app successfully reaches the server.
  static String? _activeBaseUrl;

  static void recordWorkingBaseUrl(String baseUrl) {
    final trimmed = baseUrl.replaceAll(RegExp(r'/+$'), '');
    if (usesPublicServer) {
      // Online builds stay on their configured origin, including after errors.
      if (trimmed == ApiConfig.baseUrl) _activeBaseUrl = ApiConfig.baseUrl;
      return;
    }
    if (Uri.tryParse(trimmed)?.scheme == 'http') {
      _activeBaseUrl = trimmed;
    }
  }

  static String get effectiveBaseUrl => _activeBaseUrl ?? baseUrl;

  static String get baseUrl => _onlineBaseUrl ?? 'http://$hostIp:$port';

  static String get mobileApi => '$effectiveBaseUrl/api/mobile';

  static String get chatHttpUrl {
    if (usesPublicServer) return '$baseUrl/chat';
    final uri = Uri.tryParse(effectiveBaseUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return Uri(
        scheme: uri.scheme.isEmpty ? 'http' : uri.scheme,
        host: uri.host,
        port: chatPort,
      ).toString();
    }
    return 'http://$hostIp:$chatPort';
  }

  static String get chatWebSocketUrl {
    if (usesPublicServer) {
      return Uri.parse(
        baseUrl,
      ).replace(scheme: 'wss', path: '/chat/ws').toString();
    }
    final uri = Uri.tryParse(chatHttpUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return Uri(
        scheme: uri.scheme == 'https' ? 'wss' : 'ws',
        host: uri.host,
        port: uri.hasPort ? uri.port : chatPort,
        path: '/ws',
      ).toString();
    }
    return 'ws://$hostIp:$chatPort/ws';
  }

  /// Do not probe old Wi-Fi addresses when the local server is down.
  static List<String> get serverBaseUrls {
    return <String>{?_activeBaseUrl, baseUrl}.toList(growable: false);
  }

  static List<String> get mobileApiUrls => serverBaseUrls
      .map((baseUrl) => '$baseUrl/api/mobile')
      .toList(growable: false);
}
