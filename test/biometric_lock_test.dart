import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:movie_tracker_app/providers/settings_provider.dart';
import 'package:movie_tracker_app/services/app_lock.dart';
import 'package:movie_tracker_app/services/biometric_service.dart';
import 'package:movie_tracker_app/utils/constants.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Relógio falso: só avança quando o teste muda [now].
class FakeClock {
  DateTime now = DateTime(2026, 12, 19, 10);
  DateTime call() => now;
  void advance(Duration duration) => now = now.add(duration);
}

/// `LocalAuthentication` falso, sem hardware: responde com os valores dados
/// (ou lança [error]) e guarda o último pedido.
class FakeLocalAuth implements LocalAuthentication {
  bool canCheck = true;
  List<BiometricType> enrolled = [BiometricType.strong];
  bool authResult = true;
  Object? error;
  bool? lastBiometricOnly;

  @override
  Future<bool> get canCheckBiometrics async {
    if (error != null) throw error!;
    return canCheck;
  }

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async {
    if (error != null) throw error!;
    return enrolled;
  }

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
    lastBiometricOnly = biometricOnly;
    if (error != null) throw error!;
    return authResult;
  }

  @override
  Future<bool> stopAuthentication() async => true;
}

LocalAuthException authError(LocalAuthExceptionCode code) =>
    LocalAuthException(code: code);

