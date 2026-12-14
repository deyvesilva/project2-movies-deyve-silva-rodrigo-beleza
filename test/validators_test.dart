import 'package:flutter_test/flutter_test.dart';
import 'package:movie_tracker_app/utils/validators.dart';

void main() {
  group('validateEmail', () {
    test('rejeita vazio e só espaços', () {
      expect(validateEmail(null), isNotNull);
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('   '), isNotNull);
    });

    test('rejeita formatos inválidos', () {
      expect(validateEmail('ana'), 'Email inválido');
      expect(validateEmail('ana@'), 'Email inválido');
      expect(validateEmail('ana@mail'), 'Email inválido');
      expect(validateEmail('ana silva@mail.pt'), 'Email inválido');
    });

    test('aceita emails válidos, ignorando espaços à volta', () {
      expect(validateEmail('ana@mail.pt'), isNull);
      expect(validateEmail('  a.silva+filmes@ulusofona.pt '), isNull);
    });
  });

  group('validatePassword', () {
    test('exige pelo menos 6 caracteres', () {
      expect(validatePassword(''), isNotNull);
      expect(validatePassword('12345'), isNotNull);
      expect(validatePassword('123456'), isNull);
    });
  });

  group('validatePasswordConfirmation', () {
    test('tem de ser preenchida e igual à password', () {
      expect(validatePasswordConfirmation('', 'segredo1'), isNotNull);
      expect(
        validatePasswordConfirmation('segredo2', 'segredo1'),
        'As passwords não coincidem',
      );
      expect(validatePasswordConfirmation('segredo1', 'segredo1'), isNull);
    });
  });

  group('validações do formulário de filmes', () {
    test('validateRequired rejeita só espaços', () {
      expect(validateRequired('  ', 'erro'), 'erro');
      expect(validateRequired('Inception', 'erro'), isNull);
    });

    test('validateDuration é opcional mas exige inteiro positivo', () {
      expect(validateDuration(''), isNull);
      expect(validateDuration('120'), isNull);
      expect(validateDuration('0'), isNotNull);
      expect(validateDuration('-5'), isNotNull);
      expect(validateDuration('1.5'), isNotNull);
    });
  });
}
