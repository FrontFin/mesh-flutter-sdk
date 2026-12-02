import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/src/util/theme.dart';

String _base64Url(Object json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

// A link with a session token, the way the latest Link gets it.
String _sessionUrl(Map<String, Object?> envelope, [String extra = '']) =>
    'https://link.meshpay.com/?token=${_base64Url(envelope)}&flow=%7B%7D$extra';

// A legacy link, with the client's style in link_style (standard base64, URL
// encoded).
String _linkStyle(Object style) =>
    Uri.encodeQueryComponent(base64Encode(utf8.encode(jsonEncode(style))));
String _legacyUrl([Map<String, Object?>? style, String extra = '']) =>
    'https://link.meshconnect.com/?auth_code=x'
    '${style == null ? '' : '&link_style=${_linkStyle(style)}'}$extra';

LinkTheme _resolve(String url, {required bool systemIsDark}) {
  final query = Uri.parse(url).queryParametersAll;
  return resolveLinkTheme(
    urlTheme: query['th']?.first,
    token: query['token']?.first,
    linkStyle: query['link_style']?.first,
    platformBrightness: systemIsDark ? Brightness.dark : Brightness.light,
  );
}

bool _isDark(String url, {required bool systemIsDark}) =>
    _resolve(url, systemIsDark: systemIsDark).isDarkTheme;

void main() {
  group('theme of a link with a session token', () {
    const client = {'v': 1, 'c': 'client'};

    test('th=light or th=dark in the URL wins over the token theme', () {
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_DARK'}, '&th=light'),
          systemIsDark: true,
        ),
        isFalse,
      );
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_LIGHT'}, '&th=dark'),
          systemIsDark: false,
        ),
        isTrue,
      );
    });

    test('then the theme in the token', () {
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_DARK'}),
          systemIsDark: false,
        ),
        isTrue,
      );
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_LIGHT'}),
          systemIsDark: true,
        ),
        isFalse,
      );
    });

    test('th=system leaves it to the token, so the token theme still wins', () {
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_LIGHT'}, '&th=system'),
          systemIsDark: true,
        ),
        isFalse,
      );
      expect(
        _isDark(
          _sessionUrl({...client, 'th': 'LINK_THEME_DARK'}, '&th=system'),
          systemIsDark: false,
        ),
        isTrue,
      );
    });

    test('then the device, whether th is system, missing or garbage', () {
      for (final extra in ['', '&th=system', '&th=blue', '&th=']) {
        for (final dark in [true, false]) {
          expect(_isDark(_sessionUrl(client, extra), systemIsDark: dark), dark);
        }
      }
    });

    test('a token theme that is unspecified or unknown follows the device', () {
      for (final th in ['LINK_THEME_UNSPECIFIED', 'constructor', 7, null]) {
        for (final dark in [true, false]) {
          expect(
            _isDark(_sessionUrl({...client, 'th': th}), systemIsDark: dark),
            dark,
          );
        }
      }
    });

    test('link_style is not read', () {
      final url = _sessionUrl(
        client,
        '&link_style=${_linkStyle({'th': 'dark'})}',
      );
      expect(_isDark(url, systemIsDark: false), isFalse);
    });

    test('a token that is not a session token is a legacy link', () {
      final notSession = [
        {'c': 'client', 'th': 'LINK_THEME_DARK'},
        {'v': '1', 'c': 'client', 'th': 'LINK_THEME_DARK'},
        {'v': 1, 'c': '', 'th': 'LINK_THEME_DARK'},
        {'v': 1, 'th': 'LINK_THEME_DARK'},
      ];
      for (final envelope in notSession) {
        // Legacy: the token theme is ignored and the default is dark.
        expect(_isDark(_sessionUrl(envelope), systemIsDark: false), isTrue);
      }
      expect(
        _isDark(
          'https://link.meshpay.com/?token=not-json',
          systemIsDark: false,
        ),
        isTrue,
      );
    });
  });

  group('theme of a legacy link', () {
    test('th=light or th=dark in the URL wins over link_style', () {
      expect(
        _isDark(_legacyUrl({'th': 'dark'}, '&th=light'), systemIsDark: true),
        isFalse,
      );
      expect(
        _isDark(_legacyUrl({'th': 'light'}, '&th=dark'), systemIsDark: false),
        isTrue,
      );
    });

    test('th=system means the device, even when link_style has a theme', () {
      expect(
        _isDark(_legacyUrl({'th': 'dark'}, '&th=system'), systemIsDark: false),
        isFalse,
      );
      expect(
        _isDark(_legacyUrl({'th': 'light'}, '&th=system'), systemIsDark: true),
        isTrue,
      );
    });

    test('then link_style.th, with system read from the device', () {
      expect(_isDark(_legacyUrl({'th': 'light'}), systemIsDark: true), isFalse);
      expect(_isDark(_legacyUrl({'th': 'dark'}), systemIsDark: false), isTrue);
      expect(
        _isDark(_legacyUrl({'th': 'system'}), systemIsDark: false),
        isFalse,
      );
      expect(_isDark(_legacyUrl({'th': 'system'}), systemIsDark: true), isTrue);
    });

    test('a non-string link_style theme reads like JavaScript', () {
      for (final th in [1, true]) {
        expect(_isDark(_legacyUrl({'th': th}), systemIsDark: true), isFalse);
      }
      for (final th in [0, false, null]) {
        expect(_isDark(_legacyUrl({'th': th}), systemIsDark: false), isTrue);
      }
    });

    test('an unknown th is light, and link_style is not read after it', () {
      for (final dark in [true, false]) {
        expect(
          _isDark(_legacyUrl(null, '&th=blue'), systemIsDark: dark),
          false,
        );
        expect(
          _isDark(_legacyUrl({'th': 'dark'}, '&th=blue'), systemIsDark: dark),
          isFalse,
        );
        expect(
          _isDark(_legacyUrl({'th': 'blue'}), systemIsDark: dark),
          isFalse,
        );
      }
    });

    test('an empty th falls to link_style.th', () {
      expect(
        _isDark(_legacyUrl({'th': 'light'}, '&th='), systemIsDark: false),
        isFalse,
      );
      expect(
        _isDark(_legacyUrl({'th': 'dark'}, '&th='), systemIsDark: false),
        isTrue,
      );
      expect(_isDark(_legacyUrl(null, '&th='), systemIsDark: false), isTrue);
    });

    test('link_style survives a stripped padding and a + read as a space', () {
      // base64 of '{"th":"light","x":"?>"}' has a '+'
      const withPlus = 'eyJ0aCI6ImxpZ2h0IiwieCI6Ij8+In0=';
      String url(String value) =>
          'https://link.meshconnect.com/?link_style=$value';
      for (final value in [
        withPlus.replaceAll('=', ''),
        withPlus.replaceAll('+', ' '),
      ]) {
        final query = Uri.parse(url(value)).queryParametersAll;
        final appearance = resolveLinkTheme(
          urlTheme: null,
          token: null,
          linkStyle: query['link_style']?.first,
          platformBrightness: Brightness.dark,
        );
        expect(appearance.isDarkTheme, isFalse);
      }
    });

    test('then the default (dark), even on a light device', () {
      expect(_isDark(_legacyUrl(), systemIsDark: false), isTrue);
      expect(
        _isDark('https://link.meshconnect.com/', systemIsDark: false),
        isTrue,
      );
      for (final value in [
        '',
        '%25%25%25',
        'bm90IGpzb24=',
        'e30=',
        'eyJ0aCI6IiJ9',
      ]) {
        expect(
          _isDark(
            'https://link.meshconnect.com/?link_style=$value',
            systemIsDark: false,
          ),
          isTrue,
        );
      }
    });
  });

  group('themeToWrite', () {
    test('is set whenever the device decides', () {
      const client = {'v': 1, 'c': 'client'};
      for (final dark in [true, false]) {
        for (final url in [
          _legacyUrl({'th': 'system'}),
          '${_legacyUrl()}&th=system',
          _sessionUrl(client),
          _sessionUrl(client, '&th=system'),
          _sessionUrl({...client, 'th': 'LINK_THEME_UNSPECIFIED'}),
        ]) {
          expect(
            _resolve(url, systemIsDark: dark).themeToWrite,
            dark ? Brightness.dark : Brightness.light,
          );
        }
      }
    });

    test('is not set when a fixed theme decides', () {
      expect(_resolve(_legacyUrl(), systemIsDark: false).themeToWrite, isNull);
      expect(
        _resolve(_legacyUrl({'th': 'light'}), systemIsDark: true).themeToWrite,
        isNull,
      );
      expect(
        _resolve(
          _sessionUrl({'v': 1, 'c': 'client', 'th': 'LINK_THEME_LIGHT'}),
          systemIsDark: true,
        ).themeToWrite,
        isNull,
      );
    });
  });
}