void main() {
  group('shouldLockAfterBackground', () {
    final since = DateTime(2026, 12, 19, 10);

    test('não bloqueia até 30 segundos (inclusive)', () {
      expect(shouldLockAfterBackground(since, since), isFalse);
      expect(
        shouldLockAfterBackground(since, since.add(appLockTimeout)),
        isFalse,
      );
    });

    test('bloqueia com mais de 30 segundos', () {
      expect(
        shouldLockAfterBackground(
          since,
          since.add(appLockTimeout + const Duration(milliseconds: 1)),
        ),
        isTrue,
      );
      expect(
        shouldLockAfterBackground(since, since.add(const Duration(hours: 2))),
        isTrue,
      );
    });

    test('bloqueia se o relógio andou para trás', () {
      expect(
        shouldLockAfterBackground(
          since,
          since.subtract(const Duration(seconds: 5)),
        ),
        isTrue,
      );
    });

    test('respeita outro tempo limite', () {
      expect(
        shouldLockAfterBackground(
          since,
          since.add(const Duration(seconds: 11)),
          timeout: const Duration(seconds: 10),
        ),
        isTrue,
      );
    });
  });

  group('AppLock', () {
    late FakeClock clock;
    late AppLock lock;

    setUp(() {
      clock = FakeClock();
      lock = AppLock(clock: clock.call);
    });

    /// Vai para segundo plano, espera [away] e volta.
    bool leaveAndReturn(
      Duration away, {
      bool lockEnabled = true,
      bool signedIn = true,
    }) {
      lock.wentToBackground();
      clock.advance(away);
      return lock.cameToForeground(
        lockEnabled: lockEnabled,
        signedIn: signedIn,
      );
    }

    test('ao abrir, bloqueia com a opção ligada e sessão iniciada', () {
      expect(lock.checkOnStart(lockEnabled: true, signedIn: true), isTrue);
      expect(lock.isLocked, isTrue);
    });

    test('ao abrir, não bloqueia sem a opção ou sem sessão', () {
      expect(lock.checkOnStart(lockEnabled: false, signedIn: true), isFalse);
      expect(
        AppLock().checkOnStart(lockEnabled: true, signedIn: false),
        isFalse,
      );
    });

    test('só o primeiro checkOnStart conta (login depois não bloqueia)', () {
      // Abriu a app sem sessão; depois o utilizador entrou.
      expect(lock.checkOnStart(lockEnabled: true, signedIn: false), isFalse);
      expect(lock.checkOnStart(lockEnabled: true, signedIn: true), isFalse);
      expect(lock.isLocked, isFalse);
    });

    test('voltar depois de 30 segundos não bloqueia; depois de 31 sim', () {
      expect(leaveAndReturn(const Duration(seconds: 30)), isFalse);
      expect(lock.isLocked, isFalse);
      expect(leaveAndReturn(const Duration(seconds: 31)), isTrue);
      expect(lock.isLocked, isTrue);
    });

    test('não bloqueia sem a opção ligada ou sem sessão', () {
      expect(
        leaveAndReturn(const Duration(minutes: 5), lockEnabled: false),
        isFalse,
      );
      expect(
        leaveAndReturn(const Duration(minutes: 5), signedIn: false),
        isFalse,
      );
      expect(lock.isLocked, isFalse);
    });

    test('conta desde a primeira ida para segundo plano', () {
      // hidden e depois paused: o segundo aviso não reinicia a contagem.
      lock.wentToBackground();
      clock.advance(const Duration(seconds: 20));
      lock.wentToBackground();
      clock.advance(const Duration(seconds: 20));
      expect(lock.cameToForeground(lockEnabled: true, signedIn: true), isTrue);
    });

    test('ignora o tempo em segundo plano durante a biometria', () {
      lock.wentToBackground(ignore: true);
      clock.advance(const Duration(minutes: 2));
      expect(lock.cameToForeground(lockEnabled: true, signedIn: true), isFalse);
    });

    test('voltar sem ter saído não bloqueia', () {
      clock.advance(const Duration(minutes: 2));
      expect(lock.cameToForeground(lockEnabled: true, signedIn: true), isFalse);
    });

    test('cada regresso conta só a sua saída', () {
      expect(leaveAndReturn(const Duration(seconds: 10)), isFalse);
      clock.advance(const Duration(minutes: 5)); // em primeiro plano
      expect(leaveAndReturn(const Duration(seconds: 10)), isFalse);
    });

    test('já bloqueada, voltar outra vez não "bloqueia de novo"', () {
      expect(leaveAndReturn(const Duration(minutes: 1)), isTrue);
      expect(leaveAndReturn(const Duration(minutes: 1)), isFalse);
      expect(lock.isLocked, isTrue);
    });

    test('unlock desbloqueia e a contagem recomeça', () {
      lock.checkOnStart(lockEnabled: true, signedIn: true);
      lock.unlock();
      expect(lock.isLocked, isFalse);
      expect(leaveAndReturn(const Duration(seconds: 5)), isFalse);
    });

    test('reset esquece o bloqueio e a saída em curso', () {
      lock.checkOnStart(lockEnabled: true, signedIn: true);
      lock.wentToBackground();
      lock.reset();
      expect(lock.isLocked, isFalse);
      clock.advance(const Duration(minutes: 5));
      expect(lock.cameToForeground(lockEnabled: true, signedIn: true), isFalse);
    });
  });

  group('SettingsProvider', () {
    test('por omissão o bloqueio está desligado', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      expect(settings.isLoaded, isFalse);
      await settings.load();
      expect(settings.isLoaded, isTrue);
      expect(settings.biometricLockEnabled, isFalse);
    });

    test('lê o valor guardado', () async {
      SharedPreferences.setMockInitialValues({
        SettingsProvider.biometricLockKey: true,
      });
      final settings = SettingsProvider();
      await settings.load();
      expect(settings.biometricLockEnabled, isTrue);
    });

    test('guarda a alteração e avisa os listeners', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.load();
      var notified = 0;
      settings.addListener(() => notified++);

      await settings.setBiometricLockEnabled(true);
      expect(settings.biometricLockEnabled, isTrue);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SettingsProvider.biometricLockKey), isTrue);

      // O mesmo valor não volta a avisar.
      await settings.setBiometricLockEnabled(true);
      expect(notified, 1);

      // Uma nova instância (app reaberta) lê o valor guardado.
      final reopened = SettingsProvider();
      await reopened.load();
      expect(reopened.biometricLockEnabled, isTrue);
    });

    test(
      'se a leitura falhar, fica carregado com o bloqueio desligado',
      () async {
        final settings = SettingsProvider(
          preferences: () => Future.error(Exception('disco')),
        );
        await settings.load();
        expect(settings.isLoaded, isTrue);
        expect(settings.biometricLockEnabled, isFalse);
      },
    );
  });

  group('BiometricService.checkAvailability', () {
    late FakeLocalAuth auth;
    late BiometricService service;

    setUp(() {
      auth = FakeLocalAuth();
      service = BiometricService(auth: auth);
    });

    test('com sensor e biometria registada', () async {
      expect(
        await service.checkAvailability(),
        BiometricAvailability.available,
      );
    });

    test('sem sensor', () async {
      auth.canCheck = false;
      expect(
        await service.checkAvailability(),
        BiometricAvailability.noHardware,
      );
    });

    test('com sensor, sem biometria registada', () async {
      auth.enrolled = [];
      expect(
        await service.checkAvailability(),
        BiometricAvailability.notEnrolled,
      );
    });

    test('erros do sistema', () async {
      auth.error = authError(LocalAuthExceptionCode.noBiometricHardware);
      expect(
        await service.checkAvailability(),
        BiometricAvailability.noHardware,
      );
      auth.error = authError(LocalAuthExceptionCode.noBiometricsEnrolled);
      expect(
        await service.checkAvailability(),
        BiometricAvailability.notEnrolled,
      );
      auth.error = authError(LocalAuthExceptionCode.deviceError);
      expect(
        await service.checkAvailability(),
        BiometricAvailability.unavailable,
      );
      auth.error = MissingPluginException();
      expect(
        await service.checkAvailability(),
        BiometricAvailability.noHardware,
      );
      auth.error = PlatformException(code: 'x');
      expect(
        await service.checkAvailability(),
        BiometricAvailability.unavailable,
      );
    });
  });

  group('BiometricService.authenticate', () {
    late FakeLocalAuth auth;
    late BiometricService service;

    setUp(() {
      auth = FakeLocalAuth();
      service = BiometricService(auth: auth);
    });

    test('sucesso, só com biometria', () async {
      expect(await service.authenticate('teste'), BiometricResult.success);
      expect(auth.lastBiometricOnly, isTrue);
      expect(service.isAuthenticating, isFalse);
    });

    test('não reconhecida', () async {
      auth.authResult = false;
      expect(await service.authenticate('teste'), BiometricResult.failed);
    });

    test('códigos de erro', () async {
      final expected = {
        LocalAuthExceptionCode.userCanceled: BiometricResult.cancelled,
        LocalAuthExceptionCode.systemCanceled: BiometricResult.cancelled,
        LocalAuthExceptionCode.timeout: BiometricResult.cancelled,
        LocalAuthExceptionCode.temporaryLockout: BiometricResult.lockedOut,
        LocalAuthExceptionCode.biometricLockout:
            BiometricResult.lockedOutPermanently,
        LocalAuthExceptionCode.noBiometricHardware: BiometricResult.noHardware,
        LocalAuthExceptionCode.noBiometricsEnrolled:
            BiometricResult.notEnrolled,
        LocalAuthExceptionCode.authInProgress: BiometricResult.inProgress,
        LocalAuthExceptionCode.unknownError: BiometricResult.error,
      };
      for (final entry in expected.entries) {
        auth.error = authError(entry.key);
        expect(
          await service.authenticate('teste'),
          entry.value,
          reason: entry.key.name,
        );
      }
      auth.error = PlatformException(code: 'x');
      expect(await service.authenticate('teste'), BiometricResult.error);
    });

    test(
      'isAuthenticating durante o pedido; um segundo pedido é ignorado',
      () async {
        final first = service.authenticate('teste');
        expect(service.isAuthenticating, isTrue);
        expect(await service.authenticate('teste'), BiometricResult.inProgress);
        expect(await first, BiometricResult.success);
        expect(service.isAuthenticating, isFalse);
      },
    );

    test('todos os códigos do local_auth têm um resultado', () {
      for (final code in LocalAuthExceptionCode.values) {
        expect(() => biometricResultForCode(code), returnsNormally);
      }
    });
  });

  group('mensagens', () {
    test('cada resultado e disponibilidade tem uma mensagem diferente', () {
      final results = BiometricResult.values.map(biometricResultMessage);
      expect(results.toSet().length, BiometricResult.values.length);
      final availabilities = BiometricAvailability.values.map(
        biometricAvailabilityMessage,
      );
      expect(
        availabilities.toSet().length,
        BiometricAvailability.values.length,
      );
    });

    test('bloqueio por tentativas explica o que fazer', () {
      expect(
        biometricResultMessage(BiometricResult.lockedOut),
        contains('Espera'),
      );
      expect(
        biometricResultMessage(BiometricResult.lockedOutPermanently),
        contains('PIN'),
      );
    });
  });
}
