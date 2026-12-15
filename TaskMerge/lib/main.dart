import 'package:flutter/material.dart';

import 'core/app_state.dart';
import 'ui/root_page.dart';
import 'ui/login_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState()..init();
  runApp(TaskMergeApp(state: state));
}

class TaskMergeApp extends StatelessWidget {
  const TaskMergeApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF00B4D8);
    return MaterialApp(
      title: 'Task Merge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (!state.ready) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return state.blazeup.isLoggedIn
              ? RootPage(state: state)
              : LoginPage(state: state);
        },
      ),
    );
  }
}
