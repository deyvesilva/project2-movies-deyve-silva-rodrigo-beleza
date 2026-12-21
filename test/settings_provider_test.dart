import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:movie_tracker_app/providers/data_provider.dart';
import 'package:movie_tracker_app/providers/settings_provider.dart';
import 'package:movie_tracker_app/screens/settings/settings_screen.dart';
import 'package:movie_tracker_app/services/biometric_service.dart';
import 'package:movie_tracker_app/utils/app_theme.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `LocalAuthentication` falso, sem hardware.
class FakeLocalAuth implements LocalAuthentication {
  bool canCheck = true;
  bool authResult = true;
  int authenticateCalls = 0;

  @override
  Future<bool> get canCheckBiometrics async => canCheck;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      canCheck ? [BiometricType.strong] : [];

  @override
  Future<bool> isDeviceSupported() async => canCheck;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const <AuthMessages>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    authenticateCalls++;
    return authResult;
  }

  @override
  Future<bool> stopAuthentication() async => true;
}

/// Contraste entre duas cores (WCAG): 1 (igual) a 21 (preto e branco).
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

Future<SettingsProvider> loadedSettings() async {
  final settings = SettingsProvider();
  await settings.load();
  return settings;
}

void main() {
  group('SettingsProvider: valores por omissão', () {
    test('sem nada guardado', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      expect(settings.isLoaded, isFalse);
      await settings.load();
      expect(settings.isLoaded, isTrue);
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.defaultSortDescending, isTrue);
      expect(settings.biometricLockEnabled, isFalse);
    });

    test(
      'se a leitura falhar, fica carregado com os valores por omissão',
      () async {
        final settings = SettingsProvider(
          preferences: () => Future.error(Exception('disco')),
        );
        await settings.load();
        expect(settings.isLoaded, isTrue);
        expect(settings.themeMode, ThemeMode.system);
        expect(settings.defaultSortDescending, isTrue);
        expect(settings.biometricLockEnabled, isFalse);
      },
    );
  });

  group('SettingsProvider: guardar e ler', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('lê os valores guardados', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.themeModeKey: 'dark',
        SettingsProvider.defaultSortDescendingKey: false,
        SettingsProvider.biometricLockKey: true,
      });
      final settings = await loadedSettings();
      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.defaultSortDescending, isFalse);
      expect(settings.biometricLockEnabled, isTrue);
    });

    test('cada tema fica guardado com o nome e volta a ser lido', () async {
      for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
        final settings = await loadedSettings();
        await settings.setThemeMode(mode);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(SettingsProvider.themeModeKey), mode.name);
        // Uma nova instância (app reaberta) lê o valor guardado.
        expect((await loadedSettings()).themeMode, mode);
      }
    });

    test('tema: avisa os listeners uma vez por alteração', () async {
      final settings = await loadedSettings();
      var notified = 0;
      settings.addListener(() => notified++);

      await settings.setThemeMode(ThemeMode.dark);
      expect(settings.themeMode, ThemeMode.dark);
      expect(notified, 1);

      // O mesmo valor não volta a avisar.
      await settings.setThemeMode(ThemeMode.dark);
      expect(notified, 1);
    });

    test('ordenação por omissão: guarda, avisa e volta a ser lida', () async {
      final settings = await loadedSettings();
      var notified = 0;
      settings.addListener(() => notified++);

      await settings.setDefaultSortDescending(false);
      expect(settings.defaultSortDescending, isFalse);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SettingsProvider.defaultSortDescendingKey), isFalse);

      await settings.setDefaultSortDescending(false);
      expect(notified, 1);

      expect((await loadedSettings()).defaultSortDescending, isFalse);
    });

    test('bloqueio com biometria: guarda, avisa e volta a ser lido', () async {
      final settings = await loadedSettings();
      var notified = 0;
      settings.addListener(() => notified++);

      await settings.setBiometricLockEnabled(true);
      expect(settings.biometricLockEnabled, isTrue);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SettingsProvider.biometricLockKey), isTrue);

      await settings.setBiometricLockEnabled(true);
      expect(notified, 1);

      expect((await loadedSettings()).biometricLockEnabled, isTrue);
    });

    test('se guardar falhar, o valor fica em memória sem erro', () async {
      var calls = 0;
      final settings = SettingsProvider(
        preferences: () {
          calls++;
          // A leitura funciona; a escrita falha.
          return calls == 1
              ? SharedPreferences.getInstance()
              : Future.error(Exception('disco cheio'));
        },
      );
      await settings.load();
      await settings.setThemeMode(ThemeMode.dark);
      expect(settings.themeMode, ThemeMode.dark);
    });
  });

  group('SettingsProvider: valor guardado inválido', () {
    test('tema desconhecido volta a Sistema', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.themeModeKey: 'roxo',
      });
      expect((await loadedSettings()).themeMode, ThemeMode.system);
    });

    test('valores de outro tipo voltam aos valores por omissão', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.themeModeKey: 2, // ThemeMode.dark.index
        SettingsProvider.defaultSortDescendingKey: 'false',
        SettingsProvider.biometricLockKey: 'true',
      });
      final settings = await loadedSettings();
      expect(settings.isLoaded, isTrue);
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.defaultSortDescending, isTrue);
      expect(settings.biometricLockEnabled, isFalse);
    });

    test('um valor inválido não estraga os outros', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.themeModeKey: 'light',
        SettingsProvider.defaultSortDescendingKey: 0,
        SettingsProvider.biometricLockKey: true,
      });
      final settings = await loadedSettings();
      expect(settings.themeMode, ThemeMode.light);
      expect(settings.defaultSortDescending, isTrue);
      expect(settings.biometricLockEnabled, isTrue);
    });

    test('depois de um valor inválido, guardar corrige-o', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.themeModeKey: 2,
      });
      final settings = await loadedSettings();
      await settings.setThemeMode(ThemeMode.dark);
      expect((await loadedSettings()).themeMode, ThemeMode.dark);
    });

    test('themeModeFromName', () {
      expect(SettingsProvider.themeModeFromName('system'), ThemeMode.system);
      expect(SettingsProvider.themeModeFromName('light'), ThemeMode.light);
      expect(SettingsProvider.themeModeFromName('dark'), ThemeMode.dark);
      expect(SettingsProvider.themeModeFromName('Dark'), ThemeMode.system);
      expect(SettingsProvider.themeModeFromName(''), ThemeMode.system);
      expect(SettingsProvider.themeModeFromName(null), ThemeMode.system);
    });
  });

  group('DataProvider e a ordenação por omissão', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    DataProvider dataProvider(SettingsProvider? settings) => DataProvider(
      authStateChanges: const Stream<User?>.empty(),
      settings: settings,
    );

    test('sem definições começa em decrescente', () {
      final data = dataProvider(null);
      expect(data.sortDescending, isTrue);
      data.dispose();
    });

    test('começa com a ordenação guardada nas definições', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.defaultSortDescendingKey: false,
      });
      final data = dataProvider(await loadedSettings());
      expect(data.sortDescending, isFalse);
      data.dispose();
    });

    test(
      'o botão de alternar continua a funcionar e não muda as definições',
      () async {
        final settings = await loadedSettings();
        final data = dataProvider(settings);
        data.toggleSortOrder();
        expect(data.sortDescending, isFalse);
        data.toggleSortOrder();
        expect(data.sortDescending, isTrue);
        expect(settings.defaultSortDescending, isTrue);
        data.dispose();
      },
    );

    test('mudar a ordenação por omissão aplica-a logo à lista', () async {
      final settings = await loadedSettings();
      final data = dataProvider(settings);
      var notified = 0;
      data.addListener(() => notified++);

      await settings.setDefaultSortDescending(false);
      expect(data.sortDescending, isFalse);
      expect(notified, 1);

      // Depois de alternar no ecrã principal, mudar a ordenação por omissão
      // para a ordem que já está na lista não faz nada.
      data.toggleSortOrder(); // decrescente
      await settings.setDefaultSortDescending(true);
      expect(data.sortDescending, isTrue);
      expect(notified, 2);
      data.dispose();
    });

    test('outras definições (tema) não mexem na ordenação', () async {
      final settings = await loadedSettings();
      final data = dataProvider(settings);
      data.toggleSortOrder();
      var notified = 0;
      data.addListener(() => notified++);
      await settings.setThemeMode(ThemeMode.dark);
      expect(data.sortDescending, isFalse);
      expect(notified, 0);
      data.dispose();
    });

    test('depois do dispose deixa de ouvir as definições', () async {
      final settings = await loadedSettings();
      dataProvider(settings).dispose();
      // Com o listener ainda registado, o DataProvider já descartado
      // lançaria um erro ao notificar.
      await settings.setDefaultSortDescending(false);
    });
  });

  group('Temas', () {
    final light = buildAppTheme(Brightness.light);
    final dark = buildAppTheme(Brightness.dark);

    test('cada tema tem o brilho certo e Material 3', () {
      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(light.extension<StatusColors>(), StatusColors.light);
      expect(dark.extension<StatusColors>(), StatusColors.dark);
    });

    for (final (name, theme) in [('claro', light), ('escuro', dark)]) {
      test('tema $name: texto com contraste de pelo menos 4,5:1', () {
        final scheme = theme.colorScheme;
        final status = theme.extension<StatusColors>()!;
        final pairs = <String, (Color, Color)>{
          'barra superior': (
            theme.appBarTheme.foregroundColor!,
            theme.appBarTheme.backgroundColor!,
          ),
          'botão +': (
            theme.floatingActionButtonTheme.foregroundColor!,
            theme.floatingActionButtonTheme.backgroundColor!,
          ),
          'texto secundário': (scheme.onSurfaceVariant, scheme.surface),
          'faixa da citação': (
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          ),
          'SnackBar de erro': (scheme.onError, scheme.error),
          'SnackBar de sucesso': (status.onSuccess, status.success),
          'SnackBar de aviso': (status.onWarning, status.warning),
          'aviso como texto': (status.warning, scheme.surface),
          'erro como texto': (scheme.error, scheme.surface),
        };
        pairs.forEach((label, colors) {
          expect(
            contrast(colors.$1, colors.$2),
            greaterThanOrEqualTo(4.5),
            reason: label,
          );
        });
      });
    }
  });

  group('SettingsScreen', () {
    late FakeLocalAuth auth;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      auth = FakeLocalAuth();
    });

    Future<SettingsProvider> pumpSettings(WidgetTester tester) async {
      final settings = await loadedSettings();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            Provider.value(value: BiometricService(auth: auth)),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              theme: buildAppTheme(Brightness.light),
              darkTheme: buildAppTheme(Brightness.dark),
              themeMode: context.watch<SettingsProvider>().themeMode,
              home: const SettingsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return settings;
    }

    Brightness currentBrightness(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(SettingsScreen))).brightness;

    testWidgets('escolher Escuro e Claro muda o tema e guarda-o', (
      tester,
    ) async {
      final settings = await pumpSettings(tester);
      expect(currentBrightness(tester), Brightness.light);

      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();
      expect(settings.themeMode, ThemeMode.dark);
      expect(currentBrightness(tester), Brightness.dark);
      expect(find.text('Sempre escuro.'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SettingsProvider.themeModeKey), 'dark');

      await tester.tap(find.text('Claro'));
      await tester.pumpAndSettle();
      expect(currentBrightness(tester), Brightness.light);
    });

    testWidgets('escolher Crescente muda a ordenação por omissão', (
      tester,
    ) async {
      final settings = await pumpSettings(tester);
      await tester.tap(find.text('Crescente'));
      await tester.pumpAndSettle();
      expect(settings.defaultSortDescending, isFalse);
      expect(find.textContaining('Pior avaliação primeiro'), findsOneWidget);
    });

    testWidgets('ligar o bloqueio pede a biometria primeiro', (tester) async {
      final settings = await pumpSettings(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(auth.authenticateCalls, 1);
      expect(settings.biometricLockEnabled, isTrue);
      expect(find.text('Bloqueio com biometria ligado.'), findsOneWidget);

      // No ecrã de teste (800x600) a SnackBar tapa o interruptor.
      ScaffoldMessenger.of(tester.element(find.byType(SettingsScreen)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();

      // Desligar não pede nada.
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(auth.authenticateCalls, 1);
      expect(settings.biometricLockEnabled, isFalse);
    });

    testWidgets('biometria não reconhecida: o bloqueio fica desligado', (
      tester,
    ) async {
      auth.authResult = false;
      final settings = await pumpSettings(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(settings.biometricLockEnabled, isFalse);
      expect(find.textContaining('Bloqueio não ligado.'), findsOneWidget);
    });

    testWidgets('sem biometria, o interruptor fica desativado e explica', (
      tester,
    ) async {
      auth.canCheck = false;
      await pumpSettings(tester);
      final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(tile.onChanged, isNull);
      expect(
        find.text(
          biometricAvailabilityMessage(BiometricAvailability.noHardware),
        ),
        findsOneWidget,
      );
    });
  });
}
