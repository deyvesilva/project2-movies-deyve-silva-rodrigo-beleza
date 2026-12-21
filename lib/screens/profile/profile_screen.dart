import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/data_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/biometric_service.dart';
import '../../utils/error_messages.dart';

/// Dados da conta, bloqueio com biometria e opção para terminar sessão.
///
/// Depois de terminar sessão não há navegação aqui: o StreamBuilder do
/// main.dart fecha este ecrã e mostra o ecrã de login.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// `null` enquanto se verifica se o dispositivo tem biometria.
  BiometricAvailability? _biometrics;
  bool _changingLock = false;

  @override
  void initState() {
    super.initState();
    // Para que "Email verificado" fique certo se o link já foi aberto.
    context.read<AuthProvider>().reloadUser();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final availability = await context
        .read<BiometricService>()
        .checkAvailability();
    if (mounted) setState(() => _biometrics = availability);
  }

  /// Ligar pede primeiro uma autenticação com sucesso; desligar não (o
  /// utilizador já está dentro da app).
  Future<void> _setBiometricLock(bool enable) async {
    final settings = context.read<SettingsProvider>();
    if (!enable) {
      await settings.setBiometricLockEnabled(false);
      return;
    }

    final biometric = context.read<BiometricService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _changingLock = true);
    final result = await biometric.authenticate(
      'Confirma a tua identidade para ligar o bloqueio',
    );
    if (result == BiometricResult.success) {
      await settings.setBiometricLockEnabled(true);
    }
    if (!mounted) return;
    setState(() => _changingLock = false);

    if (result == BiometricResult.inProgress) return;
    final ok = result == BiometricResult.success;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Bloqueio com biometria ligado.'
              : 'Bloqueio não ligado. ${biometricResultMessage(result)}',
        ),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );
    // Se a biometria deixou de estar disponível, o interruptor passa a
    // explicar porquê.
    if (result == BiometricResult.noHardware ||
        result == BiometricResult.notEnrolled) {
      _checkBiometrics();
    }
  }

  Widget _biometricLockTile(SettingsProvider settings) {
    final enabled = settings.biometricLockEnabled;
    final availability = _biometrics;
    final available = availability == BiometricAvailability.available;
    // Desligar é sempre possível, mesmo que a biometria tenha sido removida
    // do telemóvel depois de ligar a opção.
    final canChange = !_changingLock && (available || enabled);

    return SwitchListTile(
      secondary: const Icon(Icons.fingerprint),
      title: const Text('Bloquear a app com biometria'),
      subtitle: Text(
        availability == null
            ? 'A verificar a biometria do dispositivo...'
            : biometricAvailabilityMessage(availability),
      ),
      value: enabled,
      onChanged: canChange ? _setBiometricLock : null,
    );
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await auth.signOut();
    if (result != AuthResult.success) {
      messenger.showSnackBar(
        SnackBar(content: Text(auth.errorMessage), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final primary = Theme.of(context).primaryColor;

    final email = user?.email;
    final verified = user?.emailVerified ?? false;
    final movieCountStream = context.watch<DataProvider>().movieCountStream;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: primary,
              child: const Icon(Icons.person, size: 48, color: Colors.white),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            elevation: 3,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.email),
                  title: const Text('Email'),
                  subtitle: Text(email ?? 'Não definido'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    verified ? Icons.verified : Icons.mark_email_unread,
                    color: verified ? Colors.green : Colors.orange,
                  ),
                  title: const Text('Email verificado'),
                  subtitle: Text(
                    verified
                        ? 'Sim'
                        : 'Não. Abre o link que enviámos para o teu email.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.login),
                  title: const Text('Fornecedor de login'),
                  subtitle: Text(auth.providerLabel),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.movie),
                  title: const Text('Filmes guardados'),
                  // Contador users/{uid}.movieCount, em tempo real.
                  subtitle: StreamBuilder<int>(
                    stream: movieCountStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return const Text('Indisponível');
                      if (!snapshot.hasData) return const Text('A carregar...');
                      return Text('${snapshot.data}');
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 3,
            child: _biometricLockTile(context.watch<SettingsProvider>()),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: auth.isLoading ? null : _signOut,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.logout),
            label: const Text(
              'Terminar sessão',
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
