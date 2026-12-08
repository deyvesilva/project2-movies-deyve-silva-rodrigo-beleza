import 'package:firebase_core/firebase_core.dart';

/// Converte um erro (normalmente uma [FirebaseException]) numa mensagem
/// compreensível para o utilizador, sem detalhes técnicos.
///
/// [acao] descreve o que se estava a tentar fazer, por exemplo
/// "guardar o filme" ou "carregar os filmes".
String friendlyErrorMessage(Object error, String acao) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'Não tens permissão para $acao.';
      case 'unavailable':
        return 'O serviço está indisponível de momento. '
            'Verifica a ligação à Internet e tenta novamente.';
      case 'not-found':
        return 'Não foi possível $acao: o filme já não existe.';
      case 'deadline-exceeded':
        return 'O servidor demorou demasiado a responder. Tenta novamente.';
      case 'resource-exhausted':
        return 'Foi atingido o limite de utilização do serviço. '
            'Tenta mais tarde.';
    }
  }
  return 'Não foi possível $acao. Tenta novamente.';
}
