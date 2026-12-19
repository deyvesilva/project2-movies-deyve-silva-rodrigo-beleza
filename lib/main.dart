import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
// Só o tipo User: o firebase_auth também exporta uma classe AuthProvider.
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/data_provider.dart';
import 'providers/quote_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DataProvider()),
        // init(): citação do dia (cache ou API) e lote de citações.
        ChangeNotifierProvider(create: (_) => QuoteProvider()..init()),
      ],
      child: const MovieTrackerApp(),
    ),
  );
}

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Movie Tracker',
      debugShowCheckedModeBanner: false, // Tira a fita chata de "DEBUG"
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        primaryColor: Colors.indigo,
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Decide entre o ecrã de login e o ecrã principal a partir de
/// `authStateChanges`.
///
/// Sempre que o utilizador muda (entrar, registar ou terminar sessão), fecha
/// todos os ecrãs e diálogos abertos por cima, para que não fiquem ecrãs da
/// sessão anterior (por exemplo, o registo depois de criar a conta, ou o
/// perfil depois de terminar sessão).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _currentUid;

  void _closeRoutesIfUserChanged(String? uid) {
    if (uid == _currentUid) return;
    _currentUid = uid;
    // Depois do frame atual: não se pode navegar durante o build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: context.read<AuthProvider>().authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        _closeRoutesIfUserChanged(user?.uid);
        return user == null ? const LoginScreen() : const HomeScreen();
      },
    );
  }
}
