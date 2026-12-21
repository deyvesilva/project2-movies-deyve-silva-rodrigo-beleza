import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignInException, GoogleSignInExceptionCode;

import '../services/api_service.dart' show QuoteApiErrorType, QuoteApiException;
import '../services/biometric_service.dart';
import '../services/poster_picker_service.dart' show PosterPickError;
import '../services/storage_service.dart' show PosterUploadError;
import 'constants.dart';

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
      case 'failed-precondition':
        // Normalmente falta um índice composto (ver firestore.indexes.json).
        return 'Não foi possível $acao: a base de dados ainda não está '
            'preparada para esta consulta. Tenta mais tarde.';
      case 'aborted':
        return 'Não foi possível $acao porque os dados mudaram entretanto. '
            'Tenta novamente.';
      case 'unauthenticated':
        return 'A sessão terminou. Volta a entrar para $acao.';
      case 'resource-exhausted':
        return 'Foi atingido o limite de utilização do serviço. '
            'Tenta mais tarde.';
    }
  }
  return 'Não foi possível $acao. Tenta novamente.';
}

/// `true` se o erro corresponde ao utilizador ter cancelado o login Google.
bool isAuthCancellation(Object error) {
  return error is GoogleSignInException &&
      error.code == GoogleSignInExceptionCode.canceled;
}

/// Converte um erro de autenticação (Firebase Auth ou Google Sign-In) numa
/// mensagem em português, sem detalhes técnicos.
String authErrorMessage(Object error) {
  if (error is GoogleSignInException) {
    return googleSignInErrorMessage(error.code);
  }
  if (error is FirebaseAuthException) {
    return authErrorMessageForCode(error.code);
  }
  return 'Não foi possível concluir o pedido. Tenta novamente.';
}

/// Mensagem para um código de erro do Firebase Auth.
String authErrorMessageForCode(String code) {
  switch (code) {
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'Email ou password incorretos.';
    case 'invalid-email':
      return 'O email não é válido.';
    case 'email-already-in-use':
      return 'Já existe uma conta com este email. '
          'Entra com ele ou recupera a password.';
    case 'weak-password':
      return 'A password é demasiado fraca. '
          'Usa pelo menos $minPasswordLength caracteres.';
    case 'network-request-failed':
      return 'Sem ligação à Internet. Verifica a rede e tenta novamente.';
    case 'too-many-requests':
      return 'Demasiadas tentativas. Espera um pouco e tenta novamente.';
    case 'user-disabled':
      return 'Esta conta foi desativada.';
    case 'operation-not-allowed':
      return 'Este método de início de sessão não está ativo.';
    case 'account-exists-with-different-credential':
      return 'Já existe uma conta com este email, criada com outro método '
          'de início de sessão.';
    case 'requires-recent-login':
      return 'Por segurança, termina a sessão e volta a entrar.';
  }
  return 'Não foi possível concluir o pedido. Tenta novamente.';
}

/// Mensagem para um código de erro do Google Sign-In.
String googleSignInErrorMessage(GoogleSignInExceptionCode code) {
  switch (code) {
    case GoogleSignInExceptionCode.canceled:
      return 'Início de sessão com Google cancelado.';
    case GoogleSignInExceptionCode.interrupted:
      return 'O início de sessão com Google foi interrompido. '
          'Tenta novamente.';
    case GoogleSignInExceptionCode.clientConfigurationError:
    case GoogleSignInExceptionCode.providerConfigurationError:
      return 'O início de sessão com Google não está bem configurado '
          'nesta app.';
    case GoogleSignInExceptionCode.uiUnavailable:
      return 'Não foi possível abrir a janela do Google. Tenta novamente.';
    default:
      return 'Não foi possível entrar com o Google. '
          'Verifica a ligação à Internet e tenta novamente.';
  }
}

/// Mensagem para um erro da API de citações (ZenQuotes).
String quoteErrorMessage(Object error) {
  if (error is QuoteApiException) {
    switch (error.type) {
      case QuoteApiErrorType.noConnection:
        return 'Sem ligação à Internet.';
      case QuoteApiErrorType.timeout:
        return 'O serviço de citações demorou demasiado a responder.';
      case QuoteApiErrorType.rateLimited:
        return 'Foram pedidas demasiadas citações em pouco tempo. '
            'Espera meio minuto.';
      case QuoteApiErrorType.server:
        return 'O serviço de citações está indisponível de momento.';
      case QuoteApiErrorType.invalidResponse:
        return 'O serviço de citações devolveu uma resposta inválida.';
    }
  }
  return 'Não foi possível obter uma citação.';
}

