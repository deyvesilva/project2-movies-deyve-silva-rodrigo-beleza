import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Definições da app guardadas no dispositivo (`shared_preferences`): tema,
/// ordenação por omissão da lista e bloqueio com biometria.
///
/// Para acrescentar uma definição:
/// 1. uma chave em [SettingsProvider] (prefixo `settings.`);
/// 2. um campo, com o valor por omissão, e o respetivo getter;
/// 3. a leitura em [load] (com [_read], que ignora valores de outro tipo);
/// 4. um setter que chama [_save].
///
/// As definições são do dispositivo, não da conta: não vão para o Firestore.
class SettingsProvider with ChangeNotifier {
  SettingsProvider({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const String biometricLockKey = 'settings.biometric_lock';
  static const String themeModeKey = 'settings.theme_mode';
  static const String defaultSortDescendingKey =
      'settings.default_sort_descending';

  final Future<SharedPreferences> Function() _preferences;

  bool _isLoaded = false;
  bool _biometricLockEnabled = false;
  ThemeMode _themeMode = ThemeMode.system;
  bool _defaultSortDescending = true;

  /// `true` depois de [load] terminar (com ou sem sucesso). Até lá, os
  /// valores são os de omissão.
  bool get isLoaded => _isLoaded;

  /// Pedir a biometria ao abrir a app e ao voltar depois de algum tempo em
  /// segundo plano.
  bool get biometricLockEnabled => _biometricLockEnabled;

  /// Tema da app: o do sistema (por omissão), claro ou escuro.
  ThemeMode get themeMode => _themeMode;

  /// Ordenação com que a lista de filmes começa: avaliação decrescente
  /// (`true`, por omissão) ou crescente.
  bool get defaultSortDescending => _defaultSortDescending;

  /// Lê as definições guardadas. Se a leitura falhar, ficam os valores por
  /// omissão (bloqueio desligado), para a app nunca ficar presa no arranque.
  /// Um valor guardado inválido também volta ao valor por omissão.
  Future<void> load() async {
    try {
      final prefs = await _preferences();
      _biometricLockEnabled = _read<bool>(prefs, biometricLockKey) ?? false;
      _themeMode = themeModeFromName(_read<String>(prefs, themeModeKey));
      _defaultSortDescending =
          _read<bool>(prefs, defaultSortDescendingKey) ?? true;
    } catch (e) {
      print('SettingsProvider Erro (load): $e');
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> setBiometricLockEnabled(bool value) async {
    if (value == _biometricLockEnabled) return;
    _biometricLockEnabled = value;
    notifyListeners();
    await _save(biometricLockKey, value);
  }

  Future<void> setThemeMode(ThemeMode value) async {
    if (value == _themeMode) return;
    _themeMode = value;
    notifyListeners();
    await _save(themeModeKey, value.name);
  }

  Future<void> setDefaultSortDescending(bool value) async {
    if (value == _defaultSortDescending) return;
    _defaultSortDescending = value;
    notifyListeners();
    await _save(defaultSortDescendingKey, value);
  }

  /// Converte o nome guardado (`system`, `light` ou `dark`) num [ThemeMode].
  /// Qualquer outro valor (ou nenhum) dá [ThemeMode.system].
  static ThemeMode themeModeFromName(String? name) {
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return ThemeMode.system;
  }

  /// Lê [key] como [T]. Um valor de outro tipo (por exemplo, guardado por
  /// uma versão antiga da app) conta como não guardado.
  static T? _read<T>(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    if (value == null || value is T) return value as T?;
    print('SettingsProvider: valor inválido em $key ($value), ignorado.');
    return null;
  }

  /// Guarda o valor. Se falhar, o valor fica só em memória até a app fechar.
  Future<void> _save(String key, Object value) async {
    try {
      final prefs = await _preferences();
      switch (value) {
        case bool v:
          await prefs.setBool(key, v);
        case String v:
          await prefs.setString(key, v);
        default:
          throw ArgumentError('Tipo não suportado: ${value.runtimeType}');
      }
    } catch (e) {
      print('SettingsProvider Erro (guardar $key): $e');
    }
  }
}
