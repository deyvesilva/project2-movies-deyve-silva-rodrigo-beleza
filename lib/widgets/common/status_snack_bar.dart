import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Mostra SnackBars de sucesso, aviso e erro com as cores do tema atual
/// (fundo e texto com contraste nos temas claro e escuro).
///
/// Cria-se com [StatusSnackBars.of] antes de um `await`, tal como o
/// `ScaffoldMessenger`: o ecrã pode ser fechado entretanto, e a SnackBar
/// continua a aparecer no ecrã que ficar visível.
class StatusSnackBars {
  StatusSnackBars.of(BuildContext context)
    : _messenger = ScaffoldMessenger.of(context),
      _scheme = Theme.of(context).colorScheme,
      _status = StatusColors.of(context);

  final ScaffoldMessengerState _messenger;
  final ColorScheme _scheme;
  final StatusColors _status;

  static const Duration _defaultDuration = Duration(seconds: 4);

  /// Mensagem neutra, com as cores por omissão das SnackBars.
  void info(String message, {Duration duration = _defaultDuration}) {
    _messenger.showSnackBar(
      SnackBar(content: Text(message), duration: duration),
    );
  }

  void success(String message, {Duration duration = _defaultDuration}) =>
      _show(message, _status.success, _status.onSuccess, duration);

  void warning(String message, {Duration duration = _defaultDuration}) =>
      _show(message, _status.warning, _status.onWarning, duration);

  void error(String message, {Duration duration = _defaultDuration}) =>
      _show(message, _scheme.error, _scheme.onError, duration);

  void _show(
    String message,
    Color background,
    Color foreground,
    Duration duration,
  ) {
    _messenger.showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: foreground)),
        backgroundColor: background,
        duration: duration,
      ),
    );
  }
}
