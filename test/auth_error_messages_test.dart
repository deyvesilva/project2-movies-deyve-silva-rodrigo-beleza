import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';

void main() {
  group('authErrorMessageForCode', () {
    test('credenciais erradas não revelam se o email existe', () {
      const expected = 'Email ou password incorretos.';
      expect(authErrorMessageForCode('invalid-credential'), expected);
      expect(authErrorMessageForCode('wrong-password'), expected);
      expect(authErrorMessageForCode('user-not-found'), expected);
    });

    test('email já registado', () {
      expect(
        authErrorMessageForCode('email-already-in-use'),
        contains('Já existe uma conta com este email'),
      );
    });

    test('sem rede', () {
      expect(
        authErrorMessageForCode('network-request-failed'),
        contains('Sem ligação à Internet'),
      );
    });

    test('código desconhecido dá mensagem genérica', () {
      expect(
        authErrorMessageForCode('algo-novo'),
        'Não foi possível concluir o pedido. Tenta novamente.',
      );
    });
  });

  group('Google Sign-In', () {
    const cancelled = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
    );
    const unknown = GoogleSignInException(
      code: GoogleSignInExceptionCode.unknownError,
    );

    test('cancelamento é reconhecido e tem mensagem própria', () {
      expect(isAuthCancellation(cancelled), isTrue);
      expect(
        authErrorMessage(cancelled),
        'Início de sessão com Google cancelado.',
      );
    });

    test('outros erros não são cancelamento', () {
      expect(isAuthCancellation(unknown), isFalse);
      expect(isAuthCancellation(Exception('x')), isFalse);
      expect(authErrorMessage(unknown), contains('Verifica a ligação'));
    });
  });

  test('erro que não é de autenticação dá mensagem genérica', () {
    expect(
      authErrorMessage(Exception('x')),
      'Não foi possível concluir o pedido. Tenta novamente.',
    );
  });
}
