import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
// Só o tipo User: o firebase_auth também exporta uma classe AuthProvider.
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/data_provider.dart';
import 'providers/quote_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/auth/lock_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_screen.dart';
import 'services/app_lock.dart';
import 'services/biometric_service.dart';
import 'services/poster_picker_service.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart' show appLockTimeout;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // As definições (tema incluído) são lidas antes do primeiro frame, para a
  // app não abrir com o tema errado e mudar logo a seguir.
  final settings = SettingsProvider();
  await settings.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        // Começa com a ordenação por omissão das definições.
        ChangeNotifierProvider(create: (_) => DataProvider(settings: settings)),
        // init(): citação do dia (cache ou API) e lote de citações.
        ChangeNotifierProvider(create: (_) => QuoteProvider()..init()),
        // Uma só instância: o AuthGate consulta isAuthenticating.
        Provider(create: (_) => BiometricService()),
        // Uma só instância: o AuthGate consulta isPicking.
        Provider(create: (_) => PosterPickerService()),
      ],
      child: const MovieTrackerApp(),
    ),
  );
}

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({super.key});

  static final ThemeData _lightTheme = buildAppTheme(Brightness.light);
  static final ThemeData _darkTheme = buildAppTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (settings) => settings.themeMode,
    );

    return MaterialApp(
      title: 'Movie Tracker',
      debugShowCheckedModeBanner: false, // Tira a fita chata de "DEBUG"
      // ThemeMode.system segue o tema do telemóvel; a troca é animada pelo
      // próprio MaterialApp.
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}

/// Decide entre o ecrã de login e o ecrã principal a partir de
/// `authStateChanges`, e bloqueia a app com biometria quando a opção está
/// ligada.
///
/// Sempre que o utilizador muda (entrar, registar ou terminar sessão), fecha
/// todos os ecrãs e diálogos abertos por cima, para que não fiquem ecrãs da
/// sessão anterior (por exemplo, o registo depois de criar a conta, ou o
/// perfil depois de terminar sessão).
///
/// Bloqueio (só com sessão iniciada; o login nunca é bloqueado):
/// - ao abrir a app, se já houver sessão;
/// - ao voltar ao primeiro plano depois de mais de [appLockTimeout] em
///   segundo plano.
///
/// O [LockScreen] abre como uma rota por cima de todas as outras, para não
/// perder o que estava aberto. Terminar sessão desliga o bloqueio neste
/// dispositivo.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  String? _currentUid;
  final AppLock _appLock = AppLock();

  /// Rota do ecrã de bloqueio, enquanto está aberta.
  Route<void>? _lockRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // O diálogo de biometria e a câmara/galeria do poster põem a app em
        // segundo plano: esse tempo não conta. Sem sessão também não há nada
        // a bloquear.
        _appLock.wentToBackground(
          ignore:
              _currentUid == null ||
              context.read<BiometricService>().isAuthenticating ||
              context.read<PosterPickerService>().isPicking,
        );
      case AppLifecycleState.resumed:
        final locked = _appLock.cameToForeground(
          lockEnabled: context.read<SettingsProvider>().biometricLockEnabled,
          signedIn: _currentUid != null,
        );
        if (locked) _showLockScreen();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  void _showLockScreen() {
    if (!mounted || _lockRoute != null) return;
    final route = PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => LockScreen(onUnlocked: _unlock),
    );
    _lockRoute = route;
    Navigator.of(context).push(route);
    // Para o build trocar o ecrã vazio do arranque pelo ecrã principal.
    setState(() {});
  }

  void _unlock() {
    _appLock.unlock();
    final route = _lockRoute;
    _lockRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  void _onUserChanged(String? uid) {
    if (uid == _currentUid) return;
    final signedOut = _currentUid != null && uid == null;
    _currentUid = uid;
    // O popUntil abaixo também fecha o ecrã de bloqueio, se estiver aberto.
    _appLock.reset();
    _lockRoute = null;
    // Depois do frame atual: não se pode navegar durante o build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      if (signedOut) {
        context.read<SettingsProvider>().setBiometricLockEnabled(false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return StreamBuilder<User?>(
      stream: context.read<AuthProvider>().authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting ||
            !settings.isLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        _onUserChanged(user?.uid);

        final lockOnStart = _appLock.checkOnStart(
          lockEnabled: settings.biometricLockEnabled,
          signedIn: user != null,
        );
        if (lockOnStart) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _showLockScreen(),
          );
        }

        if (user == null) return const LoginScreen();
        // No arranque, até o ecrã de bloqueio abrir, não mostra os filmes.
        if (_appLock.isLocked && _lockRoute == null) {
          return const Scaffold();
        }
        return const HomeScreen();
      },
    );
  }
}
