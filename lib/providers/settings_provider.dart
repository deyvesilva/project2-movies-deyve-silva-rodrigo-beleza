import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Definições da app guardadas no dispositivo (`shared_preferences`).
///
/// Por agora só tem o bloqueio com biometria. Para acrescentar uma definição:
/// 1. uma chave em [SettingsProvider] (prefixo `settings.`);
/// 2. um campo, com o valor por omissão, e o respetivo getter;
/// 3. a leitura em [load];
/// 4. um setter que chama [_saveBool] (ou um equivalente para outro tipo).
///
/// As definições são do dispositivo, não da conta: não vão para o Firestore.
class SettingsProvider with ChangeNotifier {
  SettingsProvider({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const String biometricLockKey = 'settings.biometric_lock';

  final Future<SharedPreferences> Function() _preferences;

  bool _isLoaded = false;
  bool _biometricLockEnabled = false;

  /// `true` depois de [load] terminar (com ou sem sucesso). Até lá, os
  /// valores são os de omissão.
  bool get isLoaded => _isLoaded;

  /// Pedir a biometria ao abrir a app e ao voltar depois de algum tempo em
  /// segundo plano.
  bool get biometricLockEnabled => _biometricLockEnabled;

  /// Lê as definições guardadas. Se a leitura falhar, ficam os valores por
  /// omissão (bloqueio desligado), para a app nunca ficar presa no arranque.
  Future<void> load() async {
    try {
      final prefs = await _preferences();
      _biometricLockEnabled = prefs.getBool(biometricLockKey) ?? false;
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
    await _saveBool(biometricLockKey, value);
  }

  /// Guarda o valor. Se falhar, o valor fica só em memória até a app fechar.
  Future<void> _saveBool(String key, bool value) async {
    try {
      await (await _preferences()).setBool(key, value);
    } catch (e) {
      print('SettingsProvider Erro (guardar $key): $e');
    }
  }
}
