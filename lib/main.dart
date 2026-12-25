import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme.dart';
import 'data/khata_store.dart';
import 'screens/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final store = KhataStore()..init();
  runApp(KhataApp(store: store, enableUpdateCheck: true));
}

class KhataApp extends StatelessWidget {
  const KhataApp({
    super.key,
    required this.store,
    this.enableUpdateCheck = false,
  });

  final KhataStore store;
  final bool enableUpdateCheck;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Khata',
          debugShowCheckedModeBanner: false,
          themeMode: store.themeMode,
          theme: buildKhataTheme(Brightness.light, store.themePalette),
          darkTheme: buildKhataTheme(Brightness.dark, store.themePalette),
          home: AppShell(store: store, enableUpdateCheck: enableUpdateCheck),
        );
      },
    );
  }
}
