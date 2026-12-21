import 'package:flutter/material.dart';

/// Cor semente dos dois temas.
const Color appSeedColor = Colors.indigo;

/// Cores de estado que o [ColorScheme] não tem (o erro usa
/// `colorScheme.error`). Cada cor serve de fundo (com a cor `on...` por
/// cima) e também de texto ou ícone sobre o fundo da app.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
  });

  /// Tons escuros, para o tema claro.
  static final light = StatusColors(
    success: Colors.green.shade800,
    onSuccess: Colors.white,
    warning: Colors.deepOrange.shade900,
    onWarning: Colors.white,
  );

  /// Tons claros, para o tema escuro.
  static final dark = StatusColors(
    success: Colors.green.shade300,
    onSuccess: Colors.black,
    warning: Colors.orange.shade300,
    onWarning: Colors.black,
  );

  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color onWarning;

  /// As cores do tema atual (as do tema claro se o tema não as tiver).
  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>() ?? light;

  @override
  StatusColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? warning,
    Color? onWarning,
  }) {
    return StatusColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
    );
  }

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
    );
  }
}

/// Tema da app para [brightness], gerado a partir de [appSeedColor].
///
/// - Barra superior: índigo com texto branco no tema claro; índigo escuro
///   (`primaryContainer`) no tema escuro, para não encandear.
/// - Botão `+`: `primary` com `onPrimary` nos dois temas.
ThemeData buildAppTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: appSeedColor,
    brightness: brightness,
  );
  final isDark = brightness == Brightness.dark;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? scheme.primaryContainer : scheme.primary,
      foregroundColor: isDark ? scheme.onPrimaryContainer : scheme.onPrimary,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
    ),
    extensions: [isDark ? StatusColors.dark : StatusColors.light],
  );
}
