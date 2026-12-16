import 'package:flutter/material.dart';
// O firebase_auth também exporta uma classe AuthProvider: só se importa
// o tipo User para não haver conflito com a classe deste ficheiro.
import 'package:firebase_auth/firebase_auth.dart' show User;

import '../services/auth_service.dart';
import '../utils/error_messages.dart';

/// Resultado de uma tentativa de autenticação.
enum AuthResult {
  success,

  /// O utilizador cancelou (por exemplo, fechou a escolha de conta Google).
  cancelled,

  /// Falhou (ver [AuthProvider.errorMessage]).
  failure,
}

/// Estado da sessão: utilizador atual, operações de login/registo e erros.
class AuthProvider with ChangeNotifier {
  final AuthService _service = AuthService();

  bool _isLoading = false;
  String _errorMessage = '';
  bool _verificationEmailSent = false;

  // Guardado para que o StreamBuilder do main.dart não abra um novo
  // listener a cada reconstrução.
  late final Stream<User?> authStateChanges = _service.authStateChanges();

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;

  /// Indica se o último registo conseguiu enviar o email de verificação.
  bool get verificationEmailSent => _verificationEmailSent;

  User? get user => _service.currentUser;

  /// Nome legível do fornecedor de login do utilizador atual.
  String get providerLabel {
    final current = user;
    if (current == null) return 'Desconhecido';
    switch (AuthService.providerIdOf(current)) {
      case 'google.com':
        return 'Google';
      case 'password':
        return 'Email e password';
    }
    return 'Desconhecido';
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<AuthResult> _run(String label, Future<void> Function() action) async {
    _errorMessage = '';
    _setLoading(true);
    try {
      print('AuthProvider: $label...');
      await action();
      print('AuthProvider: $label concluído.');
      return AuthResult.success;
    } catch (e) {
      print('AuthProvider Erro ($label): $e');
      _errorMessage = authErrorMessage(e);
      return isAuthCancellation(e) ? AuthResult.cancelled : AuthResult.failure;
    } finally {
      _setLoading(false);
    }
  }

  Future<AuthResult> signInWithEmail(String email, String password) {
    return _run(
      'signInWithEmail',
      () => _service.signInWithEmail(email, password),
    );
  }

  Future<AuthResult> register(String email, String password) {
    return _run('register', () async {
      _verificationEmailSent = await _service.register(email, password);
    });
  }

  Future<AuthResult> signInWithGoogle() {
    return _run('signInWithGoogle', _service.signInWithGoogle);
  }

  Future<AuthResult> sendPasswordResetEmail(String email) {
    return _run(
      'sendPasswordResetEmail',
      () => _service.sendPasswordResetEmail(email),
    );
  }

  /// Volta a ler os dados do utilizador. Se falhar (por exemplo, sem rede)
  /// mantém os dados que já tinha, sem mostrar erro.
  Future<void> reloadUser() async {
    try {
      await _service.reloadUser();
      notifyListeners();
    } catch (e) {
      print('AuthProvider Erro (reloadUser): $e');
    }
  }

  Future<AuthResult> signOut() {
    return _run('signOut', _service.signOut);
  }
}
