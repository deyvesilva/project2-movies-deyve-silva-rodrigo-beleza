/// Validações dos campos do formulário de filmes.
library;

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
