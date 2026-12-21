// ignore_for_file: avoid_print
import 'package:flutter/material.dart';
import 'package:mesh_sdk_flutter/mesh_sdk_flutter.dart';

void main() {
  runApp(const MeshExampleApp());
}

class MeshExampleApp extends StatelessWidget {
  const MeshExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      supportedLocales: MeshLocalizations.supportedLocales,
      localizationsDelegates: MeshLocalizations.localizationsDelegates,
      theme: ThemeData.from(
        colorScheme: const ColorScheme.dark(primary: Color(0xFFFAFF6E)),
      ),
      onGenerateInitialRoutes: (name) => [
        _homeRoute(RouteSettings(name: name)),
      ],
      onGenerateRoute: _homeRoute,
    );
  }
}

/// A deep link like `mesh-flutter://link?token=<linkToken>`, as sent by
/// mesh-link-token-cli, opens Link with that token. Flutter passes the link's
/// path and query as the route name, for example `/?token=...`.
Route<void> _homeRoute(RouteSettings settings) => MaterialPageRoute(
  settings: settings,
  builder: (_) => HomePage(deepLinkToken: _tokenFromRoute(settings.name)),
);

String? _tokenFromRoute(String? routeName) {
  final token = Uri.tryParse(routeName ?? '')?.queryParameters['token'];
  // Android decodes the query before Flutter reads it, so a base64 `+` comes
  // through as a space. Base64 has no spaces, so put the `+` back.
  return token == null || token.isEmpty ? null : token.replaceAll(' ', '+');
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.deepLinkToken});

  /// The link token from a deep link, if the app was opened by one.
  final String? deepLinkToken;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final token = widget.deepLinkToken;
    if (token != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _showMeshLinkPage(token);
        // A deep link that arrives while the app runs pushes this page on
        // top of the first one. Go back to it once Link closes.
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final linkToken = _textController.text.trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Mesh Example App')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _textController,
                decoration: const InputDecoration(
                  labelText: 'Link Token',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                ),
                onChanged: (value) => setState(() {}),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: linkToken.isEmpty
                    ? null
                    : () => _showMeshLinkPage(linkToken),
                child: const Text('Link'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMeshLinkPage(String linkToken) async {
    // Clear TextField
    _textController.clear();
    setState(() {});

    // Show MeshSdk
    final result = await MeshSdk.show(
      context,
      configuration: MeshConfiguration(
        language: 'system',
        displayFiatCurrency: 'USD',
        theme: ThemeMode.system,
        linkToken: linkToken,
        onEvent: (event) {
          print(switch (event) {
            PageLoadedEvent(:final page) => 'Mesh event: PageLoadedEvent $page',
            _ => 'Mesh event: ${event.runtimeType}',
          });
        },
        onError: (errorType) {
          print('Mesh exit: $errorType');
        },
        onSuccess: (payload) {
          print('Mesh success: ${payload.page}');
        },
        onIntegrationConnected: (integration) {
          print('Mesh integration connected: $integration');
        },
        onTransferFinished: (transfer) {
          print('Mesh transfer finished: $transfer');
        },
      ),
    );

    // Handle the result
    switch (result) {
      case MeshSuccess():
        print('Mesh link finished successfully');
      case MeshError():
        print('Mesh link error: ${result.type}');
    }

    // Alternatively, use `when` method
    result.when(
      success: (success) {
        final payload = success.payload;
        print('Mesh link success: ${payload.page}');
      },
      error: (error) {
        final errorType = error.type;
        print('Mesh link error: $errorType');
      },
    );
  }
}
