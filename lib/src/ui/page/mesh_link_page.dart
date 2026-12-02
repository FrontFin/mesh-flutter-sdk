import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_configuration.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_error_type.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_event.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_internal_event.dart';
import 'package:mesh_sdk_flutter/src/model/mesh_result.dart';
import 'package:mesh_sdk_flutter/src/ui/dialog/exit_dialog.dart';
import 'package:mesh_sdk_flutter/src/ui/theme.dart';
import 'package:mesh_sdk_flutter/src/ui/widget/mesh_link_controller.dart';
import 'package:mesh_sdk_flutter/src/ui/widget/mesh_link_nav_bar.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A page that displays the Mesh Link web view.
class MeshLinkPage extends StatefulWidget {
  const MeshLinkPage({required this.configuration, super.key});

  final MeshConfiguration configuration;

  @override
  State<MeshLinkPage> createState() => _MeshLinkPageState();
}

class _MeshLinkPageState extends State<MeshLinkPage> {
  late final MeshLinkController _controller;
  late final AppLifecycleListener _lifecycleListener;

  /// Whether to show the native navigation bar
  /// (for example, when we navigate to a 3rd party integration webpage).
  bool _showNativeNavBar = false;

  /// Link can send `close` more than once, and the page stays mounted while it
  /// animates out, so a result is delivered only the first time.
  bool _isFinished = false;

  /// Removed by reference on finish, so routes the host pushed above Link stay.
  Route<dynamic>? _closeDialogRoute;

  @override
  void initState() {
    super.initState();

    _controller = MeshLinkController(
      configuration: widget.configuration,
      onInternalEvent: (event) {
        if (mounted) {
          _handleInternalEvent(context, event);
        }
      },
      onEvent: (event) {
        if (mounted) {
          _handleEvent(context, event);
        }
      },
      onError: (error) {
        if (mounted) {
          _finish(context, MeshError(error));
        }
      },
      onSuccess: (success) {
        if (mounted) {
          _finish(context, MeshSuccess(payload: success));
        }
      },
    );

    // Back from a wallet app, so the next wallet launch is allowed again.
    _lifecycleListener = AppLifecycleListener(
      onResume: _controller.onAppResumed,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // init sets the theme before its first await, so one rebuild now gives
      // the loading frame Link's colors, and one when the WebView is ready.
      final init = _controller.init(context);
      if (mounted) {
        setState(() {});
      }
      unawaited(
        init.then((_) {
          if (mounted) {
            setState(() {});
          }
        }),
      );
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = _controller.isDarkTheme;
    Widget body = const Center(child: CircularProgressIndicator());
    if (_controller.isInitialized) {
      body = WebViewWidget(controller: _controller.webViewController);

      if (_showNativeNavBar) {
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MeshLinkNavBar(
              isDarkTheme: isDarkTheme,
              onBackPressed: _controller.goBack,
              onClosePressed: () => _showCloseDialog(context),
            ),
            Expanded(child: body),
          ],
        );
      }
    }

    // The bars take Link's theme, also while loading. Set on the page, not
    // once, so it wins over the host app's own style.
    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: linkBarStyle(isDarkTheme: isDarkTheme),
      child: Scaffold(
        backgroundColor: linkBackgroundColor(isDarkTheme: isDarkTheme),
        body: SafeArea(child: body),
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          // Pop happened, no need to handle it
          return;
        }

        final canGoBack = await _controller.canGoBack();
        if (!context.mounted) {
          return;
        }

        if (canGoBack) {
          // Pass the back action to the web view controller
          await _controller.goBack();
          return;
        }

        // We're on the root page, show the close dialog
        _showCloseDialog(context);
      },
      child: page,
    );
  }

  void _showCloseDialog(BuildContext context) => showDialog<void>(
    context: context,
    // On Link's navigator, so closing Link also closes this dialog.
    useRootNavigator: false,
    barrierDismissible: false,
    builder: (dialogContext) {
      _closeDialogRoute = ModalRoute.of(dialogContext);
      return ExitDialog(
        onConfirm: () {
          _finish(context, const MeshError(MeshErrorType.userCancelled));
        },
      );
    },
  );

  void _handleInternalEvent(BuildContext context, MeshInternalEvent event) {
    switch (event) {
      case ShowClose():
        _showCloseDialog(context);

      case ShowNativeNavBar():
        setState(() => _showNativeNavBar = event.show);

      case IntegrationConnected():
        final externalEvent = IntegrationConnectedEvent(payload: event.payload);

        _handleEvent(context, externalEvent);
        widget.configuration.onIntegrationConnected?.call(externalEvent);

      case TransferFinished():
        final externalEvent = TransferFinishedEvent(payload: event.payload);

        _handleEvent(context, externalEvent);
        widget.configuration.onTransferFinished?.call(externalEvent);
    }
  }

  void _handleEvent(BuildContext context, MeshEvent event) {
    widget.configuration.onEvent?.call(event);
  }

  void _finish(BuildContext context, MeshResult result) {
    if (_isFinished) {
      return;
    }
    _isFinished = true;

    final route = ModalRoute.of(context);
    if (route != null) {
      // The host already popped Link, so MeshSdk.show reports userCancelled.
      if (!route.isActive) {
        return;
      }
      final dialog = _closeDialogRoute;
      if (dialog != null && dialog.isActive) {
        dialog.navigator?.removeRoute(dialog);
      }
      // Close Link before the callbacks, so a route they push stays on top.
      final navigator = Navigator.of(context);
      if (route.isCurrent) {
        navigator.pop(result);
      } else {
        navigator.removeRoute(route, result);
      }
    }

    result.when(
      success: (success) {
        widget.configuration.onSuccess?.call(success.payload);
      },
      error: (error) {
        widget.configuration.onError?.call(error.type);
      },
    );
  }
}
