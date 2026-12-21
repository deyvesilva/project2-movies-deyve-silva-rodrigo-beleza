import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/data_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common/status_snack_bar.dart';

/// Dados da conta e opção para terminar sessão. As definições do
/// dispositivo (tema, ordenação, biometria) estão no ecrã de definições.
///
/// Depois de terminar sessão não há navegação aqui: o StreamBuilder do
/// main.dart fecha este ecrã e mostra o ecrã de login.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // Para que "Email verificado" fique certo se o link já foi aberto.
    context.read<AuthProvider>().reloadUser();
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthProvider>();
    final snackBars = StatusSnackBars.of(context);
    final result = await auth.signOut();
    if (result != AuthResult.success) snackBars.error(auth.errorMessage);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final scheme = Theme.of(context).colorScheme;
    final status = StatusColors.of(context);

    final email = user?.email;
    final verified = user?.emailVerified ?? false;
    final movieCountStream = context.watch<DataProvider>().movieCountStream;

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: scheme.primary,
              child: Icon(Icons.person, size: 48, color: scheme.onPrimary),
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
                    color: verified ? status.success : status.warning,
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
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: auth.isLoading ? null : _signOut,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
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
