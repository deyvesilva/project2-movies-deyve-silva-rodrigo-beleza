/// Limite de pedidos no cliente: no máximo [maxRequests] pedidos em cada
/// janela de [window] (janela deslizante).
///
/// O relógio é injetável ([clock]) para os testes poderem avançar o tempo
/// sem esperar.
class RateLimiter {
  RateLimiter({
    required this.maxRequests,
    required this.window,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxRequests;
  final Duration window;
  final DateTime Function() _clock;

  /// Momentos em que foram feitos os pedidos ainda dentro da janela.
  final List<DateTime> _sent = [];

  /// Até quando os pedidos estão bloqueados por o servidor ter respondido
  /// com o limite de pedidos (ver [blockFor]).
  DateTime? _blockedUntil;

  void _forgetOld(DateTime now) {
    _sent.removeWhere((time) => now.difference(time) >= window);
  }

  /// Regista um pedido e devolve `true` se ainda houver vaga na janela;
  /// devolve `false` (sem registar nada) se o limite já foi atingido.
  bool tryAcquire() {
    final now = _clock();
    final blockedUntil = _blockedUntil;
    if (blockedUntil != null && now.isBefore(blockedUntil)) return false;
    _forgetOld(now);
    if (_sent.length >= maxRequests) return false;
    _sent.add(now);
    return true;
  }

  /// Quanto falta para haver uma vaga (`Duration.zero` se já houver).
  Duration get timeUntilNextSlot {
    final now = _clock();
    _forgetOld(now);
    var wait = Duration.zero;
    if (_sent.length >= maxRequests) {
      wait = _sent.first.add(window).difference(now);
    }
    final blockedUntil = _blockedUntil;
    if (blockedUntil != null && blockedUntil.isAfter(now)) {
      final blockWait = blockedUntil.difference(now);
      if (blockWait > wait) wait = blockWait;
    }
    return wait;
  }

  /// Bloqueia novos pedidos durante [duration]. Usado quando o servidor
  /// responde com o limite de pedidos mesmo com vagas do nosso lado (por
  /// exemplo, outros pedidos feitos a partir do mesmo IP).
  void blockFor(Duration duration) {
    _blockedUntil = _clock().add(duration);
  }
}
