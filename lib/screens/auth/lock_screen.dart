import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/biometric_service.dart';
import '../../utils/error_messages.dart';

/// Ecrã de bloqueio: pede a biometria e só sai daqui com sucesso
/// ([onUnlocked]) ou terminando a sessão.
///
/// É aberto pelo `AuthGate` (main.dart) como uma rota por cima de todas as
/// outras, por isso os ecrãs que estavam abertos (por exemplo, um formulário
/// a meio) continuam lá depois de desbloquear. O botão "voltar" não o fecha.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _authenticating = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    // Pede logo a biometria, depois do primeiro frame (o diálogo do sistema
    // precisa da Activity visível).
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  Future<void> _authenticate() async {
    if (_authenticating || !mounted) return;
    setState(() {
      _authenticating = true;
      _message = null;
    });
    final result = await context.read<BiometricService>().authenticate(
      'Desbloqueia o Movie Tracker',
    );
    if (!mounted) return;
    if (result == BiometricResult.success) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _authenticating = false;
      // Um pedido repetido não é um erro para mostrar.
      if (result != BiometricResult.inProgress) {
        _message = biometricResultMessage(result);
      }
    });
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    // Com sucesso, o AuthGate fecha este ecrã e mostra o login.
    final result = await auth.signOut();
    if (result != AuthResult.success) {
      messenger.showSnackBar(
        SnackBar(content: Text(auth.errorMessage), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).primaryColor;
    final email = context.read<AuthProvider>().user?.email;
    final signingOut = context.watch<AuthProvider>().isLoading;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.lock, size: 72, color: primary),
                  const SizedBox(height: 24),
                  const Text(
                    'Movie Tracker bloqueado',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    email == null
                        ? 'Usa a impressão digital ou o rosto para continuar.'
                        : 'Sessão de $email.\nUsa a impressão digital ou o '
                              'rosto para continuar.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_message != null) ...[
                    Text(
                      _message!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 24),
                  ],
                  ElevatedButton.icon(
                    onPressed: _authenticating || signingOut
                        ? null
                        : _authenticate,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.fingerprint),
                    label: Text(
                      _authenticating ? 'A aguardar...' : 'Tentar de novo',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: signingOut ? null : _signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Terminar sessão'),
                  ),
                  const Text(
                    'Ao terminar sessão, o bloqueio com biometria é desligado '
                    'neste dispositivo. Podes voltar a entrar com o email ou '
                    'com a conta Google.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
