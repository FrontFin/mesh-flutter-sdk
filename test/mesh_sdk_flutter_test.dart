import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:mesh_sdk_flutter/mesh_sdk_flutter.dart';
import 'package:mesh_sdk_flutter/src/mesh_sdk_version.dart';
import 'package:mesh_sdk_flutter/src/util/constants.dart';
import 'package:mesh_sdk_flutter/src/util/logger.dart';
import 'package:mesh_sdk_flutter/src/util/new_task_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'mock/app.dart';
import 'mock/navigation_delegate.dart';
import 'mock/url_launcher.dart';
import 'mock/web_view.dart';
import 'mock/web_view_controller.dart';
import 'mock/web_view_widget.dart';

void main() {
  const rawUrl = 'https://test_linktoken';
  late String validLinkToken;

  MeshErrorType? errorType;
  late MockWebViewController webViewController;
  late MockNavigationDelegate navigationDelegate;
  late MockWebViewWidget webViewWidget;

  setUpAll(() {
    PackageInfo.setMockInitialValues(
      appName: '',
      packageName: '',
      version: '0.0.1',
      buildNumber: '',
      buildSignature: '',
    );
  });

  setUp(() {
    validLinkToken = base64Encode(utf8.encode(rawUrl));
    errorType = null;
    webViewController = MockWebViewController();
    navigationDelegate = MockNavigationDelegate();
    webViewWidget = MockWebViewWidget(controller: webViewController);
    WebViewPlatform.instance = MockWebViewPlatform(
      webViewController: webViewController,
      navigationDelegate: navigationDelegate,
      mockWebViewWidget: webViewWidget,
    );
  });

  group('Link Token', () {
    testWidgets('Wrong base64 should exit', (tester) async {
      const linkToken = 'not_base64_encoded';
      final configuration = MeshConfiguration(
        linkToken: linkToken,
        onError: (error) => errorType = error,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(errorType, MeshErrorType.connectionError);
    });

    testWidgets('Missing scheme should exit', (tester) async {
      final linkToken = base64Encode(utf8.encode('test_linktoken'));
      final configuration = MeshConfiguration(
        linkToken: linkToken,
        onError: (error) => errorType = error,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(errorType, MeshErrorType.connectionError);
    });
  });

  group('Language', () {
    testWidgets('Default language param is "en"', (tester) async {
      final configuration = MeshConfiguration(linkToken: validLinkToken);

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.origin, Uri.parse(rawUrl).origin);
      expect(webViewController.requestUri?.path, Uri.parse(rawUrl).path);
      expect(
        webViewController.requestUri?.queryParameters['platform'],
        'flutter',
      );
      expect(webViewController.requestUri?.queryParameters['lng'], 'en');
    });

    testWidgets('Language param is used', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        language: 'de',
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.origin, Uri.parse(rawUrl).origin);
      expect(webViewController.requestUri?.path, Uri.parse(rawUrl).path);
      expect(
        webViewController.requestUri?.queryParameters['platform'],
        'flutter',
      );
      expect(webViewController.requestUri?.queryParameters['lng'], 'de');
    });

    testWidgets('language: "system" resolves to platform locale', (
      tester,
    ) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        language: 'system',
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      final expectedLng =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      expect(webViewController.requestUri?.queryParameters['lng'], expectedLng);
      expect(webViewController.requestUri?.origin, Uri.parse(rawUrl).origin);
      expect(webViewController.requestUri?.path, Uri.parse(rawUrl).path);
    });
  });

  group('URL query parameters', () {
    testWidgets('displayFiatCurrency adds fiatCur to request URI', (
      tester,
    ) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        displayFiatCurrency: 'EUR',
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.queryParameters['lng'], 'en');
      expect(webViewController.requestUri?.queryParameters['fiatCur'], 'EUR');
    });

    testWidgets('theme adds th=light to request URI', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        theme: ThemeMode.light,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.queryParameters['th'], 'light');
    });

    testWidgets('theme adds th=dark to request URI', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        theme: ThemeMode.dark,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.queryParameters['th'], 'dark');
    });

    testWidgets('theme adds th=system to request URI', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        theme: ThemeMode.system,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.queryParameters['th'], 'system');
    });

    testWidgets('configuration theme (th) takes precedence over link_style', (
      tester,
    ) async {
      const linkStyleJson = '{"th":"dark"}';
      final linkStyleEncoded = base64Encode(utf8.encode(linkStyleJson));
      final urlWithLinkStyle =
          'https://test_linktoken?link_style=$linkStyleEncoded';
      final tokenWithLinkStyle = base64Encode(utf8.encode(urlWithLinkStyle));

      final configuration = MeshConfiguration(
        linkToken: tokenWithLinkStyle,
        theme: ThemeMode.light,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.requestUri?.queryParameters['th'], 'light');
    });
  });

  group('Domain Whitelist', () {
    testWidgets('Domain whitelist is enabled by default', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onError: (error) => errorType = error,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(configuration.isDomainWhitelistEnabled, true);
      expect(errorType, null);
    });

    Future<void> openLink(
      WidgetTester tester, {
      bool isDomainWhitelistEnabled = true,
    }) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        isDomainWhitelistEnabled: isDomainWhitelistEnabled,
        onError: (error) => errorType = error,
      );
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }

    testWidgets('a page that commits off the whitelist is unloaded', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate.simulateUrlChange('https://evil.com/');
      await tester.pumpAndSettle();

      expect(webViewController.requestUri, Uri.parse('about:blank'));
      expect(errorType, MeshErrorType.connectionError);
    });

    testWidgets('the blank page after a block is not blocked again', (
      tester,
    ) async {
      final blocked = <String>[];
      final subscription = logger.onRecord
          .where((record) => record.message.startsWith('Blocked page'))
          .listen((record) => blocked.add(record.message));
      addTearDown(subscription.cancel);
      await openLink(tester);

      navigationDelegate
        ..simulateUrlChange('https://evil.com/')
        ..simulateUrlChange('about:blank');
      await tester.pumpAndSettle();

      expect(blocked, hasLength(1));
      expect(webViewController.requestUri, Uri.parse('about:blank'));
    });

    // iOS reports the URL before the navigation request decides it, and that
    // request already guards every load.
    testWidgets('on iOS a URL change alone does not block', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await openLink(tester);
        final linkUri = webViewController.requestUri;

        navigationDelegate.simulateUrlChange('https://evil.com/');
        await tester.pumpAndSettle();

        expect(webViewController.requestUri, linkUri);
        expect(errorType, isNull);
      } finally {
        // The test framework checks this before tearDown runs.
        debugDefaultTargetPlatformOverride = null;
      }
    });

    // The link token host is trusted even when it is not on the whitelist,
    // as before, because the first load skips the navigation request too.
    testWidgets('on Android the Link page off the whitelist is not blocked', (
      tester,
    ) async {
      SuccessPayload? success;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onError: (error) => errorType = error,
        onSuccess: (payload) => success = payload,
      );
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      final linkUri = webViewController.requestUri;
      expect(isWhitelistedOrigin(linkUri.toString()), isFalse);

      navigationDelegate.simulateUrlChange(linkUri.toString());
      await tester.pumpAndSettle();
      webViewController.simulateJsMessage(
        '{"type":"close","payload":{"page":"closed"}}',
      );
      await tester.pumpAndSettle();

      expect(webViewController.requestUri, linkUri);
      expect(errorType, isNull);
      expect(success?.page, 'closed');
    });

    testWidgets('a whitelisted page that commits stays loaded', (tester) async {
      await openLink(tester);
      final linkUri = webViewController.requestUri;

      navigationDelegate.simulateUrlChange('https://link.meshconnect.com/x');
      await tester.pumpAndSettle();

      expect(webViewController.requestUri, linkUri);
      expect(errorType, isNull);
    });

    testWidgets('a page off the whitelist stays when the check is off', (
      tester,
    ) async {
      await openLink(tester, isDomainWhitelistEnabled: false);
      final linkUri = webViewController.requestUri;

      navigationDelegate.simulateUrlChange('https://evil.com/');
      await tester.pumpAndSettle();

      expect(webViewController.requestUri, linkUri);
      expect(errorType, isNull);
    });
  });

  group('WebView', () {
    testWidgets('WebViewController is initialized', (tester) async {
      final configuration = MeshConfiguration(linkToken: validLinkToken);

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(webViewController.backgroundColor, Colors.transparent);
      expect(webViewController.javaScriptMode, JavaScriptMode.unrestricted);
      expect(webViewController.javaScriptChannel, 'JSBridge');
      expect(webViewController.requestUri?.origin, Uri.parse(rawUrl).origin);
      expect(webViewController.requestUri?.path, Uri.parse(rawUrl).path);
      expect(
        webViewController.requestUri?.queryParameters['platform'],
        'flutter',
      );
      expect(webViewController.requestUri?.queryParameters['lng'], 'en');

      // Simulate the "loaded" event from JS to trigger _onLoaded()
      webViewController.simulateJsMessage('{"type":"loaded","payload":{}}');
      await tester.pumpAndSettle();

      expect(
        webViewController.lastJavaScript,
        "window.meshSdkPlatform='flutter';"
        "window.meshSdkVersion='$sdkVersion';",
      );
      expect(find.text('Mock WebView Widget'), findsOneWidget);
    });

    testWidgets('Integration access tokens are passed to JS', (tester) async {
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        integrationAccessTokens: const [
          IntegrationAccessToken(
            accountId: 'id',
            accountName: 'name',
            accessToken: 'token',
            brokerType: 'brokerType',
            brokerName: 'brokerName',
          ),
        ],
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      // The WebView reports the Link page before it can send "loaded".
      navigationDelegate.simulatePageStarted(
        webViewController.requestUri.toString(),
      );

      // Simulate the "loaded" event from JS to trigger _onLoaded()
      webViewController.simulateJsMessage('{"type":"loaded","payload":{}}');
      await tester.pumpAndSettle();

      expect(
        webViewController.lastJavaScript,
        "window.meshSdkPlatform='flutter';"
        "window.meshSdkVersion='$sdkVersion';"
        'if(window.location.origin==="https://test_linktoken"'
        '&&!window.__meshSdkTokensSet)'
        '{window.__meshSdkTokensSet=true;'
        'window.accessTokens='
        r'"[{\"accountId\":\"id\",'
        r'\"accountName\":\"name\",'
        r'\"accessToken\":\"token\",'
        r'\"brokerType\":\"brokerType\",'
        r'\"brokerName\":\"brokerName\"}]";}',
      );
    });
  });

  group('Bridge', () {
    const loaded = '{"type":"loaded","payload":{}}';
    const otherPage = 'https://accounts.google.com/signin';
    const tokens = [
      IntegrationAccessToken(
        accountId: 'id',
        accountName: 'name',
        accessToken: 'token',
        brokerType: 'brokerType',
        brokerName: 'brokerName',
      ),
    ];
    // Each message and the host callback it reaches from the Link page.
    const messages = {
      '{"type":"close","payload":{"page":"closed"}}': 'success:closed',
      '{"type":"done","payload":{"page":"done",'
              '"selectedIntegration":{"id":"1","name":"Test"}}}':
          'success:done',
      '{"type":"transferFinished","payload":{"status":"success",'
              '"txId":"tx","fromAddress":"0xa","toAddress":"0xb",'
              '"symbol":"ETH","amount":1,"networkId":"ethereum"}}':
          'transferFinished',
      '{"type":"delayedAuthentication","payload":{"brokerType":"robinhood",'
              '"refreshToken":"rt","brokerName":"Robinhood",'
              '"brokerBrandInfo":{"brokerLogo":"https://logo.url"}}}':
          'integrationConnected',
    };

    late List<String> calls;
    late String linkUrl;

    Future<void> openLink(WidgetTester tester) async {
      calls = [];
      final configuration = MeshConfiguration(
        // A real Link host.
        linkToken: base64Encode(utf8.encode('https://link.meshconnect.com/')),
        integrationAccessTokens: tokens,
        onSuccess: (payload) => calls.add('success:${payload.page}'),
        onTransferFinished: (_) => calls.add('transferFinished'),
        onIntegrationConnected: (_) => calls.add('integrationConnected'),
        onEvent: (event) => calls.add('event:${event.runtimeType}'),
      );
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      linkUrl = webViewController.requestUri.toString();
      navigationDelegate.simulatePageStarted(linkUrl);
    }

    bool injectsTokens(String script) => script.contains('accessTokens');

    testWidgets('loaded from another page does not inject tokens', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate.simulatePageStarted(otherPage);
      webViewController.simulateJsMessage(loaded);
      await tester.pumpAndSettle();

      expect(webViewController.javaScripts.where(injectsTokens), isEmpty);
      expect(calls, isEmpty);
    });

    // iOS reports the URL of a navigation before it is decided. A prevented
    // one (here a wallet host that opens outside) never loads, so Link stays.
    testWidgets('a URL change without a new page keeps the bridge open', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        UrlLauncherPlatform.instance = MockUrlLauncher();
        await openLink(tester);

        navigationDelegate.simulateUrlChange('https://link.trustwallet.com/wc');
        webViewController.simulateJsMessage(
          '{"type":"close","payload":{"page":"closed"}}',
        );
        await tester.pumpAndSettle();
      } finally {
        // The test framework checks this before tearDown runs.
        debugDefaultTargetPlatformOverride = null;
      }

      expect(calls, ['success:closed']);
    });

    // Each loaded sends the token script again. The script itself writes the
    // tokens only once per page; see access_tokens_script_test.dart, because
    // these VM tests cannot run JavaScript.
    testWidgets('every loaded on the Link page sends the once-per-page token '
        'script', (tester) async {
      await openLink(tester);

      webViewController
        ..simulateJsMessage(loaded)
        ..simulateJsMessage(loaded);
      await tester.pumpAndSettle();

      expect(webViewController.javaScripts, hasLength(2));
      for (final script in webViewController.javaScripts) {
        expect(
          script,
          contains(
            'if(window.location.origin==="https://link.meshconnect.com"'
            '&&!window.__meshSdkTokensSet)'
            '{window.__meshSdkTokensSet=true;window.accessTokens=',
          ),
        );
      }
    });

    testWidgets('messages from the Link host over http or another port are '
        'ignored', (tester) async {
      await openLink(tester);
      final linkUri = Uri.parse(linkUrl);

      for (final uri in [
        // Keep port 443, so only the scheme differs.
        linkUri.replace(scheme: 'http', port: 443),
        linkUri.replace(port: 8443),
      ]) {
        navigationDelegate.simulatePageStarted(uri.toString());
        messages.keys.forEach(webViewController.simulateJsMessage);
      }
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
    });

    testWidgets('a new load of the Link page gets the tokens again', (
      tester,
    ) async {
      await openLink(tester);

      webViewController.simulateJsMessage(loaded);
      navigationDelegate.simulatePageStarted(linkUrl);
      webViewController.simulateJsMessage(loaded);
      await tester.pumpAndSettle();

      expect(webViewController.javaScripts.where(injectsTokens), hasLength(2));
    });

    testWidgets('results and events from another page are ignored', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate.simulatePageStarted(otherPage);
      messages.keys.forEach(webViewController.simulateJsMessage);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('results and events from a blocked page are ignored', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate.simulateUrlChange('https://evil.com/');
      messages.keys.forEach(webViewController.simulateJsMessage);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
    });

    // A form POST on Android can load a page off the whitelist. The page
    // start and the URL change can come in either order.
    for (final pageStartsFirst in [true, false]) {
      testWidgets('a blocked page that loaded stays cut off from the bridge '
          '(page start first: $pageStartsFirst)', (tester) async {
        await openLink(tester);
        const evil = 'https://evil.com/';

        if (pageStartsFirst) {
          navigationDelegate
            ..simulatePageStarted(evil)
            ..simulateUrlChange(evil);
        } else {
          navigationDelegate
            ..simulateUrlChange(evil)
            ..simulatePageStarted(evil);
        }
        webViewController.simulateJsMessage(loaded);
        messages.keys.forEach(webViewController.simulateJsMessage);
        await tester.pumpAndSettle();

        expect(calls, isEmpty);
        expect(webViewController.javaScripts.where(injectsTokens), isEmpty);
        expect(webViewController.requestUri, Uri.parse('about:blank'));
      });
    }

    const close = '{"type":"close","payload":{"page":"closed"}}';

    Future<void> onIos(Future<void> Function() body) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await body();
      } finally {
        // The test framework checks this before tearDown runs.
        debugDefaultTargetPlatformOverride = null;
      }
    }

    testWidgets('on iOS a redirect back to Link opens the bridge again', (
      tester,
    ) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate
          ..simulatePageStarted(otherPage)
          ..simulatePageFinished(linkUrl);
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
      });

      expect(calls, ['success:closed']);
    });

    testWidgets('on iOS a failed load of another page keeps Link usable', (
      tester,
    ) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate.simulatePageStarted(otherPage);
        webViewController.currentUrlValue = linkUrl;
        navigationDelegate.simulateMainFrameError();
        await tester.pumpAndSettle();
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
      });

      expect(calls, ['success:closed']);
    });

    testWidgets('a failed load keeps the bridge closed when the current URL '
        'is unknown', (tester) async {
      await openLink(tester);

      for (final error in [null, Exception('no URL')]) {
        navigationDelegate.simulatePageStarted(linkUrl);
        webViewController
          ..currentUrlValue = null
          ..currentUrlError = error;
        navigationDelegate.simulateMainFrameError();
        await tester.pumpAndSettle();
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
      }

      expect(calls, isEmpty);
    });

    testWidgets('on Android a redirect back to Link opens the bridge again', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate
        ..simulatePageStarted(otherPage)
        ..simulateUrlChange(linkUrl);
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, ['success:closed']);
    });

    // Android reports a page finish for every navigation it cancels, also
    // one that never left Link.
    testWidgets('on Android a page finish does not move the bridge', (
      tester,
    ) async {
      await openLink(tester);

      navigationDelegate.simulatePageFinished(
        'https://link.trustwallet.com/wc',
      );
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();
      expect(calls, ['success:closed']);
    });

    testWidgets('on Android a page finish for Link does not open the bridge '
        'for another page', (tester) async {
      await openLink(tester);

      navigationDelegate
        ..simulatePageStarted(otherPage)
        ..simulatePageFinished(linkUrl);
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
    });

    testWidgets('another page that loaded still cannot post', (tester) async {
      await openLink(tester);

      navigationDelegate
        ..simulatePageStarted(otherPage)
        ..simulateUrlChange(otherPage)
        ..simulatePageFinished(otherPage);
      webViewController
        ..currentUrlValue = otherPage
        ..simulateJsMessage(loaded);
      navigationDelegate.simulateMainFrameError();
      await tester.pumpAndSettle();
      messages.keys.forEach(webViewController.simulateJsMessage);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(webViewController.javaScripts.where(injectsTokens), isEmpty);
    });

    testWidgets('a Link page start does not open the bridge', (tester) async {
      await openLink(tester);

      navigationDelegate
        ..simulatePageStarted(otherPage)
        ..simulatePageStarted(linkUrl);
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
    });

    testWidgets('on iOS the first Link page can use the bridge', (
      tester,
    ) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate.simulatePageFinished(linkUrl);
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
      });

      expect(calls, ['success:closed']);
    });

    testWidgets('a late Link URL read does not open the bridge for another '
        'page', (tester) async {
      await openLink(tester);
      final read = Completer<String?>();
      webViewController.currentUrlCompleter = read;

      navigationDelegate
        ..simulateMainFrameError()
        ..simulatePageStarted(otherPage);
      read.complete(linkUrl);
      await tester.pumpAndSettle();
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
    });

    testWidgets('a late empty read does not close the bridge for the Link '
        'page', (tester) async {
      await openLink(tester);
      final read = Completer<String?>();
      webViewController.currentUrlCompleter = read;

      navigationDelegate
        ..simulatePageStarted(otherPage)
        ..simulateMainFrameError()
        ..simulateUrlChange(linkUrl);
      read.complete(null);
      await tester.pumpAndSettle();
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, ['success:closed']);
    });

    testWidgets('on iOS a loaded sent before the Link page finished runs the '
        'setup once', (tester) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate.simulatePageStarted(otherPage);
        webViewController.simulateJsMessage(loaded);
        // The second trip away and back has no dropped message.
        navigationDelegate
          ..simulatePageFinished(linkUrl)
          ..simulatePageStarted(otherPage)
          ..simulatePageFinished(linkUrl);
        await tester.pumpAndSettle();
      });

      expect(webViewController.javaScripts, hasLength(1));
      expect(
        webViewController.javaScripts.single,
        startsWith("window.meshSdkPlatform='flutter';"),
      );
    });

    testWidgets('on iOS the setup does not run again when nothing was '
        'dropped', (tester) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate
          ..simulatePageStarted(otherPage)
          ..simulatePageFinished(linkUrl);
        await tester.pumpAndSettle();
      });

      expect(webViewController.javaScripts, isEmpty);
    });

    // On iOS the load error of an earlier navigation can arrive after a
    // Link page start, and currentUrl() then returns the Link URL that has
    // not loaded yet.
    testWidgets('on iOS a read of a Link page that is still loading does not '
        'open the bridge', (tester) async {
      await onIos(() async {
        await openLink(tester);

        navigationDelegate
          ..simulatePageStarted(otherPage)
          ..simulatePageFinished(otherPage)
          ..simulatePageStarted(linkUrl);
        webViewController.currentUrlValue = linkUrl;
        navigationDelegate.simulateMainFrameError();
        await tester.pumpAndSettle();
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
      });

      expect(calls, isEmpty);
    });

    testWidgets('a Link page start makes an earlier read late', (tester) async {
      await openLink(tester);
      final read = Completer<String?>();
      webViewController.currentUrlCompleter = read;

      navigationDelegate
        ..simulateMainFrameError()
        ..simulatePageStarted(linkUrl);
      read.complete(null);
      await tester.pumpAndSettle();
      webViewController.simulateJsMessage(close);
      await tester.pumpAndSettle();

      expect(calls, ['success:closed']);
    });

    testWidgets('on Android a loaded sent before the Link page committed runs '
        'the setup once', (tester) async {
      await openLink(tester);

      navigationDelegate.simulatePageStarted(otherPage);
      webViewController.simulateJsMessage(loaded);
      navigationDelegate
        ..simulateUrlChange(linkUrl)
        ..simulateUrlChange(linkUrl);
      await tester.pumpAndSettle();

      expect(webViewController.javaScripts, hasLength(1));
    });

    for (final MapEntry(key: message, value: expected) in messages.entries) {
      testWidgets('the Link page still reaches the host: $expected', (
        tester,
      ) async {
        await openLink(tester);

        // Away and back, like an OAuth page that returns to Link. On
        // Android the Link page opens the bridge when it commits.
        navigationDelegate
          ..simulatePageStarted(otherPage)
          ..simulatePageStarted(linkUrl)
          ..simulateUrlChange(linkUrl);
        webViewController.simulateJsMessage(message);
        await tester.pumpAndSettle();

        expect(calls, contains(expected));
      });
    }
  });

  group('URL logging', () {
    const marker = 'SECRET_MARKER';
    late List<String> logged;
    late StreamSubscription<LogRecord> subscription;

    setUp(() {
      UrlLauncherPlatform.instance = MockUrlLauncher();
      logged = [];
      subscription = logger.onRecord.listen(
        (record) => logged.add('${record.message} ${record.error ?? ''}'),
      );
    });

    tearDown(() => subscription.cancel());

    Future<void> openLink(WidgetTester tester, String url) async {
      final configuration = MeshConfiguration(
        linkToken: base64Encode(utf8.encode(url)),
      );
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }

    testWidgets('a link token with a query does not reach the logs', (
      tester,
    ) async {
      await openLink(tester, 'https://link.meshconnect.com/?token=$marker');
      // The first URL the WebView reports is the loaded link URL.
      navigationDelegate.simulateUrlChange(
        webViewController.requestUri.toString(),
      );

      expect(logged.join('\n'), isNot(contains(marker)));
    });

    testWidgets('an invalid link token does not reach the logs', (
      tester,
    ) async {
      const configuration = MeshConfiguration(linkToken: '$marker!!');
      await tester.pumpWidget(const TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(logged, isNotEmpty);
      expect(logged.join('\n'), isNot(contains(marker)));
    });

    testWidgets('navigation URLs with code and state do not reach the logs', (
      tester,
    ) async {
      await openLink(tester, 'https://link.meshconnect.com/');

      for (final url in [
        'https://link.meshconnect.com/oauth/callback?code=$marker&state=$marker',
        'https://link.trustwallet.com/open?uri=$marker',
        'trust://wc?uri=$marker',
        'https://blocked.example.org/?code=$marker',
      ]) {
        navigationDelegate.simulateUrlChange(url);
        await navigationDelegate.simulateNavigationRequest(url);
      }
      await tester.pumpAndSettle();

      expect(logged, isNotEmpty);
      expect(logged.join('\n'), isNot(contains(marker)));
    });
  });

  group('Unparsable navigation URL', () {
    testWidgets('is blocked and its text stays out of the logs', (
      tester,
    ) async {
      const marker = 'SECRET_MARKER';
      final logged = <String>[];
      final subscription = logger.onRecord.listen(
        (record) => logged.add('${record.message} ${record.error ?? ''}'),
      );
      addTearDown(subscription.cancel);

      final configuration = MeshConfiguration(linkToken: validLinkToken);
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      const url = 'https://example.com:badport/?code=$marker';
      navigationDelegate.simulateUrlChange(url);
      final decision = await navigationDelegate.simulateNavigationRequest(url);

      expect(decision, NavigationDecision.prevent);
      expect(logged.join('\n'), isNot(contains(marker)));
    });
  });

  group('Wallet app launch', () {
    late MockUrlLauncher urlLauncher;
    // On Android, every external link opens through launchInNewTask.
    final launchedInNewTask = <String>[];
    final realLaunchInNewTask = launchInNewTask;
    PlatformException? launchError;

    setUp(() {
      urlLauncher = MockUrlLauncher();
      UrlLauncherPlatform.instance = urlLauncher;
      launchedInNewTask.clear();
      launchError = null;
      launchInNewTask = (uri) async {
        launchedInNewTask.add(uri.toString());
        // Only the first launch fails, so a store fallback can still open.
        if (launchError != null && launchedInNewTask.length == 1) {
          throw launchError!;
        }
      };
    });

    tearDown(() => launchInNewTask = realLaunchInNewTask);

    Future<void> openLink(WidgetTester tester) async {
      final configuration = MeshConfiguration(linkToken: validLinkToken);
      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }

    Future<void> leaveAndReturn(WidgetTester tester) async {
      // The same order Android reports when the wallet opens and the user
      // comes back.
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
    }

    testWidgets('a second launch before returning to the app is ignored', (
      tester,
    ) async {
      await openLink(tester);

      await navigationDelegate.simulateNavigationRequest('trust://wc');
      await navigationDelegate.simulateNavigationRequest('trust://open');
      await tester.pumpAndSettle();

      expect(launchedInNewTask, ['trust://wc']);
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('the wallet opens again after returning to the app', (
      tester,
    ) async {
      await openLink(tester);

      await navigationDelegate.simulateNavigationRequest('trust://wc');
      await tester.pumpAndSettle();
      await leaveAndReturn(tester);
      await navigationDelegate.simulateNavigationRequest('trust://open');
      await tester.pumpAndSettle();

      expect(launchedInNewTask, ['trust://wc', 'trust://open']);
    });

    testWidgets('on iOS the wallet opens with url_launcher', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await openLink(tester);

        await navigationDelegate.simulateNavigationRequest('trust://wc');
        await tester.pumpAndSettle();
      } finally {
        // The test framework checks this before tearDown runs.
        debugDefaultTargetPlatformOverride = null;
      }

      expect(launchedInNewTask, isEmpty);
      expect(urlLauncher.launchedUrls, ['trust://wc']);
    });

    testWidgets('a missing wallet app opens its store page', (tester) async {
      launchError = PlatformException(code: activityNotFoundCode);
      await openLink(tester);

      await navigationDelegate.simulateNavigationRequest('tangem://wc');
      await tester.pumpAndSettle();

      expect(launchedInNewTask, hasLength(2));
      expect(launchedInNewTask.first, 'tangem://wc');
      expect(launchedInNewTask.last, contains('play.google.com'));
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('Robinhood login stays in the webview', (tester) async {
      await openLink(tester);

      final decision = await navigationDelegate.simulateNavigationRequest(
        'https://robinhood.com/login',
      );

      expect(decision, NavigationDecision.navigate);
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('Robinhood Connect opens outside the webview', (tester) async {
      await openLink(tester);

      const connectUrl =
          'https://applink.robinhood.com/u/connect?applicationId=x';
      final decision = await navigationDelegate.simulateNavigationRequest(
        connectUrl,
      );
      await tester.pumpAndSettle();

      expect(decision, NavigationDecision.prevent);
      expect(launchedInNewTask, [connectUrl]);
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('a block explorer link opens outside the webview', (
      tester,
    ) async {
      await openLink(tester);

      const txUrl = 'https://basescan.org/tx/0xabc';
      final decision = await navigationDelegate.simulateNavigationRequest(
        txUrl,
      );
      await tester.pumpAndSettle();

      expect(decision, NavigationDecision.prevent);
      expect(launchedInNewTask, [txUrl]);
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('an https wallet link opens in its own task on Android', (
      tester,
    ) async {
      await openLink(tester);

      const okxUrl =
          'https://web3.okx.com/download?deeplink=okx%3A%2F%2Fwallet';
      final decision = await navigationDelegate.simulateNavigationRequest(
        okxUrl,
      );
      await tester.pumpAndSettle();

      expect(decision, NavigationDecision.prevent);
      expect(launchedInNewTask, [okxUrl]);
      expect(urlLauncher.launchedUrls, isEmpty);
    });

    testWidgets('a failed https launch lets the next link open', (
      tester,
    ) async {
      launchError = PlatformException(code: activityNotFoundCode);
      await openLink(tester);

      const okxUrl =
          'https://web3.okx.com/download?deeplink=okx%3A%2F%2Fwallet';
      await navigationDelegate.simulateNavigationRequest(okxUrl);
      await tester.pumpAndSettle();
      await navigationDelegate.simulateNavigationRequest(okxUrl);
      await tester.pumpAndSettle();

      expect(launchedInNewTask, [okxUrl, okxUrl]);
    });

    testWidgets('on iOS an https wallet link opens with url_launcher', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const okxUrl =
          'https://web3.okx.com/download?deeplink=okx%3A%2F%2Fwallet';
      try {
        await openLink(tester);

        await navigationDelegate.simulateNavigationRequest(okxUrl);
        await tester.pumpAndSettle();
      } finally {
        // The test framework checks this before tearDown runs.
        debugDefaultTargetPlatformOverride = null;
      }

      expect(launchedInNewTask, isEmpty);
      expect(urlLauncher.launchedUrls, [okxUrl]);
    });

    group('an app link that commits', () {
      const appLink = 'https://foo.app.link/';
      late List<String> calls;
      late List<String> logged;

      Future<void> open(
        WidgetTester tester, {
        bool isDomainWhitelistEnabled = true,
      }) async {
        calls = [];
        logged = [];
        final subscription = logger.onRecord.listen(
          (record) => logged.add(record.message),
        );
        addTearDown(subscription.cancel);
        final configuration = MeshConfiguration(
          linkToken: validLinkToken,
          isDomainWhitelistEnabled: isDomainWhitelistEnabled,
          onError: (error) => calls.add('error:${error.name}'),
          onSuccess: (payload) => calls.add('success:${payload.page}'),
        );
        await tester.pumpWidget(TestApp(configuration: configuration));
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
      }

      const close = '{"type":"close","payload":{"page":"closed"}}';

      bool isBlank(Uri? uri) => uri == Uri.parse('about:blank');

      const ignored = 'Ignored a bridge message from outside the Link page';

      testWidgets('on Android an off-list https app link page goes back to '
          'Link without an error', (tester) async {
        await open(tester);

        navigationDelegate.simulateUrlChange(appLink);
        await tester.pumpAndSettle();
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();

        expect(launchedInNewTask, [appLink]);
        expect(webViewController.goBackCount, 1);
        expect(isBlank(webViewController.requestUri), isFalse);
        expect(calls, isEmpty);
        expect(logged, contains(ignored));
      });

      testWidgets('on Android an off-list app link page with no page before '
          'it goes blank without an error', (tester) async {
        await open(tester);
        webViewController.canGoBackValue = false;

        navigationDelegate.simulateUrlChange(appLink);
        await tester.pumpAndSettle();

        expect(webViewController.goBackCount, 0);
        expect(isBlank(webViewController.requestUri), isTrue);
        expect(calls, isEmpty);
      });

      bool isScriptBack(String script) => script == 'window.history.go(-1)';

      // The off-list page could stop a script back, so it gets the native
      // back once and no script back.
      testWidgets('on Android an off-list app link page goes back once when '
          'an app is already open', (tester) async {
        await open(tester);
        await navigationDelegate.simulateNavigationRequest('trust://wc');
        await tester.pumpAndSettle();

        navigationDelegate.simulateUrlChange(appLink);
        await tester.pumpAndSettle();

        expect(launchedInNewTask, ['trust://wc']);
        expect(webViewController.goBackCount, 1);
        expect(webViewController.javaScripts.where(isScriptBack), isEmpty);
        expect(calls, isEmpty);
      });

      testWidgets('an app link that is not an off-list page still goes back '
          'with the script when an app is already open', (tester) async {
        await open(tester, isDomainWhitelistEnabled: false);
        await navigationDelegate.simulateNavigationRequest('trust://wc');
        await tester.pumpAndSettle();

        navigationDelegate
          ..simulateUrlChange(appLink)
          ..simulateUrlChange('okx://wallet');
        await tester.pumpAndSettle();

        expect(launchedInNewTask, ['trust://wc']);
        expect(webViewController.goBackCount, 0);
        expect(webViewController.javaScripts.where(isScriptBack), hasLength(2));
      });

      testWidgets('a custom scheme only opens the app', (tester) async {
        await open(tester);

        navigationDelegate.simulateUrlChange('okx://wallet');
        await tester.pumpAndSettle();

        expect(launchedInNewTask, ['okx://wallet']);
        expect(isBlank(webViewController.requestUri), isFalse);
        expect(calls, isEmpty);

        // Link is still the page, so its close still works.
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
        expect(calls, ['success:closed']);
      });

      testWidgets('on iOS an https app link only opens the app', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await open(tester);

          navigationDelegate.simulateUrlChange(appLink);
          await tester.pumpAndSettle();
        } finally {
          // The test framework checks this before tearDown runs.
          debugDefaultTargetPlatformOverride = null;
        }

        expect(urlLauncher.launchedUrls, [appLink]);
        expect(isBlank(webViewController.requestUri), isFalse);
        expect(calls, isEmpty);

        // On iOS the URL change can be a link that never loads, so Link is
        // still the page and its close still works.
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();
        expect(calls, ['success:closed']);
      });

      testWidgets('with the whitelist off the app link page stays but '
          'cannot use the bridge', (tester) async {
        await open(tester, isDomainWhitelistEnabled: false);

        navigationDelegate.simulateUrlChange(appLink);
        await tester.pumpAndSettle();
        webViewController.simulateJsMessage(close);
        await tester.pumpAndSettle();

        expect(launchedInNewTask, [appLink]);
        expect(isBlank(webViewController.requestUri), isFalse);
        expect(calls, isEmpty);
        expect(
          logged,
          contains('Ignored a bridge message from outside the Link page'),
        );
      });
    });
  });

  group('Callbacks', () {
    testWidgets('onEvent is called for events', (tester) async {
      MeshEvent? receivedEvent;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: (event) => receivedEvent = event,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      // Simulate an integrationSelected event from JS
      webViewController.simulateJsMessage('''
          {
            "type": "integrationSelected",
            "payload": {
              "integrationType": "robinhood",
              "integrationName":"Robinhood"
              }
            }
        ''');
      await tester.pumpAndSettle();

      expect(receivedEvent, isA<IntegrationSelectedEvent>());
      final event = receivedEvent! as IntegrationSelectedEvent;
      expect(event.type, 'robinhood');
      expect(event.name, 'Robinhood');
    });

    testWidgets('onEvent is called for LoadedEvent', (tester) async {
      MeshEvent? receivedEvent;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: (event) => receivedEvent = event,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('{"type":"loaded","payload":{}}');
      await tester.pumpAndSettle();

      expect(receivedEvent, isA<LoadedEvent>());
    });

    testWidgets('onSuccess is called on done event', (tester) async {
      SuccessPayload? payload;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onSuccess: (p) => payload = p,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "done",
          "payload": {
            "page": "done",
            "selectedIntegration": {
              "id": "123",
              "name": "Test Integration"
              }
            }
          }''');
      await tester.pumpAndSettle();

      expect(payload, isA<IntegrationSuccessPayload>());
      final success = payload! as IntegrationSuccessPayload;
      expect(success.page, 'done');
      expect(success.integration.id, '123');
      expect(success.integration.name, 'Test Integration');
    });

    testWidgets('onSuccess is called with TransferSuccessPayload', (
      tester,
    ) async {
      SuccessPayload? payload;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onSuccess: (p) => payload = p,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "done",
          "payload": {
            "page": "transferComplete",
            "selectedIntegration": {
              "id":"456",
              "name":"Coinbase"
            },
            "transfer": {
              "amount": 100.5,
              "symbol":"ETH",
              "transactionId":
              "tx-abc"
            }
          }
        }''');
      await tester.pumpAndSettle();

      expect(payload, isA<TransferSuccessPayload>());
      final success = payload! as TransferSuccessPayload;
      expect(success.page, 'transferComplete');
      expect(success.integration.name, 'Coinbase');
      expect(success.transfer.amount, 100.5);
      expect(success.transfer.symbol, 'ETH');
      expect(success.transfer.transactionId, 'tx-abc');
    });

    testWidgets('onError is called with userCancelled on close', (
      tester,
    ) async {
      MeshErrorType? error;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onError: (e) => error = e,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage(
        '{"type":"close","payload":{"page":"closed"}}',
      );
      await tester.pumpAndSettle();

      // Close triggers onSuccess, not onError
      expect(error, isNull);
    });

    testWidgets('multiple events trigger onEvent multiple times', (
      tester,
    ) async {
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('{"type":"loaded","payload":{}}');
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage(
        '{"type":"credentialsEntered","payload":{}}',
      );
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage(
        '{"type":"transferStarted","payload":{"integrationName":"Coinbase"}}',
      );
      await tester.pumpAndSettle();

      expect(events, hasLength(3));
      expect(events[0], isA<LoadedEvent>());
      expect(events[1], isA<CredentialsEnteredEvent>());
      expect(events[2], isA<TransferStartedEvent>());
    });

    testWidgets('onEvent receives TransferPreviewedEvent with full payload', (
      tester,
    ) async {
      MeshEvent? receivedEvent;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: (event) => receivedEvent = event,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "transferPreviewed",
          "payload": {
            "amount": 50.5,
            "symbol": "USDC",
            "toAddress": "0xabc",
            "networkId": "polygon",
            "previewId": "preview-123",
            "networkName": "Polygon",
            "amountInFiat": 50.5
          }
        }''');
      await tester.pumpAndSettle();

      expect(receivedEvent, isA<TransferPreviewedEvent>());
      final event = receivedEvent! as TransferPreviewedEvent;
      expect(event.amount, 50.5);
      expect(event.symbol, 'USDC');
      expect(event.toAddress, '0xabc');
      expect(event.networkId, 'polygon');
      expect(event.previewId, 'preview-123');
      expect(event.networkName, 'Polygon');
      expect(event.amountInFiat, 50.5);
    });
  });

  group('onIntegrationConnected Callback', () {
    testWidgets('is called with DelayedAuthPayload', (tester) async {
      IntegrationConnectedEvent? event;
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onIntegrationConnected: (e) => event = e,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "delayedAuthentication",
          "payload": {
            "brokerType": "robinhood",
            "refreshToken": "token-123",
            "brokerName": "Robinhood",
            "brokerBrandInfo": {"brokerLogo": "https://logo.url"}
          }
        }''');
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.payload, isA<DelayedAuthPayload>());
      final payload = event!.payload as DelayedAuthPayload;
      expect(payload.brokerType, 'robinhood');
      expect(payload.refreshToken, 'token-123');
      expect(payload.brokerName, 'Robinhood');
      // delayedAuthentication is not an onEvent event.
      expect(events, isEmpty);
    });

    testWidgets('is called with AccessTokenPayload', (tester) async {
      IntegrationConnectedEvent? event;
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onIntegrationConnected: (e) => event = e,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "brokerageAccountAccessToken",
          "payload": {
            "accountTokens": [
              {
                "account": {
                  "accountId": "acc-123",
                  "accountName": "Main Account"
                },
                "accessToken": "access-token-xyz",
                "tokenId": "tid-xyz"
              }
            ],
            "brokerBrandInfo": {"brokerLogo": null},
            "brokerType": "coinbase",
            "brokerName": "Coinbase"
          }
        }''');
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.payload, isA<AccessTokenPayload>());
      final payload = event!.payload as AccessTokenPayload;
      expect(payload.brokerType, 'coinbase');
      expect(payload.brokerName, 'Coinbase');
      expect(payload.accountTokens, hasLength(1));
      expect(payload.accountTokens.first.accessToken, 'access-token-xyz');
      expect(payload.accountTokens.first.tokenId, 'tid-xyz');
      expect(events, [same(event)]);
    });

    testWidgets("Link's own integrationConnected does not reach onEvent", (
      tester,
    ) async {
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController
        ..simulateJsMessage(
          '{"type":"integrationConnected","payload":{"brokerType":"trust"}}',
        )
        ..simulateJsMessage(
          '{"type":"pageLoaded","payload":{"page":"catalog"}}',
        );
      await tester.pumpAndSettle();

      expect(events, hasLength(1));
      expect(events.single, isA<PageLoadedEvent>());
      expect((events.single as PageLoadedEvent).page, 'catalog');
    });
  });

  group('Exit Dialog', () {
    // Regression test for context shadowing bug: _showCloseDialog previously
    // passed the dialog builder's context to _finish(), which caused
    // Navigator.pop to resolve to the wrong navigator (e.g. go_router's root
    // navigator) and crash with "no pages left to show".
    testWidgets(
      'confirming exit calls onError(userCancelled) and pops the page',
      (tester) async {
        MeshErrorType? error;
        final configuration = MeshConfiguration(
          linkToken: validLinkToken,
          onError: (e) => error = e,
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: MeshLocalizations.localizationsDelegates,
            supportedLocales: MeshLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () =>
                      MeshSdk.show(context, configuration: configuration),
                  child: const Text('Open SDK'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open SDK'));
        await tester.pumpAndSettle();

        // Trigger the close dialog via the JS bridge
        webViewController.simulateJsMessage(
          '{"type":"showClose","payload":null}',
        );
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);

        await tester.tap(find.text('Exit'));
        await tester.pumpAndSettle();

        // Callback must fire with the correct error type
        expect(error, MeshErrorType.userCancelled);

        // MeshLinkPage must be popped — host screen is visible again
        expect(find.text('Open SDK'), findsOneWidget);
      },
    );
  });

  group('withdrawalRequested', () {
    testWidgets('reaches onEvent as a WithdrawalRequestedEvent', (
      tester,
    ) async {
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage(
        '{"type":"withdrawalRequested",'
        '"payload":{"transferId":"transfer-1","status":"pending"}}',
      );
      await tester.pumpAndSettle();

      expect(events, hasLength(1));
      final event = events.single as WithdrawalRequestedEvent;
      expect(event.transferId, 'transfer-1');
      expect(event.status, 'pending');
    });

    testWidgets('keeps an unknown status', (tester) async {
      final events = <MeshEvent>[];
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: events.add,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage(
        '{"type":"withdrawalRequested",'
        '"payload":{"transferId":"transfer-1","status":"someFutureStatus"}}',
      );
      await tester.pumpAndSettle();

      expect(
        (events.single as WithdrawalRequestedEvent).status,
        'someFutureStatus',
      );
    });

    testWidgets('then a payload-less close pops the page', (tester) async {
      final calls = <String>[];
      MeshResult? result;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: (event) => calls.add('event:${event.runtimeType}'),
        onSuccess: (payload) => calls.add('success:${payload.page}'),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: MeshLocalizations.localizationsDelegates,
          supportedLocales: MeshLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () async {
                  result = await MeshSdk.show(
                    context,
                    configuration: configuration,
                  );
                },
                child: const Text('Open SDK'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open SDK'));
      await tester.pumpAndSettle();

      webViewController
        ..simulateJsMessage(
          '{"type":"withdrawalRequested",'
          '"payload":{"transferId":"transfer-1","status":"pending"}}',
        )
        ..simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(calls, [
        'event:WithdrawalRequestedEvent',
        'success:${MeshResult.unknownPage}',
      ]);
      expect(result, isA<MeshSuccess>());
      expect(find.text('Open SDK'), findsOneWidget);
    });
  });

  group('Closing', () {
    late List<String> calls;
    late MeshConfiguration configuration;
    MeshResult? result;

    Future<void> openFromHostPage(
      WidgetTester tester, {
      ValueChanged<MeshEvent>? onEvent,
      VoidCallback? afterSuccess,
    }) async {
      calls = [];
      result = null;
      configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onEvent: onEvent,
        onSuccess: (payload) {
          calls.add('success:${payload.page}');
          afterSuccess?.call();
        },
        onError: (error) => calls.add('error:${error.name}'),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: MeshLocalizations.localizationsDelegates,
          supportedLocales: MeshLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => Scaffold(
                      body: FilledButton(
                        onPressed: () async {
                          result = await MeshSdk.show(
                            context,
                            configuration: configuration,
                          );
                        },
                        child: const Text('Open SDK'),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open host page'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open host page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open SDK'));
      await tester.pumpAndSettle();
    }

    testWidgets('a repeated close finishes once and keeps the host page', (
      tester,
    ) async {
      await openFromHostPage(tester);

      webViewController
        ..simulateJsMessage('{"type":"close"}')
        ..simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(calls, ['success:${MeshResult.unknownPage}']);
      expect(result, isA<MeshSuccess>());
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a close while the exit dialog is open closes Link', (
      tester,
    ) async {
      await openFromHostPage(tester);

      webViewController.simulateJsMessage('{"type":"showClose"}');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      webViewController.simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(calls, ['success:${MeshResult.unknownPage}']);
      expect(result, isA<MeshSuccess>());
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a close with the exit dialog open on a nested navigator '
        'closes both', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: MeshLocalizations.localizationsDelegates,
          supportedLocales: MeshLocalizations.supportedLocales,
          home: Scaffold(
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) => FilledButton(
                  onPressed: () => MeshSdk.show(
                    context,
                    configuration: MeshConfiguration(linkToken: validLinkToken),
                  ),
                  child: const Text('Open SDK'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open SDK'));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('{"type":"showClose"}');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      webViewController.simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a close after Exit is ignored', (tester) async {
      await openFromHostPage(tester);

      webViewController.simulateJsMessage('{"type":"showClose"}');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exit'));
      webViewController.simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(calls, ['error:${MeshErrorType.userCancelled.name}']);
      expect(result, isA<MeshError>());
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a close after the host popped Link leaves the host alone', (
      tester,
    ) async {
      late BuildContext linkContext;
      await openFromHostPage(
        tester,
        onEvent: (event) {
          if (event is WithdrawalRequestedEvent) {
            Navigator.of(linkContext).pop();
          }
        },
      );
      linkContext = tester.element(find.byType(Scaffold).last);

      webViewController
        ..simulateJsMessage(
          '{"type":"withdrawalRequested",'
          '"payload":{"transferId":"transfer-1","status":"pending"}}',
        )
        ..simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(calls, isEmpty);
      expect(result, isA<MeshError>());
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a route pushed from onEvent stays on top after a close', (
      tester,
    ) async {
      await openFromHostPage(
        tester,
        onEvent: (event) {
          if (event is WithdrawalRequestedEvent) {
            unawaited(
              tester
                  .state<NavigatorState>(find.byType(Navigator))
                  .push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const Scaffold(body: Text('Withdrawal pending')),
                    ),
                  ),
            );
          }
        },
      );

      webViewController.simulateJsMessage(
        '{"type":"withdrawalRequested",'
        '"payload":{"transferId":"transfer-1","status":"pending"}}',
      );
      await tester.pumpAndSettle();
      webViewController.simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(find.text('Withdrawal pending'), findsOneWidget);
      expect(calls, ['success:${MeshResult.unknownPage}']);
      expect(result, isA<MeshSuccess>());

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('Open SDK'), findsOneWidget);
    });

    testWidgets('a route pushed from onSuccess stays on top', (tester) async {
      await openFromHostPage(
        tester,
        afterSuccess: () => tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const Scaffold(body: Text('Withdrawal pending')),
              ),
            ),
      );

      webViewController.simulateJsMessage('{"type":"close"}');
      await tester.pumpAndSettle();

      expect(find.text('Withdrawal pending'), findsOneWidget);
      expect(result, isA<MeshSuccess>());
    });
  });

  group('onTransferFinished Callback', () {
    testWidgets('is called with success payload', (tester) async {
      TransferFinishedEvent? event;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onTransferFinished: (e) => event = e,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "transferFinished",
          "payload": {
            "status": "success",
            "txId": "tx-123",
            "fromAddress": "0xfrom",
            "toAddress": "0xto",
            "symbol": "ETH",
            "amount": 1.5,
            "networkId": "ethereum"
          }
        }''');
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.payload, isA<TransferFinishedSuccessPayload>());
      final payload = event!.payload as TransferFinishedSuccessPayload;
      expect(payload.txId, 'tx-123');
      expect(payload.symbol, 'ETH');
      expect(payload.amount, 1.5);
    });

    testWidgets('is called with error payload', (tester) async {
      TransferFinishedEvent? event;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onTransferFinished: (e) => event = e,
      );

      await tester.pumpWidget(TestApp(configuration: configuration));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      webViewController.simulateJsMessage('''
        {
          "type": "transferFinished",
          "payload": {
            "status": "error",
            "errorMessage": "Transfer failed: insufficient funds"
          }
        }''');
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.payload, isA<TransferFinishedErrorPayload>());
      final payload = event!.payload as TransferFinishedErrorPayload;
      expect(payload.errorMessage, 'Transfer failed: insufficient funds');
    });
  });
}
