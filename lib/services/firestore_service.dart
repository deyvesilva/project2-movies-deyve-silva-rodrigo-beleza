import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/movie.dart';

class FirestoreService {
  // Referência à coleção 'movies' no Firestore
  final CollectionReference _moviesCollection = FirebaseFirestore.instance
      .collection('movies');

  // TODO: done!! - READ: Retorna uma Stream ordenada pelo rating (crescente ou decrescente)
  Stream<List<Movie>> getMoviesStream({bool descending = true}) {
    return _moviesCollection
        .orderBy('rating', descending: descending)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return Movie.fromFirestore(
              doc.data() as Map<String, dynamic>,
              doc.id,
            );
          }).toList();
        });
  }

  // CREATE: Adiciona um novo filme
  Future<void> addMovie(Movie movie) async {
    await _moviesCollection.add(movie.toFirestore());
  }

  // UPDATE: Atualiza um filme existente
  Future<void> updateMovie(Movie movie) async {
    await _moviesCollection.doc(movie.id).update(movie.toFirestore());
  }

  // DELETE: Apaga um filme pelo ID
  Future<void> deleteMovie(String id) async {
    await _moviesCollection.doc(id).delete();
  }
}
