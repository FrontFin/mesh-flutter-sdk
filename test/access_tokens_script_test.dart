import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/src/model/integration_access_token.dart';
import 'package:mesh_sdk_flutter/src/ui/widget/mesh_link_controller.dart';

const _tokens = [
  IntegrationAccessToken(
    accountId: 'id',
    accountName: 'name',
    accessToken: 'token',
    brokerType: 'brokerType',
    brokerName: 'brokerName',
  ),
];

/// The origin the script compares against, read back as JSON.
String _checkedOrigin(String script) {
  final match = RegExp(
    r'^if\(window\.location\.origin===("(?:[^"\\]|\\.)*")'
    r'&&!window\.__meshSdkTokensSet\)\{',
  ).firstMatch(script);
  expect(match, isNotNull, reason: script);
  return json.decode(match!.group(1)!) as String;
}

void main() {
  group('accessTokensScript', () {
    // These VM tests cannot run JavaScript, so they check the script text.
    test('writes the tokens once per page and only on the Link origin', () {
      final script = accessTokensScript(
        'https://link.meshconnect.com',
        _tokens,
      );

      expect(
        script,
        'if(window.location.origin==="https://link.meshconnect.com"'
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

    // Link can set window.accessTokens to null or empty before the SDK
    // writes. The condition does not read it, so the tokens still go in.
    test('writes the tokens when the page already set them to null', () {
      final script = accessTokensScript(
        'https://link.meshconnect.com',
        _tokens,
      );
      final condition = script.substring(0, script.indexOf('{'));

      expect(condition, isNot(contains('accessTokens')));
      expect(condition, contains('&&!window.__meshSdkTokensSet'));
    });

    // The block sets the SDK marker, so a second run on the same page, for
    // example a replayed loaded plus Link's own loaded, writes nothing.
    test('sets the marker in the same block as the tokens', () {
      final script = accessTokensScript(
        'https://link.meshconnect.com',
        _tokens,
      );
      final block = script.substring(script.indexOf('{'));

      expect(
        block,
        startsWith('{window.__meshSdkTokensSet=true;window.accessTokens='),
      );
    });

    // The browser reports location.origin with a lowercase host, no path,
    // and no port when it is 443. Uri.origin gives the same string.
    test('uses the origin the browser reports for the link URL', () {
      for (final (url, origin) in [
        ('https://link.meshconnect.com/x?y=1', 'https://link.meshconnect.com'),
        ('https://Link.MeshConnect.COM/a/b', 'https://link.meshconnect.com'),
        ('https://link.meshconnect.com:443/', 'https://link.meshconnect.com'),
        ('https://link.local:8443/x', 'https://link.local:8443'),
      ]) {
        final script = accessTokensScript(Uri.parse(url).origin, _tokens);
        expect(_checkedOrigin(script), origin, reason: url);
      }
    });

    test('quotes an origin with JSON characters as data', () {
      const hostile = r'x"||alert(1)||"\';
      final script = accessTokensScript(hostile, _tokens);

      expect(_checkedOrigin(script), hostile);
      expect(script, startsWith(r'if(window.location.origin==="x\"||'));
    });
  });
}
