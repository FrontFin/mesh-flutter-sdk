import 'dart:convert';
import 'dart:ui';

typedef _Json = Map<String, Object?>;

typedef LinkTheme = ({
  bool isDarkTheme,

  /// Set when the device decides the theme; see [resolveLinkTheme].
  Brightness? themeToWrite,
});

enum _Choice { light, dark, device }

/// The theme Link opens in, read from the URL the way the page reads it, so
/// the native bars and Link use the same theme.
///
/// A link with a session token: first one set wins.
/// 1. `th=light` or `th=dark` in the URL (the app's choice, or the token's)
/// 2. the theme in the session token
/// 3. the device (`th=system`, anything else, or nothing)
///
/// A legacy link, like link-v2: `th` in the URL, else `link_style.th`
/// (`link_style` is not read once `th` is set). `dark` is dark, `system` is
/// the device, any other value is light. With neither, dark.
///
/// `themeToWrite` is set whenever the device decides. The WebView can read the
/// device differently from the app, so the caller writes this resolved theme
/// into the URL and Link follows the same reading as the bars. A fixed theme
/// (the app's, the token's) is sent as it is.
LinkTheme resolveLinkTheme({
  required String? urlTheme,
  required String? token,
  required String? linkStyle,
  required Brightness platformBrightness,
}) {
  final sessionToken = _readSessionToken(token);

  final choice = sessionToken == null
      ? _legacyChoice(urlTheme, _decodeJsonParam(linkStyle)?['th'])
      : _fixed(urlTheme) ??
            switch (sessionToken['th']) {
              'LINK_THEME_LIGHT' => _Choice.light,
              'LINK_THEME_DARK' => _Choice.dark,
              _ => null,
            } ??
            _Choice.device;
  final theme = switch (choice) {
    _Choice.light => Brightness.light,
    _Choice.dark => Brightness.dark,
    _Choice.device => platformBrightness,
  };

  return (
    isDarkTheme: theme == Brightness.dark,
    themeToWrite: choice == _Choice.device ? theme : null,
  );
}

/// The first non-empty of the URL `th` and `link_style.th`, like link-v2's
/// `th || link_style.th`: any JS-truthy link_style value counts, so a
/// non-string like 1 reads as light. See [resolveLinkTheme].
_Choice _legacyChoice(String? urlTheme, Object? styleTheme) {
  final explicit = urlTheme != null && urlTheme.isNotEmpty
      ? urlTheme
      : _truthy(styleTheme);
  return switch (explicit) {
    null || 'dark' => _Choice.dark,
    'system' => _Choice.device,
    _ => _Choice.light,
  };
}

/// [value] when JavaScript would read it as true, null otherwise (missing,
/// null, '', 0, false).
Object? _truthy(Object? value) => switch (value) {
  null || '' || false => null,
  final num n when n == 0 => null,
  _ => value,
};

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
