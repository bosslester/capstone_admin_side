import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app_state.dart'; // uses final appState = AppState()..start();
import 'pages/login_page.dart';
import 'pages/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Initialize Firebase (works on Web and Android)
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyDtaxKWbtdb4zFmhKKw9HU3vMRY6pwRqRU",
      authDomain: "capstone-10817.firebaseapp.com",
      projectId: "capstone-10817",
      storageBucket: "capstone-10817.firebasestorage.app",
      messagingSenderId: "115869004313",
      appId: "1:115869004313:web:1da97fc5c46ba1e8bc7088",
      measurementId: "G-DBJ95WC5NV",
    ),
  );

  // Start listening to auth state / role (no UI changes)
  appState.start();

  runApp(const FixItMonitorApp());
}

class FixItMonitorApp extends StatelessWidget {
  const FixItMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF7BD3F7);

    return MaterialApp(
      title: 'FixIt Wizard - Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Color(0xFFF1F6FC),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
          isDense: true,
        ),
      ),

      // ✅ AuthGate decides which screen to show without changing your design
      home: const _AuthGate(),

      // Keep your named routes for navigation elsewhere
      routes: {
        '/login': (_) => const LoginPage(),
        '/home': (_) => const Shell(),
      },

      // Simple guards for manual navigations
      onGenerateRoute: (settings) {
        // If code tries to go to /home while signed out → send to /login
        if (settings.name == '/home' && !appState.isLoggedIn) {
          return MaterialPageRoute(builder: (_) => const LoginPage());
        }
        // If code tries to go to /login while signed in → send to /home
        if (settings.name == '/login' && appState.isLoggedIn) {
          return MaterialPageRoute(builder: (_) => const Shell());
        }
        return null;
      },
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    // Rebuild when auth/role is ready; shows a tiny splash while initializing
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        if (!appState.isReady) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // Signed in → Shell, else → Login
        return appState.isLoggedIn ? const Shell() : const LoginPage();
      },
    );
  }
}
