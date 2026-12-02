import 'dart:convert';
import 'dart:ui';

typedef _Json = Map<String, Object?>;

typedef LinkTheme = ({
  bool isDarkTheme,

  /// Set for a legacy link whose theme comes from the device; see
  /// [resolveLinkTheme].
  Brightness? themeToWrite,
});

enum _Choice { light, dark, device }

/// The theme Link opens in, read from the URL the way the page reads it, so
/// the native bars and Link use the same theme.
///
/// First one set wins:
/// 1. `th=light` or `th=dark` in the URL (the app's choice, or the token's)
/// 2. the theme in the session token, for a link that has one
/// 3. `th=system` in the URL means the device on any link
/// 4. `link_style.th` (legacy links only), `system` meaning the device
/// 5. the device for a link with a session token, otherwise dark (like link-v2)
///
/// `themeToWrite` is set for a legacy link whose theme comes from the device.
/// The WebView can read the device differently from the app, so the caller
/// writes this resolved theme into the URL and Link follows the same reading
/// as the bars.
LinkTheme resolveLinkTheme({
  required String? urlTheme,
  required String? token,
  required String? linkStyle,
  required Brightness platformBrightness,
}) {
  final sessionToken = _readSessionToken(token);
  final style = sessionToken == null ? _decodeJsonParam(linkStyle) : null;

  final choice =
      _fixed(urlTheme) ??
      switch (sessionToken?['th']) {
        'LINK_THEME_LIGHT' => _Choice.light,
        'LINK_THEME_DARK' => _Choice.dark,
        _ => null,
      } ??
      (urlTheme == 'system' ? _Choice.device : null) ??
      _fixed(style?['th']) ??
      (style?['th'] == 'system' ? _Choice.device : null) ??
      (sessionToken != null ? _Choice.device : _Choice.dark);
  final theme = switch (choice) {
    _Choice.light => Brightness.light,
    _Choice.dark => Brightness.dark,
    _Choice.device => platformBrightness,
  };

  return (
    isDarkTheme: theme == Brightness.dark,
    themeToWrite: choice == _Choice.device && sessionToken == null
        ? theme
        : null,
  );
}

/// `light` and `dark` as they are, null for anything else (`system` too).
_Choice? _fixed(Object? value) => switch (value) {
  'light' => _Choice.light,
  'dark' => _Choice.dark,
  _ => null,
};

/// The session token's content, checked the way Link checks it: a numeric `v`
/// and a non-empty string `c`, by shape only. Null for a legacy link, which
/// has no such token. The token is not signed, so nothing in it is trusted.
_Json? _readSessionToken(String? token) {
  final content = _decodeJsonParam(token);
  final client = content?['c'];
  return content != null &&
          content['v'] is num &&
          client is String &&
          client.isNotEmpty
      ? content
      : null;
}

/// A param holding base64 JSON (`token`, `link_style`). URL decoding turns its
/// '+' into a space, so that is restored; the URL-safe alphabet and stripped
/// padding are accepted too.
_Json? _decodeJsonParam(String? value) {
  if (value == null || value.isEmpty) {
    return null;
  }
  try {
    final standard = value
        .replaceAll(' ', '+')
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final json = jsonDecode(
      utf8.decode(base64Decode(base64.normalize(standard))),
    );
    return json is _Json ? json : null;
  } on Object {
    return null;
  }
}
