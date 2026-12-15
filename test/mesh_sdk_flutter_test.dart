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

      // Simulate the "loaded" event from JS to trigger _onLoaded()
      webViewController.simulateJsMessage('{"type":"loaded","payload":{}}');
      await tester.pumpAndSettle();

      expect(
        webViewController.lastJavaScript,
        "window.meshSdkPlatform='flutter';"
        "window.meshSdkVersion='$sdkVersion';"
        'window.accessTokens='
        r'"[{\"accountId\":\"id\",'
        r'\"accountName\":\"name\",'
        r'\"accessToken\":\"token\",'
        r'\"brokerType\":\"brokerType\",'
        r'\"brokerName\":\"brokerName\"}]";',
      );
    });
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
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onIntegrationConnected: (e) => event = e,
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
    });

    testWidgets('is called with AccessTokenPayload', (tester) async {
      IntegrationConnectedEvent? event;
      final configuration = MeshConfiguration(
        linkToken: validLinkToken,
        onIntegrationConnected: (e) => event = e,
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
