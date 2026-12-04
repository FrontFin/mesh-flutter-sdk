import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/src/l10n/mesh_localizations.dart';
import 'package:mesh_sdk_flutter/src/ui/dialog/exit_dialog.dart';
import 'package:mesh_sdk_flutter/src/ui/theme.dart';
import 'package:mesh_sdk_flutter/src/ui/widget/mesh_link_nav_bar.dart';

void main() {
  group('ExitDialog', () {
    Widget buildTestApp({VoidCallback? onConfirm, Locale? locale}) {
      return MaterialApp(
        localizationsDelegates: MeshLocalizations.localizationsDelegates,
        supportedLocales: MeshLocalizations.supportedLocales,
        locale: locale,
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => ExitDialog(onConfirm: onConfirm ?? () {}),
              ),
              child: const Text('Show Dialog'),
            ),
          ),
        ),
      );
    }

    testWidgets('renders title and message', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure you want to exit?'), findsOneWidget);
      expect(find.text('Your progress will be lost.'), findsOneWidget);
      expect(find.text('Exit'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('renders title and message, fall back to `en`', (tester) async {
      await tester.pumpWidget(buildTestApp(locale: const Locale('ww')));
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure you want to exit?'), findsOneWidget);
      expect(find.text('Your progress will be lost.'), findsOneWidget);
      expect(find.text('Exit'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('renders title and message in `es`', (tester) async {
      await tester.pumpWidget(buildTestApp(locale: const Locale('es')));
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('¿Estás seguro de que quieres salir?'), findsOneWidget);
      expect(find.text('Tu progreso se perderá.'), findsOneWidget);
      expect(find.text('Salir'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
    });

    testWidgets('renders title and message in `pt`', (tester) async {
      await tester.pumpWidget(buildTestApp(locale: const Locale('pt')));
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Tem certeza de que deseja sair?'), findsOneWidget);
      expect(find.text('Seu progresso será perdido.'), findsOneWidget);
      expect(find.text('Sair'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
    });

    testWidgets('cancel button dismisses dialog', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('exit button calls onConfirm and dismisses', (tester) async {
      var confirmCalled = false;

      await tester.pumpWidget(
        buildTestApp(
          onConfirm: () {
            confirmCalled = true;
          },
        ),
      );
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();

      expect(confirmCalled, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('MeshLinkNavBar', () {
    testWidgets('takes the theme color, with icons that contrast', (
      tester,
    ) async {
      Future<(Color?, Color?)> colors({required bool isDarkTheme}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MeshLinkNavBar(
                isDarkTheme: isDarkTheme,
                onBackPressed: () {},
                onClosePressed: () {},
              ),
            ),
          ),
        );
        return (
          tester
              .widget<ColoredBox>(
                find
                    .descendant(
                      of: find.byType(MeshLinkNavBar),
                      matching: find.byType(ColoredBox),
                    )
                    .first,
              )
              .color,
          tester.widget<Icon>(find.byIcon(Icons.close)).color,
        );
      }

      expect(await colors(isDarkTheme: true), (
        const Color(0xFF1C1C1C),
        Colors.white,
      ));
      expect(await colors(isDarkTheme: false), (
        const Color(0xFFF9F9F9),
        Colors.black,
      ));
    });

    testWidgets('renders back and close buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshLinkNavBar(
              isDarkTheme: false,
              onBackPressed: () {},
              onClosePressed: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
    });

    testWidgets('back button calls onBackPressed', (tester) async {
      var backPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshLinkNavBar(
              isDarkTheme: false,
              onBackPressed: () {
                backPressed = true;
              },
              onClosePressed: () {},
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(backPressed, isTrue);
    });

    testWidgets('close button calls onClosePressed', (tester) async {
      var closePressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshLinkNavBar(
              isDarkTheme: true,
              onBackPressed: () {},
              onClosePressed: () {
                closePressed = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(closePressed, isTrue);
    });
  });

  group('linkBarStyle', () {
    test('bars take the theme color, icons contrast with it', () {
      final light = linkBarStyle(isDarkTheme: false);
      expect(light.statusBarColor, const Color(0xFFF9F9F9));
      expect(light.systemNavigationBarColor, const Color(0xFFF9F9F9));
      expect(light.statusBarIconBrightness, Brightness.dark);
      expect(light.statusBarBrightness, Brightness.light);
      expect(light.systemNavigationBarIconBrightness, Brightness.dark);

      final dark = linkBarStyle(isDarkTheme: true);
      expect(dark.statusBarColor, const Color(0xFF1C1C1C));
      expect(dark.systemNavigationBarColor, const Color(0xFF1C1C1C));
      expect(dark.statusBarIconBrightness, Brightness.light);
      expect(dark.statusBarBrightness, Brightness.dark);
      expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    });
  });
}
