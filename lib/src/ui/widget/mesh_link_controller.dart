import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mesh_sdk_flutter/src/mesh_sdk_version.dart';
import 'package:mesh_sdk_flutter/src/model/integration_access_token.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_configuration.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_error_type.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_event.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_internal_event.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_result.dart';
import 'package:mesh_sdk_flutter/src/model/success/success.dart';
import 'package:mesh_sdk_flutter/src/ui/theme.dart';
import 'package:mesh_sdk_flutter/src/util/app_url.dart';
import 'package:mesh_sdk_flutter/src/util/constants.dart';
import 'package:mesh_sdk_flutter/src/util/link_uri.dart';
import 'package:mesh_sdk_flutter/src/util/logger.dart';
import 'package:mesh_sdk_flutter/src/util/new_task_launcher.dart';
import 'package:mesh_sdk_flutter/src/util/redact_uri.dart';
import 'package:mesh_sdk_flutter/src/util/theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A controller for managing the Mesh Link web view.
/// This uses [WebViewController] and adds our own logic on top.
class MeshLinkController {
  MeshLinkController({
    required this.configuration,
    required this.onInternalEvent,
    required this.onEvent,
    required this.onError,
    required this.onSuccess,
  });

  final MeshConfiguration configuration;
  final ValueChanged<MeshInternalEvent> onInternalEvent;
  final ValueChanged<MeshEvent> onEvent;
  final ValueChanged<MeshErrorType> onError;
  final ValueChanged<SuccessPayload> onSuccess;

  WebViewController? _webViewController;
  late Brightness _brightness;
  bool _isExternalAppOpened = false;

  /// The document the WebView shows now. Null while a blocked page unloads.
  /// iOS reports URL changes that never load, so only a page load or an
  /// Android commit moves it.
  Uri? _currentUri;

  /// The Link page from the link token. Only this origin may use the bridge.
  Uri? _linkUri;

  /// Set once the access tokens are in the current page, so a repeated
  /// `loaded` does not inject them again.
  bool _tokensInjected = false;

  Brightness get brightness => _brightness;

  /// True only while the WebView shows the Link page from the link token.
  bool get _isOnLinkOrigin => _isLinkOrigin(_currentUri);

  /// The WebView callbacks mean different things per platform. On Android a
  /// URL change means a page committed, and a page finish can come for a
  /// navigation that was cancelled. On iOS a URL change can belong to a
  /// navigation that is then prevented, and a page finish comes only for a
  /// page that loaded.
  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  /// True when [uri] has the https origin of the Link page from the link
  /// token.
  bool _isLinkOrigin(Uri? uri) {
    final linkUri = _linkUri;
    return uri != null &&
        linkUri != null &&
        uri.scheme == 'https' &&
        uri.host == linkUri.host &&
        uri.port == linkUri.port;
  }

  bool get isInitialized => _webViewController != null;

  WebViewController get webViewController {
    if (_webViewController == null) {
      throw StateError('WebViewController is not initialized');
    }

    return _webViewController!;
  }

  Future<bool> canGoBack() async => _webViewController?.canGoBack() ?? false;

  Future<void> goBack() async {
    await _webViewController?.runJavaScript('window.history.go(-1)');
  }

  /// Call when the host app returns to the foreground. The latest Link never
  /// changes its URL, so the URL-change reset alone would block every later
  /// launch.
  void onAppResumed() {
    _isExternalAppOpened = false;
  }

  /// Initialize the controller using [configuration].
  Future<void> init(BuildContext context) async {
    try {
      final uri = buildLinkUri(configuration);

      await _initWebViewController(uri);
      if (!context.mounted) {
        return;
      }

      _initStyle(context, uri);
    } catch (e, s) {
      // The exception text can echo the raw link token, so log the type only.
      logger.severe(
        'Error initializing MeshLinkPage: ${e.runtimeType}',
        null,
        s,
      );
      onError(MeshErrorType.connectionError);
    }
  }

