import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/movie.dart';
import '../utils/constants.dart';

/// Acesso aos dados de um utilizador no Firestore.
///
/// Estrutura:
/// - `users/{uid}`: email, fornecedor de login, data de criação e
///   contador de filmes (`movieCount`);
/// - `users/{uid}/movies/{movieId}`: os filmes desse utilizador.
///
/// Cada instância trabalha só com o [uid] que recebe; quando o utilizador
/// muda, o `DataProvider` cria uma nova instância.
class FirestoreService {
  FirestoreService(this.uid, {FirebaseFirestore? firestore})
    : _userDoc = (firestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(uid);

  final String uid;
  final DocumentReference<Map<String, dynamic>> _userDoc;

  FirebaseFirestore get _db => _userDoc.firestore;

  CollectionReference<Map<String, dynamic>> get _movies =>
      _userDoc.collection('movies');

  // Utilizador

  /// Cria `users/{uid}` se ainda não existir, numa transaction.
  ///
  /// A transaction lê o documento antes de escrever: assim `createdAt` só é
  /// gravado da primeira vez e `movieCount` nunca é reposto a zero. O email e
  /// o fornecedor são atualizados em todos os logins. Usa `set` com merge,
  /// por isso não apaga nenhum outro campo.
  Future<void> ensureUserDocument({
    required String? email,
    required String provider,
  }) {
    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(_userDoc);
      final data = <String, dynamic>{'email': email, 'provider': provider};
      if (!snapshot.exists || snapshot.data()?['createdAt'] == null) {
        data['createdAt'] = FieldValue.serverTimestamp();
      }
      if (!snapshot.exists || snapshot.data()?['movieCount'] == null) {
        data['movieCount'] = 0;
      }
      transaction.set(_userDoc, data, SetOptions(merge: true));
    });
  }

  /// Número de filmes guardados (`users/{uid}.movieCount`), em tempo real.
  /// Devolve 0 enquanto o documento não existir.
  Stream<int> movieCountStream() {
    return _userDoc.snapshots().map(
      (snapshot) => (snapshot.data()?['movieCount'] as num?)?.toInt() ?? 0,
    );
  }

  // Filmes

  /// Filmes do utilizador ordenados pela avaliação, no máximo [limit].
  ///
  /// Com [status] só devolve os filmes nesse estado. `where` no `status` com
  /// `orderBy` no `rating` precisa de um índice composto
  /// (ver `firestore.indexes.json`).
  Stream<List<Movie>> getMoviesStream({
    bool descending = true,
    String? status,
    int limit = moviesQueryLimit,
  }) {
    Query<Map<String, dynamic>> query = _movies;
    if (status != null) {
      query = query.where('status', isEqualTo: status);
    }
    return query
        .orderBy('rating', descending: descending)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Movie.fromFirestore(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Gera o ID de um filme novo, sem gravar nada (funciona sem rede). Assim
  /// o poster pode ser enviado para o Storage antes de o filme existir.
  String newMovieId() => _movies.doc().id;

  /// Adiciona o filme com o ID [Movie.id] (de [newMovieId]) e soma 1 ao
  /// contador, no mesmo batch: ou ficam as duas escritas ou nenhuma.
  /// Funciona sem rede (fica pendente no dispositivo).
  Future<void> addMovie(Movie movie) {
    if (movie.id.isEmpty) {
      throw ArgumentError('O filme precisa de um ID (newMovieId).');
    }
    final batch = _db.batch()
      ..set(_movies.doc(movie.id), movie.toFirestore())
      ..set(_userDoc, {
        'movieCount': FieldValue.increment(1),
      }, SetOptions(merge: true));
    return batch.commit();
  }

  /// Atualiza o filme. Sem poster, apaga os campos `posterUrl` e
  /// `posterPath` (se o filme os tinha).
  Future<void> updateMovie(Movie movie) {
    return _movies.doc(movie.id).update(movieUpdateData(movie));
  }

  /// Apaga o filme e subtrai 1 ao contador, no mesmo batch.
  Future<void> deleteMovie(String id) {
    final batch = _db.batch()
      ..delete(_movies.doc(id))
      ..set(_userDoc, {
        'movieCount': FieldValue.increment(-1),
      }, SetOptions(merge: true));
    return batch.commit();
  }

  /// Ids dos filmes que ainda não estão no estado "Visto".
  ///
  /// Tenta o servidor; se não responder a tempo, usa a cache local, para que
  /// a ação também funcione sem rede.
  Future<List<String>> _unwatchedMovieIds() async {
    final query = _movies.where('status', isNotEqualTo: statusWatched);
    QuerySnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await query.get().timeout(firestoreWriteTimeout);
    } on TimeoutException {
      snapshot = await query.get(const GetOptions(source: Source.cache));
    }
    return snapshot.docs.map((doc) => doc.id).toList();
  }

  /// Marca como "Visto" todos os filmes do utilizador com batch writes.
  ///
  /// Devolve o número de filmes alterados e o Future que termina quando o
  /// servidor confirmar as escritas (cada batch tem no máximo
  /// [firestoreBatchLimit] operações).
  Future<(int, Future<void>)> markAllAsWatched() async {
    final ids = await _unwatchedMovieIds();
    final commits = <Future<void>>[];
    for (final group in chunk(ids, firestoreBatchLimit)) {
      final batch = _db.batch();
      for (final id in group) {
        batch.update(_movies.doc(id), {'status': statusWatched});
      }
      commits.add(batch.commit());
    }
    return (ids.length, Future.wait(commits));
  }
}

/// Dados de uma edição: [Movie.toFirestore] e, sem poster, os campos do
/// poster marcados para apagar (`FieldValue.delete`).
Map<String, dynamic> movieUpdateData(Movie movie) {
  return {
    ...movie.toFirestore(),
    if (movie.posterUrl == null) 'posterUrl': FieldValue.delete(),
    if (movie.posterPath == null) 'posterPath': FieldValue.delete(),
  };
}

/// Divide [items] em listas com no máximo [size] elementos.
List<List<T>> chunk<T>(List<T> items, int size) {
  assert(size > 0);
  return [
    for (var i = 0; i < items.length; i += size)
      items.sublist(i, i + size > items.length ? items.length : i + size),
  ];
}
