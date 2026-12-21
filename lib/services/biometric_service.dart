import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Se o dispositivo pode usar a biometria.
enum BiometricAvailability {
  /// Tem sensor e pelo menos uma biometria registada.
  available,

  /// Não tem sensor biométrico (ou a plataforma não suporta biometria).
  noHardware,

  /// Tem sensor, mas não há nenhuma impressão digital ou rosto registado.
  notEnrolled,

  /// Não foi possível saber (erro do sistema ou sensor ocupado).
  unavailable,
}

/// Resultado de um pedido de autenticação.
enum BiometricResult {
  success,

  /// A biometria não foi reconhecida.
  failed,

  /// O utilizador (ou o sistema) cancelou o pedido.
  cancelled,

  /// Demasiadas tentativas falhadas: bloqueado durante uns segundos.
  lockedOut,

  /// Demasiadas tentativas falhadas: a biometria só volta a funcionar
  /// depois de desbloquear o telemóvel com PIN, padrão ou password.
  lockedOutPermanently,

  noHardware,
  notEnrolled,

  /// Já há um pedido em curso: este foi ignorado.
  inProgress,

  /// Outro erro do sistema.
  error,
}

/// Converte o código de uma [LocalAuthException] num [BiometricResult].
BiometricResult biometricResultForCode(LocalAuthExceptionCode code) {
  switch (code) {
    case LocalAuthExceptionCode.userCanceled:
    case LocalAuthExceptionCode.systemCanceled:
    case LocalAuthExceptionCode.timeout:
    case LocalAuthExceptionCode.userRequestedFallback:
      return BiometricResult.cancelled;
    case LocalAuthExceptionCode.temporaryLockout:
      return BiometricResult.lockedOut;
    case LocalAuthExceptionCode.biometricLockout:
      return BiometricResult.lockedOutPermanently;
    case LocalAuthExceptionCode.noBiometricHardware:
    case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
      return BiometricResult.noHardware;
    case LocalAuthExceptionCode.noBiometricsEnrolled:
    case LocalAuthExceptionCode.noCredentialsSet:
      return BiometricResult.notEnrolled;
    case LocalAuthExceptionCode.authInProgress:
      return BiometricResult.inProgress;
    case LocalAuthExceptionCode.uiUnavailable:
    case LocalAuthExceptionCode.deviceError:
    case LocalAuthExceptionCode.unknownError:
      return BiometricResult.error;
  }
}

/// Biometria do dispositivo (impressão digital ou rosto), com o `local_auth`.
///
/// Há uma só instância na app (registada no `MultiProvider`), para que o
/// `AuthGate` saiba, por [isAuthenticating], que a app foi para segundo plano
/// por causa do próprio pedido de biometria e não a bloqueie por isso.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;
  bool _isAuthenticating = false;

  /// `true` enquanto o diálogo de biometria está aberto.
  bool get isAuthenticating => _isAuthenticating;

  Future<BiometricAvailability> checkAvailability() async {
    try {
      if (!await _auth.canCheckBiometrics) {
        return BiometricAvailability.noHardware;
      }
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isEmpty
          ? BiometricAvailability.notEnrolled
          : BiometricAvailability.available;
    } on LocalAuthException catch (e) {
      print('BiometricService Erro (checkAvailability): $e');
      switch (biometricResultForCode(e.code)) {
        case BiometricResult.noHardware:
          return BiometricAvailability.noHardware;
        case BiometricResult.notEnrolled:
          return BiometricAvailability.notEnrolled;
        default:
          return BiometricAvailability.unavailable;
      }
    } on MissingPluginException {
      // Plataforma sem implementação do local_auth.
      return BiometricAvailability.noHardware;
    } on PlatformException catch (e) {
      print('BiometricService Erro (checkAvailability): $e');
      return BiometricAvailability.unavailable;
    }
  }

  /// Pede a biometria, mostrando [reason] no diálogo do sistema.
  ///
  /// Só aceita biometria (sem PIN ou padrão do telemóvel): é essa a opção que
  /// o utilizador liga no perfil.
  Future<BiometricResult> authenticate(String reason) async {
    if (_isAuthenticating) return BiometricResult.inProgress;
    _isAuthenticating = true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Confirmar identidade',
            signInHint: 'Usa a impressão digital ou o rosto',
            cancelButton: 'Cancelar',
          ),
        ],
      );
      return ok ? BiometricResult.success : BiometricResult.failed;
    } on LocalAuthException catch (e) {
      print('BiometricService Erro (authenticate): $e');
      return biometricResultForCode(e.code);
    } on MissingPluginException {
      return BiometricResult.noHardware;
    } on PlatformException catch (e) {
      print('BiometricService Erro (authenticate): $e');
      return BiometricResult.error;
    } finally {
      _isAuthenticating = false;
    }
  }
}
