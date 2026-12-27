// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme.dart';
import 'data/khata_store.dart';
import 'screens/app_shell.dart';
import 'widgets/launch_splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final store = KhataStore()..init();
  runApp(
    KhataApp(
      store: store,
      enableUpdateCheck: true,
      enableLaunchSplash: true,
      enableAutoCapture: true,
    ),
  );
}

class KhataApp extends StatelessWidget {
  const KhataApp({
    super.key,
    required this.store,
    this.enableUpdateCheck = false,
    this.enableLaunchSplash = false,
    this.enableAutoCapture = false,
  });

  final KhataStore store;
  final bool enableUpdateCheck;
  final bool enableLaunchSplash;
  final bool enableAutoCapture;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final shell = AppShell(
          store: store,
          enableUpdateCheck: enableUpdateCheck,
          enableAutoCapture: enableAutoCapture,
        );
        return MaterialApp(
          title: 'Khata',
          debugShowCheckedModeBanner: false,
          themeMode: store.themeMode,
          theme: buildKhataTheme(Brightness.light, store.themePalette),
          darkTheme: buildKhataTheme(Brightness.dark, store.themePalette),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final currentScale = mq.textScaler.scale(1.0);
            final targetScale = store.simpleMode
                ? (currentScale < 1.15 ? 1.15 : currentScale).clamp(1.15, 1.35)
                : currentScale;
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(targetScale)),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: enableLaunchSplash
              ? KhataLaunchGate(store: store, child: shell)
              : shell,
        );
      },
    );
  }
}
