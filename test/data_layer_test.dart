import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_tracker_app/models/movie.dart';
import 'package:movie_tracker_app/providers/data_provider.dart';
import 'package:movie_tracker_app/services/firestore_service.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';

FirebaseException _firestoreError(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  group('chunk', () {
    test('divide em grupos com o tamanho máximo', () {
      expect(chunk([1, 2, 3, 4, 5], 2), [
        [1, 2],
        [3, 4],
        [5],
      ]);
    });

    test('lista vazia não gera grupos (nenhum batch)', () {
      expect(chunk(<int>[], 500), isEmpty);
    });

    test('500 elementos cabem num só batch, 501 precisam de dois', () {
      expect(chunk(List.filled(500, 0), 500), hasLength(1));
      expect(chunk(List.filled(501, 0), 500).map((g) => g.length), [500, 1]);
    });
  });

  group('friendlyErrorMessage (Firestore)', () {
    test('permission-denied', () {
      expect(
        friendlyErrorMessage(_firestoreError('permission-denied'), 'x'),
        'Não tens permissão para x.',
      );
    });

    test('failed-precondition (índice em falta) não mostra texto técnico', () {
      final message = friendlyErrorMessage(
        _firestoreError('failed-precondition'),
        'carregar os filmes',
      );
      expect(message, startsWith('Não foi possível carregar os filmes'));
      expect(message, isNot(contains('index')));
    });

    test('aborted e unauthenticated', () {
      expect(
        friendlyErrorMessage(_firestoreError('aborted'), 'apagar o filme'),
        contains('os dados mudaram'),
      );
      expect(
        friendlyErrorMessage(_firestoreError('unauthenticated'), 'guardar'),
        'A sessão terminou. Volta a entrar para guardar.',
      );
    });
  });

  group('DataProvider sem sessão iniciada', () {
    late DataProvider provider;

    setUp(() {
      provider = DataProvider(authStateChanges: const Stream<User?>.empty());
    });

    tearDown(() => provider.dispose());

    test('não tem streams nem uid', () {
      expect(provider.uid, isNull);
      expect(provider.moviesStream, isNull);
      expect(provider.movieCountStream, isNull);
    });

    test('escritas falham com uma mensagem clara', () async {
      final movie = Movie(
        id: '',
        title: 'Inception',
        director: 'Christopher Nolan',
        genre: 'Ação',
        duration: 148,
        status: 'Visto',
        rating: 4.5,
      );
      final save = await provider.saveMovie(movie);
      expect(save.result, OperationResult.failure);
      expect(save.movie, isNull);
      expect(provider.errorMessage, 'Inicia sessão para adicionar o filme.');

      // Com um poster novo também falha antes de tentar o upload.
      final withPoster = await provider.saveMovie(
        movie.copyWith(id: 'abc'),
        poster: PosterEdit.replace(Uint8List.fromList([1, 2, 3])),
      );
      expect(withPoster.result, OperationResult.failure);
      expect(withPoster.posterError, isNull);
      expect(provider.isUploadingPoster, isFalse);
      expect(provider.errorMessage, 'Inicia sessão para atualizar o filme.');

      final deleted = await provider.deleteMovie(movie.copyWith(id: 'abc'));
      expect(deleted, OperationResult.failure);

      final (markResult, count) = await provider.markAllAsWatched();
      expect(markResult, OperationResult.failure);
      expect(count, 0);
    });

    test('o filtro começa em Todos e pode ser alterado', () {
      expect(provider.statusFilter, isNull);
      provider.setStatusFilter('Visto');
      expect(provider.statusFilter, 'Visto');
      provider.setStatusFilter(null);
      expect(provider.statusFilter, isNull);
    });
  });
}
