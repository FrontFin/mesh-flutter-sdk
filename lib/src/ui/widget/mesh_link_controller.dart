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

  /// The document the bridge trusts. Null while a blocked page unloads.
  /// Set only through [_setCurrentUri].
  Uri? _currentUri;

  /// The Link page from the link token. Only this origin may use the bridge.
  Uri? _linkUri;

  /// Counts page starts, commits, finishes and load errors, so a slow
  /// currentUrl() read can tell that a newer page event came first.
  int _pageEventCount = 0;

  /// True on iOS from a Link page start until the current page changes. Then
  /// currentUrl() can return the Link URL before that page loaded.
  bool _isLinkStartPending = false;

  /// True when the bridge dropped a message since the Link page was last
  /// trusted. Link may have sent `loaded` before its page was trusted.
  bool _isMessageDropped = false;

  Brightness get brightness => _brightness;

  /// True only while the WebView shows the Link page from the link token.
  bool get _isOnLinkOrigin => _isLinkOrigin(_currentUri);

  /// The WebView callbacks mean different things per platform. On Android a
  /// URL change means a page committed, and a page finish can come for a
  /// navigation that was cancelled. On iOS a URL change can belong to a
  /// navigation that is then prevented, and a page finish comes only for a
  /// page that loaded.
  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  /// Sets the document the bridge trusts. When this makes the Link page
  /// trusted and a message was dropped before, runs the `loaded` setup again,
  /// because that message may have been Link's own `loaded`.
  void _setCurrentUri(Uri? uri) {
    _pageEventCount++;
    _isLinkStartPending = false;
    final wasOnLinkOrigin = _isOnLinkOrigin;
    _currentUri = uri;
    if (!wasOnLinkOrigin && _isOnLinkOrigin && _isMessageDropped) {
      _isMessageDropped = false;
      unawaited(_onLoaded());
    }
  }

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
          // Another page closes the bridge as soon as it starts. A Link page
          // does not open it here, because the old document still runs until
          // the Link page commits (Android onUrlChange) or finishes (iOS
          // onPageFinished).
          onPageStarted: (url) {
            final uri = Uri.tryParse(url);
            if (_isLinkOrigin(uri)) {
              _pageEventCount++;
              // Android reports the start at commit, so nothing is pending.
              _isLinkStartPending = !_isAndroid;
            } else {
              _setCurrentUri(uri);
            }
          },
          // On iOS, the page that loaded, also after a redirect that
          // onPageStarted did not see. Android uses onUrlChange for this.
          onPageFinished: (url) {
            if (!_isAndroid) {
              _setCurrentUri(Uri.tryParse(url));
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
              // A custom scheme never loads a page, but an https app link
              // can commit one on Android.
              final isPage =
                  _isAndroid &&
                  (newUri.isScheme('http') || newUri.isScheme('https'));
              final isOffListPage = isPage && _isOffListCommit(newUrl, newUri);
              // The launch's script back would run in the off-list page,
              // which can stop it, so that page gets the native back below.
              unawaited(
                _launchExternalUri(
                  newUri,
                  isApp: true,
                  rollBackIfOpen: !isOffListPage,
                ),
              );
              // No error: the launch already handled the navigation.
              if (isOffListPage) {
                logger.severe('Left app link page: ${redactUri(newUri)}');
                _setCurrentUri(null);
                unawaited(_leavePage(controller));
              } else if (isPage) {
                _setCurrentUri(newUri);
              }
              return;
            }

            if (_isOffListCommit(newUrl, newUri)) {
              logger.severe('Blocked page: ${redactUri(newUri)}');
              _setCurrentUri(null);
              unawaited(controller.loadRequest(_blankUri));
              onError(MeshErrorType.connectionError);
              return;
            }

            if (_isAndroid) {
              _setCurrentUri(newUri);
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

    // The first Link page. Nothing else runs in the WebView yet.
    _setCurrentUri(uri);
    await controller.loadRequest(uri);

    _webViewController = controller;
  }

  static final _blankUri = Uri.parse('about:blank');

  /// On Android some loads skip the navigation request (for example a form
  /// POST), so a page off the whitelist can commit. True for such a page.
  /// The Link page from the link token is never off the list, like the
  /// first load, which skips the navigation request too. iOS asks the
  /// navigation request for every load, so it skips this. about:blank is
  /// whitelisted, so a blank page does not come back here.
  bool _isOffListCommit(String url, Uri uri) =>
      _isAndroid &&
      configuration.isDomainWhitelistEnabled &&
      !isWhitelistedOrigin(url) &&
      !_isLinkOrigin(uri);

  /// Leaves the page on screen: back to the page before it (Link) when there
  /// is one, else a blank page. Uses the native back, because the page on
  /// screen is not trusted to run the history script.
  Future<void> _leavePage(WebViewController controller) async {
    if (await controller.canGoBack()) {
      await controller.goBack();
    } else {
      await controller.loadRequest(_blankUri);
    }
  }

  /// A failed load leaves the last page on screen, so read back which page
  /// that is. If that fails, the bridge closes. A newer page event wins over
  /// this read, so a late result is dropped.
  Future<void> _syncCurrentUri(WebViewController controller) async {
    final eventCount = ++_pageEventCount;
    Uri? uri;
    try {
      final url = await controller.currentUrl();
      uri = url == null ? null : Uri.tryParse(url);
    } catch (e) {
      // The error text can echo the URL, so log the type only.
      logger.warning('Could not read the current URL: ${e.runtimeType}');
    }
    // A Link URL read while a Link page loads can be that page, not the one
    // on screen, so only onPageFinished may open the bridge for it.
    if (eventCount != _pageEventCount ||
        (_isLinkStartPending && _isLinkOrigin(uri))) {
      return;
    }
    _setCurrentUri(uri);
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
      _isMessageDropped = true;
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

  Future<void> _launchExternalUri(
    Uri uri, {
    required bool isApp,
    bool rollBackIfOpen = true,
  }) async {
    if (_isExternalAppOpened) {
      logger.warning(
        'External app already opened, ignoring: ${redactUri(uri)}',
      );
      if (rollBackIfOpen) {
        unawaited(goBack());
      }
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
    if (integrationAccessTokens.isNotEmpty && linkUri != null) {
      stringBuffer.write(
        accessTokensScript(linkUri.origin, integrationAccessTokens),
      );
      logger.info('Injecting ${integrationAccessTokens.length} accessToken(s)');
    }

    await _webViewController?.runJavaScript(stringBuffer.toString());
  }
}

/// Script that sets `window.accessTokens` once per page, and only when the
/// page that runs it has the origin [linkOrigin]. A page cannot fake its own
/// origin, so a page that posts `loaded` while Link loads never gets the
/// tokens. The once check uses a marker that belongs to the SDK, so the value
/// Link itself gives `window.accessTokens` does not matter.
@visibleForTesting
String accessTokensScript(
  String linkOrigin,
  List<IntegrationAccessToken> tokens,
) {
  // Double-encoded so the JS side receives a string, not an object.
  // Link UI expects JSON.parse(window.accessTokens) to work.
  final tokensJsonString = json.encode(tokens.map((e) => e.toJson()).toList());
  return 'if(window.location.origin===${json.encode(linkOrigin)}'
      '&&!window.$_tokensMarker)'
      '{window.$_tokensMarker=true;'
      'window.accessTokens=${json.encode(tokensJsonString)};}';
}

/// Set on a page once the SDK wrote the access tokens there.
const _tokensMarker = '__meshSdkTokensSet';
