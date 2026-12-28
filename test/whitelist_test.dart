import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/src/util/constants.dart';

void main() {
  group('isWhitelistedOrigin', () {
    test('Returns true for whitelisted origins', () {
      expect(isWhitelistedOrigin('https://meshconnect.com'), isTrue);
      expect(isWhitelistedOrigin('https://getfront.com'), isTrue);
      expect(isWhitelistedOrigin('https://walletconnect.com'), isTrue);
      expect(isWhitelistedOrigin('https://walletconnect.org'), isTrue);
      expect(isWhitelistedOrigin('https://walletlink.org'), isTrue);
      expect(isWhitelistedOrigin('https://okx.com'), isTrue);
      expect(isWhitelistedOrigin('https://gemini.com'), isTrue);
      expect(isWhitelistedOrigin('https://hcaptcha.com'), isTrue);
      expect(isWhitelistedOrigin('https://robinhood.com'), isTrue);
      expect(isWhitelistedOrigin('https://google.com'), isTrue);
    });

    test('Returns true for wildcard origins', () {
      expect(isWhitelistedOrigin('https://preview1.meshconnect.com'), isTrue);
      expect(isWhitelistedOrigin('https://preview2.getfront.com'), isTrue);
      expect(isWhitelistedOrigin('https://pay.meshpay.com'), isTrue);
      expect(isWhitelistedOrigin('https://sandbox.meshpay.com/path'), isTrue);
    });

    test('Returns true for about:blank', () {
      expect(isWhitelistedOrigin('about:blank'), isTrue);
    });

    test('Returns false for non-whitelisted origins', () {
      expect(isWhitelistedOrigin('https://example.com'), isFalse);
      expect(isWhitelistedOrigin('http://meshconnect.com'), isFalse);
      expect(isWhitelistedOrigin('ftp://getfront.com'), isFalse);
      expect(isWhitelistedOrigin('meshconnect://'), isFalse);
    });

    test('Returns false for wildcard lookalikes without a dot boundary', () {
      expect(isWhitelistedOrigin('https://evilmeshpay.com'), isFalse);
      expect(isWhitelistedOrigin('https://notmeshpay.com'), isFalse);
      expect(isWhitelistedOrigin('https://evilmeshconnect.com'), isFalse);
      expect(isWhitelistedOrigin('https://evilgetfront.com'), isFalse);
      expect(isWhitelistedOrigin('https://meshpay.com.evil.com'), isFalse);
    });

    test('Returns false for the bare wildcard root', () {
      expect(isWhitelistedOrigin('https://meshpay.com'), isFalse);
    });

    test('Returns true for exact entries with a path or query', () {
      expect(isWhitelistedOrigin('https://web.meshconnect.com/x?y=1'), isTrue);
      expect(isWhitelistedOrigin('https://js.stripe.com/v3/'), isTrue);
      expect(isWhitelistedOrigin('https://okx.com:443/'), isTrue);
    });

    test('Returns true for subdomains of wildcard entries', () {
      expect(isWhitelistedOrigin('https://x.meshconnect.com'), isTrue);
      expect(isWhitelistedOrigin('https://web.meshconnect.com'), isTrue);
    });

    test('Returns false for host lookalikes of exact entries', () {
      for (final url in [
        'https://okx.com.evil.com/',
        'https://js.stripe.com.evil.com/',
        'https://app.usercentrics.eu.evil.com/',
      ]) {
        expect(isWhitelistedOrigin(url), isFalse, reason: url);
      }
    });

    test('Returns false for host lookalikes of wildcard entries', () {
      expect(isWhitelistedOrigin('https://evilmeshconnect.com/'), isFalse);
      expect(isWhitelistedOrigin('https://meshconnect.com.evil.com/'), isFalse);
    });

    test('Returns false when the whitelisted name is only the user info', () {
      expect(isWhitelistedOrigin('https://google.com@evil.com/'), isFalse);
      expect(
        isWhitelistedOrigin('https://x.meshconnect.com@evil.com/'),
        isFalse,
      );
    });

    test('Returns false for http, also on wildcard entries', () {
      expect(isWhitelistedOrigin('http://x.meshconnect.com/'), isFalse);
      expect(isWhitelistedOrigin('http://pay.meshpay.com/'), isFalse);
      expect(isWhitelistedOrigin('http://okx.com/'), isFalse);
      expect(isWhitelistedOrigin('http://link.local/', debug: true), isFalse);
    });

    test('Blocks LocalCan hosts in a release build', () {
      for (final url in [
        'https://x.localcan.dev',
        'http://x.local',
        'https://x.local',
        'https://myapp.localcan.dev/path',
      ]) {
        expect(isWhitelistedOrigin(url, debug: false), isFalse, reason: url);
      }
    });

    test('Allows LocalCan https hosts in a debug build', () {
      expect(
        isWhitelistedOrigin('https://x.localcan.dev', debug: true),
        isTrue,
      );
      expect(isWhitelistedOrigin('https://x.local', debug: true), isTrue);
      expect(isWhitelistedOrigin('http://x.local', debug: true), isFalse);
    });

    test('Blocks the removed test hosts', () {
      for (final debug in [true, false]) {
        for (final url in [
          'https://front-web-platform-dev/',
          'https://front-b2b-api-test.azurewebsites.net/',
        ]) {
          expect(
            isWhitelistedOrigin(url, debug: debug),
            isFalse,
            reason: '$url (debug: $debug)',
          );
        }
      }
    });

    test('Returns false for an exact entry on another port', () {
      expect(isWhitelistedOrigin('https://okx.com:8443/'), isFalse);
      expect(isWhitelistedOrigin('https://js.stripe.com:444/v3/'), isFalse);
    });

    test('Returns false for URLs that do not parse', () {
      expect(isWhitelistedOrigin('https://okx.com:badport/'), isFalse);
      expect(isWhitelistedOrigin(''), isFalse);
    });

    // Uri lowercases the scheme and host, as the WebView does.
    test('Matches the scheme and host in any case', () {
      expect(isWhitelistedOrigin('HTTPS://X.MeshConnect.COM/'), isTrue);
      expect(isWhitelistedOrigin('https://OKX.com/'), isTrue);
      expect(isWhitelistedOrigin('HTTP://OKX.com/'), isFalse);
    });
  });
}
