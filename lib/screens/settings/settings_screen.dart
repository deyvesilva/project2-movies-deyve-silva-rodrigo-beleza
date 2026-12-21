import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../services/biometric_service.dart';
import '../../utils/error_messages.dart';
import '../../widgets/common/status_snack_bar.dart';

/// Definições do dispositivo: tema, ordenação por omissão da lista e
/// bloqueio com biometria. Ficam em `shared_preferences` (não na conta).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// `null` enquanto se verifica se o dispositivo tem biometria.
  BiometricAvailability? _biometrics;
  bool _changingLock = false;

  @override
  void initState() {
    super.initState();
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
    final snackBars = StatusSnackBars.of(context);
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
    if (result == BiometricResult.success) {
      snackBars.success('Bloqueio com biometria ligado.');
    } else {
      snackBars.error('Bloqueio não ligado. ${biometricResultMessage(result)}');
    }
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

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Definições')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const _SectionTitle('Aspeto'),
          Card(
            elevation: 3,
            child: _SegmentedTile<ThemeMode>(
              icon: Icons.brightness_6,
              title: 'Tema',
              subtitle: switch (settings.themeMode) {
                ThemeMode.system =>
                  'Segue o tema claro ou escuro do telemóvel.',
                ThemeMode.light => 'Sempre claro.',
                ThemeMode.dark => 'Sempre escuro.',
              },
              selected: settings.themeMode,
              onChanged: settings.setThemeMode,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto),
                  label: Text('Sistema'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode),
                  label: Text('Claro'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode),
                  label: Text('Escuro'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Lista de filmes'),
          Card(
            elevation: 3,
            child: _SegmentedTile<bool>(
              icon: Icons.sort,
              title: 'Ordenação por omissão',
              subtitle:
                  '${settings.defaultSortDescending ? 'Melhor' : 'Pior'} '
                  'avaliação primeiro. O botão ★ do ecrã principal muda a '
                  'ordem só até fechares a app ou terminares sessão.',
              selected: settings.defaultSortDescending,
              onChanged: settings.setDefaultSortDescending,
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.arrow_downward),
                  label: Text('Decrescente'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.arrow_upward),
                  label: Text('Crescente'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Segurança'),
          Card(elevation: 3, child: _biometricLockTile(settings)),
          const SizedBox(height: 16),
          Text(
            'Estas definições ficam guardadas neste dispositivo, não na tua '
            'conta.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// Uma definição com várias opções: título, explicação e botões
/// segmentados por baixo (cabem melhor do que ao lado, em ecrãs estreitos).
class _SegmentedTile<T> extends StatelessWidget {
  const _SegmentedTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onChanged,
    required this.segments,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final T selected;
  final ValueChanged<T> onChanged;
  final List<ButtonSegment<T>> segments;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(subtitle),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<T>(
              segments: segments,
              selected: {selected},
              showSelectedIcon: false,
              onSelectionChanged: (values) => onChanged(values.first),
            ),
          ),
        ],
      ),
    );
  }
}
