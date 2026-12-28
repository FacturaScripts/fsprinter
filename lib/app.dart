import 'package:flutter/material.dart';

import 'l10n/l10n.dart';
import 'screens/home_screen.dart';

/// Raíz de la app: tema claro y oscuro, localización y pantalla principal.
class FsPrinterApp extends StatelessWidget {
  const FsPrinterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FS Printer',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: const HomeScreen(),
    );
  }
}