/// Explica porque é que a biometria não se pode usar (texto do interruptor
/// no perfil). Para [BiometricAvailability.available] descreve a opção.
String biometricAvailabilityMessage(BiometricAvailability availability) {
  switch (availability) {
    case BiometricAvailability.available:
      return 'Pede a impressão digital ou o rosto ao abrir a app e ao voltar '
          'a ela depois de mais de ${appLockTimeout.inSeconds} segundos.';
    case BiometricAvailability.noHardware:
      return 'Este dispositivo não tem sensor biométrico.';
    case BiometricAvailability.notEnrolled:
      return 'Não tens nenhuma impressão digital ou rosto registado. '
          'Regista um nas definições do telemóvel para usar esta opção.';
    case BiometricAvailability.unavailable:
      return 'A biometria não está disponível de momento.';
  }
}

/// Mensagem para o resultado de um pedido de biometria que não teve sucesso.
String biometricResultMessage(BiometricResult result) {
  switch (result) {
    case BiometricResult.success:
      return 'Identidade confirmada.';
    case BiometricResult.failed:
      return 'A biometria não foi reconhecida. Tenta novamente.';
    case BiometricResult.cancelled:
      return 'A autenticação foi cancelada.';
    case BiometricResult.lockedOut:
      return 'Demasiadas tentativas falhadas. Espera uns segundos e tenta '
          'novamente.';
    case BiometricResult.lockedOutPermanently:
      return 'A biometria está bloqueada por tentativas a mais. Bloqueia e '
          'desbloqueia o telemóvel com o PIN, padrão ou password e tenta '
          'novamente.';
    case BiometricResult.noHardware:
      return 'Este dispositivo não tem sensor biométrico disponível.';
    case BiometricResult.notEnrolled:
      return 'Não tens nenhuma impressão digital ou rosto registado nas '
          'definições do telemóvel.';
    case BiometricResult.inProgress:
      return 'Já está a decorrer uma autenticação.';
    case BiometricResult.error:
      return 'Não foi possível usar a biometria. Tenta novamente.';
  }
}

/// Mensagem quando não foi possível obter o poster da câmara ou da galeria.
String posterPickErrorMessage(PosterPickError error) {
  switch (error) {
    case PosterPickError.cancelled:
      return 'Nenhuma imagem escolhida.';
    case PosterPickError.cameraUnavailable:
      return 'Este dispositivo não tem uma câmara disponível. Escolhe uma '
          'imagem da galeria.';
    case PosterPickError.cameraPermissionDenied:
      return 'Sem permissão para usar a câmara. Autoriza a câmara nas '
          'definições do telemóvel (Apps → movie_tracker_app → Permissões) '
          'ou escolhe uma imagem da galeria.';
    case PosterPickError.galleryPermissionDenied:
      return 'Sem permissão para ver as fotos. Autoriza o acesso às fotos nas '
          'definições do telemóvel.';
    case PosterPickError.invalidImage:
      return 'Não foi possível abrir esta imagem. Experimenta outra foto '
          '(JPEG, PNG ou WebP).';
    case PosterPickError.alreadyActive:
      return 'A câmara ou a galeria já estão abertas.';
    case PosterPickError.unknown:
      return 'Não foi possível obter a imagem. Tenta novamente.';
  }
}

/// Mensagem quando o upload do poster para o Storage falhou.
String posterUploadErrorMessage(PosterUploadError error) {
  switch (error) {
    case PosterUploadError.noConnection:
      return 'Sem ligação à Internet: o poster só pode ser enviado com rede.';
    case PosterUploadError.unauthorized:
      return 'O servidor recusou o poster. Volta a entrar na conta e tenta '
          'novamente.';
    case PosterUploadError.quotaExceeded:
      return 'Não há espaço disponível para guardar o poster.';
    case PosterUploadError.canceled:
      return 'O envio do poster foi cancelado.';
    case PosterUploadError.unknown:
      return 'Não foi possível enviar o poster. Tenta novamente.';
  }
}