  Future<void> _initWebViewController(Uri uri) async {
    _linkUri = uri;

    final controller = WebViewController();
    await Future.wait([
      controller.setBackgroundColor(Colors.transparent),
      controller.setJavaScriptMode(JavaScriptMode.unrestricted),
      controller.setOnConsoleMessage(_onJsConsoleMessage),
      controller.addJavaScriptChannel(
        'JSBridge',
        onMessageReceived: (jsMessage) {
          _onJsMessageReceived(jsMessage.message);
        },
      ),
      controller.setNavigationDelegate(
        NavigationDelegate(
          onHttpAuthRequest: (navigation) {
            logger.info('HTTP auth request: ${navigation.host}');
          },
          // Only a new document changes the origin that may use the bridge.
          // This runs only for an allowed navigation, so a prevented one
          // never moves it. A new page also has no tokens yet.
          onPageStarted: (url) {
            _currentUri = Uri.tryParse(url);
            _tokensInjected = false;
          },
          // On iOS, the page that loaded, also after a redirect that
          // onPageStarted did not see. Android uses onUrlChange for this.
          onPageFinished: (url) {
            if (!_isAndroid) {
              _currentUri = Uri.tryParse(url);
            }
          },
          onUrlChange: (navigation) {
            logger.info('URL changed: ${redactUri(navigation.url)}');
            final newUrl = navigation.url;
            if (newUrl == null) {
              return;
            }

            // Uri.parse throws a FormatException that echoes the whole URL
            // into host crash reports, so parse safely.
            final newUri = Uri.tryParse(newUrl);
            if (newUri == null) {
              return;
            }

            if (isAppUrlChange(newUrl)) {
              logger.info('app redirect: ${redactUri(newUri)}');
              unawaited(_launchExternalUri(newUri, isApp: true));
              return;
            }

            // On Android some loads skip the navigation request (for
            // example a form POST), so check the page that commits too.
            // iOS asks the navigation request for every load, so it skips
            // this. about:blank is whitelisted, so the blank page below does
            // not come back here.
            if (_isAndroid &&
                configuration.isDomainWhitelistEnabled &&
                !isWhitelistedOrigin(newUrl)) {
              logger.severe('Blocked page: ${redactUri(newUri)}');
              _currentUri = null;
              unawaited(controller.loadRequest(Uri.parse('about:blank')));
              onError(MeshErrorType.connectionError);
              return;
            }

            if (_isAndroid) {
              _currentUri = newUri;
            }

            final isLinkHost = _isLinkOrigin(newUri);
            if (_isExternalAppOpened && isLinkHost) {
              _isExternalAppOpened = false;
            }

            onInternalEvent(ShowNativeNavBar(show: !isLinkHost));
          },
          onNavigationRequest: (navigation) {
            logger.info('Navigation request: ${redactUri(navigation.url)}');
            final uri = Uri.tryParse(navigation.url);
            if (uri == null) {
              logger.severe('Blocked unparsable navigation URL');
              return NavigationDecision.prevent;
            }

            if (isExternallyOpenedOrigin(navigation.url)) {
              logger.info(
                'Externally opened origin, opening in external browser: '
                '${redactUri(uri)}',
              );
              unawaited(_launchExternalUri(uri, isApp: false));
              return NavigationDecision.prevent;
            }

            if (isAppUrlChange(navigation.url)) {
              logger.info('Opening app link: ${redactUri(uri)}');
              unawaited(_launchExternalUri(uri, isApp: true));
              return NavigationDecision.prevent;
            }

            if (configuration.isDomainWhitelistEnabled &&
                !isWhitelistedOrigin(navigation.url)) {
              logger.severe('Blocked navigation to: ${redactUri(uri)}');
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
          onHttpError: (error) {
            logger.warning(
              'HTTP error ${error.response?.statusCode}. '
              'Request (${redactUri(error.request?.uri)}). '
              'Response ${redactUri(error.response?.uri)}',
            );
          },
          onWebResourceError: (error) {
            logger.warning(
              'Web resource error: ${error.errorCode} - ${error.description}',
            );
            if (error.isForMainFrame ?? false) {
              unawaited(_syncCurrentUri(controller));
            }
          },
        ),
      ),
    ]);

    _currentUri = uri;
    await controller.loadRequest(uri);

    _webViewController = controller;
  }

  /// A failed load leaves the last page on screen, so read back which page
  /// that is. If that fails, the bridge stays closed.
  Future<void> _syncCurrentUri(WebViewController controller) async {
    try {
      final url = await controller.currentUrl();
      _currentUri = url == null ? null : Uri.tryParse(url);
    } catch (e) {
      // The error text can echo the URL, so log the type only.
      logger.warning('Could not read the current URL: ${e.runtimeType}');
      _currentUri = null;
    }
  }

  void _initStyle(BuildContext context, Uri uri) {
    final theme = resolveTheme(uri, configuration.theme);

    final brightness = switch (theme) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };

    onBrightnessChanged(brightness);
    _brightness = brightness;
  }

  /// Callback when a JavaScript console message is received.
  /// We use this to log messages from the JS side, based on level.
  void _onJsConsoleMessage(JavaScriptConsoleMessage consoleMessage) {
    final log = switch (consoleMessage.level) {
      JavaScriptLogLevel.error => logger.severe,
      JavaScriptLogLevel.warning => logger.warning,
      JavaScriptLogLevel.debug => logger.fine,
      JavaScriptLogLevel.info => logger.info,
      JavaScriptLogLevel.log => logger.info,
    };

    log('(JS) ${consoleMessage.message}');
  }

  /// Callback when a custom message is received from the JS side.
  /// This is used to parse events (internal and external),
  /// and results (success and error).
  void _onJsMessageReceived(String message) {
    // Only the Link page may send events and results. Do not log the
    // message, because it can hold tokens.
    if (!_isOnLinkOrigin) {
      logger.warning('Ignored a bridge message from outside the Link page');
      return;
    }

    logger.fine('JS message received: $message');
    final json = jsonDecode(message);
    if (json is! Map<String, dynamic>) {
      logger.warning('Invalid JS message format: $message');
      return;
    }

    final internalEvent = MeshInternalEvent.fromJson(json);
    if (internalEvent != null) {
      logger.info('Internal event received: ${internalEvent.runtimeType}');
      onInternalEvent(internalEvent);
      return;
    }

    final event = MeshEvent.fromJson(json);
    if (event != null) {
      logger.info('Event received: ${event.runtimeType}');
      if (event is LoadedEvent) {
        unawaited(_onLoaded());
      }

      onEvent(event);
      return;
    }

    final result = MeshResult.fromJson(json);
    if (result != null) {
      logger.info('Result received: ${result.runtimeType}');
      result.when(
        success: (result) => onSuccess(result.payload),
        error: (error) => onError(error.type),
      );
      return;
    }

    logger
      ..warning('Unhandled JS message type: ${json['type']}')
      // Build the keys string lazily so nothing is allocated when FINE logging
      // is disabled (the logger defaults to INFO).
      ..fine(() => 'Unhandled JS message keys: ${json.keys.toList()}');
  }

  /// Returns true if a store URL launch was scheduled ([_isExternalAppOpened]
  /// is cleared first).
  bool _tryStoreFallbackFromAppUri(Uri uri) {
    final storeUrl = getStoreUriFromAppUri(uri);
    if (storeUrl == null) {
      return false;
    }
    logger.info('External app not found. Trying store link...');
    _isExternalAppOpened = false;
    unawaited(_launchExternalUri(storeUrl, isApp: false));
    return true;
  }

  /// Android opens every external link in its own task (launchInNewTask), and
  /// a failed launch throws. iOS has no tasks, so it keeps url_launcher.
  Future<bool> _launchExternalApplication(Uri uri) async {
    if (_isAndroid) {
      await launchInNewTask(uri);
      return true;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      logger.info(
        'Launch of external application returned false for URI: '
        '${redactUri(uri)}',
      );
    }
    return launched;
  }

  Future<void> _launchExternalUri(Uri uri, {required bool isApp}) async {
    if (_isExternalAppOpened) {
      logger.warning(
        'External app already opened, ignoring: ${redactUri(uri)}',
      );
      unawaited(goBack());
      return;
    }

    _isExternalAppOpened = true;
    try {
      if (!await _launchExternalApplication(uri)) {
        if (isApp && _tryStoreFallbackFromAppUri(uri)) {
          return;
        }
        _isExternalAppOpened = false;
        return;
      }
    } on PlatformException catch (e, s) {
      if (isApp && e.code == activityNotFoundCode) {
        if (_tryStoreFallbackFromAppUri(uri)) {
          return;
        }
      } else {
        // The platform message can echo the launched URI, so log the code only.
        logger.severe(
          'Unexpected platform error launching ${redactUri(uri)}: ${e.code}',
          null,
          s,
        );
      }
      _isExternalAppOpened = false;
    }
  }

  Future<void> _onLoaded() async {
    final stringBuffer = StringBuffer(
      "window.meshSdkPlatform='flutter';"
      "window.meshSdkVersion='$sdkVersion';",
    );

    final integrationAccessTokens = configuration.integrationAccessTokens;
    final linkUri = _linkUri;
    if (integrationAccessTokens.isNotEmpty &&
        !_tokensInjected &&
        linkUri != null) {
      _tokensInjected = true;
      stringBuffer.write(
        accessTokensScript(linkUri.origin, integrationAccessTokens),
      );
      logger.info('Injecting ${integrationAccessTokens.length} accessToken(s)');
    }

    await _webViewController!.runJavaScript(stringBuffer.toString());
  }
}

/// Script that sets `window.accessTokens`, but only when the page that runs
/// it has the origin [linkOrigin]. A page cannot fake its own origin, so a
/// page that posts `loaded` while Link loads never gets the tokens.
@visibleForTesting
String accessTokensScript(
  String linkOrigin,
  List<IntegrationAccessToken> tokens,
) {
  // Double-encoded so the JS side receives a string, not an object.
  // Link UI expects JSON.parse(window.accessTokens) to work.
  final tokensJsonString = json.encode(tokens.map((e) => e.toJson()).toList());
  return 'if(window.location.origin===${json.encode(linkOrigin)})'
      '{window.accessTokens=${json.encode(tokensJsonString)};}';
}
