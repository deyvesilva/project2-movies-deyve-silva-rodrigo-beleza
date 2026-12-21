import '../utils/constants.dart';

/// Depois de estar em segundo plano desde [since], a app deve voltar a pedir
/// a biometria em [now] se passou mais de [timeout]. Uma diferença negativa
/// (relógio do dispositivo mudado para trás) também bloqueia, por segurança.
bool shouldLockAfterBackground(
  DateTime since,
  DateTime now, {
  Duration timeout = appLockTimeout,
}) {
  final elapsed = now.difference(since);
  return elapsed.isNegative || elapsed > timeout;
}

/// Decide quando a app fica bloqueada. Não depende do hardware nem do
/// Flutter: o `AuthGate` chama estes métodos e mostra o ecrã de bloqueio
/// quando um deles devolve `true`.
///
/// - [checkOnStart]: ao abrir a app (só conta a primeira vez);
/// - [wentToBackground] / [cameToForeground]: ciclo de vida da app;
/// - [unlock]: biometria confirmada;
/// - [reset]: o utilizador mudou (por exemplo, terminou sessão).
class AppLock {
  AppLock({DateTime Function()? clock, this.timeout = appLockTimeout})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Duration timeout;

  bool _locked = false;
  bool _startChecked = false;
  DateTime? _backgroundSince;

  bool get isLocked => _locked;

  /// Ao abrir a app, quando já se sabe se há sessão e se a opção está ligada.
  ///
  /// Só a primeira chamada conta: um login feito depois (no ecrã de login)
  /// não bloqueia, porque o utilizador acabou de se autenticar.
  bool checkOnStart({required bool lockEnabled, required bool signedIn}) {
    if (_startChecked) return false;
    _startChecked = true;
    if (lockEnabled && signedIn) _locked = true;
    return _locked;
  }

  /// A app deixou de estar visível. Com [ignore] (por exemplo, durante o
  /// próprio pedido de biometria) não se conta este tempo.
  void wentToBackground({bool ignore = false}) {
    if (ignore || _backgroundSince != null) return;
    _backgroundSince = _clock();
  }

  /// A app voltou ao primeiro plano. Devolve `true` se acabou de bloquear.
  bool cameToForeground({required bool lockEnabled, required bool signedIn}) {
    final since = _backgroundSince;
    _backgroundSince = null;
    if (_locked || since == null || !lockEnabled || !signedIn) return false;
    if (!shouldLockAfterBackground(since, _clock(), timeout: timeout)) {
      return false;
    }
    _locked = true;
    return true;
  }

  void unlock() => _locked = false;

  /// Esquece o bloqueio e o tempo em segundo plano (não volta a contar o
  /// arranque: isso só acontece uma vez).
  void reset() {
    _locked = false;
    _backgroundSince = null;
  }
}
