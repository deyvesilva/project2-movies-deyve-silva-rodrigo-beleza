/// Validações dos campos dos formulários (filmes e autenticação).
library;

import 'constants.dart';

/// Campo obrigatório: devolve [message] se estiver vazio ou só com espaços.
String? validateRequired(String? value, String message) {
  return value == null || value.trim().isEmpty ? message : null;
}

/// Duração em minutos: opcional, mas se for preenchida tem de ser um
/// número inteiro positivo.
String? validateDuration(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null; // campo opcional
  final minutes = int.tryParse(text);
  if (minutes == null || minutes <= 0) {
    return 'Inteiro positivo';
  }
  return null;
}

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Email obrigatório e com um formato válido (nome@dominio.pt).
String? validateEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Por favor, insere o email';
  if (!_emailPattern.hasMatch(text)) return 'Email inválido';
  return null;
}

/// Password do registo: obrigatória e com pelo menos [minPasswordLength]
/// caracteres.
String? validatePassword(String? value) {
  final text = value ?? '';
  if (text.isEmpty) return 'Por favor, insere a password';
  if (text.length < minPasswordLength) {
    return 'A password tem de ter pelo menos $minPasswordLength caracteres';
  }
  return null;
}

/// Confirmação da password: tem de ser igual a [password].
String? validatePasswordConfirmation(String? value, String password) {
  if (value == null || value.isEmpty) return 'Por favor, confirma a password';
  if (value != password) return 'As passwords não coincidem';
  return null;
}
