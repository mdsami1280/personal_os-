import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'routing/router.dart';
import 'theme/plos_theme.dart';

class PlosApp extends ConsumerWidget {
  const PlosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Personal Life OS',
      debugShowCheckedModeBanner: false,
      theme: PlosTheme.light(),
      darkTheme: PlosTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: PlosRouter.router,
    );
  }
}
