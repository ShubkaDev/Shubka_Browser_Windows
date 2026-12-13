import 'package:flutter/material.dart';

import 'src/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShubkaBrowserApp());
}

class ShubkaBrowserApp extends StatefulWidget {
  const ShubkaBrowserApp({super.key});

  @override
  State<ShubkaBrowserApp> createState() => _ShubkaBrowserAppState();
}

class _ShubkaBrowserAppState extends State<ShubkaBrowserApp> {
  @override
  Widget build(BuildContext context) {
    return const ShubkaApp();
  }
}
