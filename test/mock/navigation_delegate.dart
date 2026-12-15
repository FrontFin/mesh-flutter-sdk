import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

class MockNavigationDelegate extends PlatformNavigationDelegate {
  MockNavigationDelegate()
    : super.implementation(const PlatformNavigationDelegateCreationParams());

  NavigationRequestCallback? _onNavigationRequest;

  /// Simulates the WebView asking whether it may navigate to [url].
  Future<NavigationDecision?> simulateNavigationRequest(String url) async =>
      _onNavigationRequest?.call(
        NavigationRequest(url: url, isMainFrame: true),
      );

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async {
    _onNavigationRequest = onNavigationRequest;
  }

  WebResourceErrorCallback? _onWebResourceError;

  /// Simulates a failed load of the main frame.
  void simulateMainFrameError() => _onWebResourceError?.call(
    const WebResourceError(
      errorCode: -1,
      description: 'failed',
      isForMainFrame: true,
    ),
  );

  @override
  Future<void> setOnWebResourceError(
    WebResourceErrorCallback onWebResourceError,
  ) async {
    _onWebResourceError = onWebResourceError;
  }

  PageEventCallback? _onPageFinished;

  /// Simulates the WebView finishing the load of [url] in the main frame.
  void simulatePageFinished(String url) => _onPageFinished?.call(url);

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async {
    _onPageFinished = onPageFinished;
  }

  PageEventCallback? _onPageStarted;

  /// Simulates the WebView starting to load [url] in the main frame.
  void simulatePageStarted(String url) => _onPageStarted?.call(url);

  @override
  Future<void> setOnPageStarted(PageEventCallback onPageStarted) async {
    _onPageStarted = onPageStarted;
  }

  UrlChangeCallback? _onUrlChange;

  /// Simulates the WebView reporting that it moved to [url].
  void simulateUrlChange(String url) => _onUrlChange?.call(UrlChange(url: url));

  @override
  Future<void> setOnUrlChange(UrlChangeCallback onUrlChange) async {
    _onUrlChange = onUrlChange;
  }

  @override
  Future<void> setOnHttpAuthRequest(
    HttpAuthRequestCallback onHttpAuthRequest,
  ) async {
    // Do nothing
  }

  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback onHttpError) async {
    // Do nothing
  }
}
