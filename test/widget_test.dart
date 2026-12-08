import 'package:flutter_test/flutter_test.dart';
import 'package:movie_tracker_app/models/movie.dart';

void main() {
  group('Movie', () {
    test('fromFirestore lê todos os campos do documento', () {
      final movie = Movie.fromFirestore({
        'title': 'Inception',
        'director': 'Christopher Nolan',
        'genre': 'Ficção Científica',
        'duration': 148,
        'status': 'Visto',
        'rating': 4.5,
        'notes': 'Rever',
      }, 'abc123');

      expect(movie.id, 'abc123');
      expect(movie.title, 'Inception');
      expect(movie.director, 'Christopher Nolan');
      expect(movie.genre, 'Ficção Científica');
      expect(movie.duration, 148);
      expect(movie.status, 'Visto');
      expect(movie.rating, 4.5);
      expect(movie.notes, 'Rever');
    });

    test('fromFirestore usa valores por omissão e converte números', () {
      final movie = Movie.fromFirestore({'rating': 4, 'duration': 90.0}, 'x');

      expect(movie.title, '');
      expect(movie.director, '');
      expect(movie.genre, '');
      expect(movie.status, 'Quero ver');
      expect(movie.notes, '');
      expect(movie.rating, 4.0);
      expect(movie.rating, isA<double>());
      expect(movie.duration, 90);
      expect(movie.duration, isA<int>());
    });

    test('toFirestore devolve os campos sem o id e faz ida e volta', () {
      final movie = Movie(
        id: 'id-1',
        title: 'Parasitas',
        director: 'Bong Joon-ho',
        genre: 'Thriller',
        duration: 132,
        status: 'A ver',
        rating: 5.0,
        notes: '',
      );

      final data = movie.toFirestore();

      expect(data, {
        'title': 'Parasitas',
        'director': 'Bong Joon-ho',
        'genre': 'Thriller',
        'duration': 132,
        'status': 'A ver',
        'rating': 5.0,
        'notes': '',
      });
      expect(data.containsKey('id'), isFalse);

      final copy = Movie.fromFirestore(data, movie.id);
      expect(copy.toFirestore(), data);
      expect(copy.id, 'id-1');
    });
  });
}
