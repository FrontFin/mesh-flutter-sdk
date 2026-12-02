import 'package:flutter/services.dart';

/// The color around Link, one per theme for every Link version.
Color linkBackgroundColor({required bool isDarkTheme}) =>
    isDarkTheme ? const Color(0xFF1C1C1C) : const Color(0xFFF9F9F9);

/// The status bar and navigation bar style around Link: the same theme as
/// Link, so a dark Link never sits between light bars.
SystemUiOverlayStyle linkBarStyle({required bool isDarkTheme}) => barStyle(
  color: linkBackgroundColor(isDarkTheme: isDarkTheme),
  iconBrightness: isDarkTheme ? Brightness.light : Brightness.dark,
);

/// A bar style with the bar [color] and the brightness of the icons on it.
SystemUiOverlayStyle barStyle({
  required Color color,
  required Brightness iconBrightness,
}) => SystemUiOverlayStyle(
  statusBarBrightness: iconBrightness == Brightness.light
      ? Brightness.dark
      : Brightness.light,
  statusBarColor: color,
  statusBarIconBrightness: iconBrightness,
  systemNavigationBarColor: color,
  systemNavigationBarIconBrightness: iconBrightness,
);
