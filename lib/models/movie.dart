import '../utils/constants.dart';

class Movie {
  final String id;
  final String title;
  final String director;
  final String genre;
  final int duration; // em minutos
  final String status; // ex: "Quero ver", "A ver", "Visto"
  final double rating; // 0.0 a 5.0
  final String notes;

  Movie({
    required this.id,
    required this.title,
    required this.director,
    required this.genre,
    required this.duration,
    required this.status,
    required this.rating,
    this.notes = '',
  });

  // Converter de Firestore para o formato Dart (Read)
  factory Movie.fromFirestore(Map<String, dynamic> data, String documentId) {
    return Movie(
      id: documentId,
      title: data['title'] ?? '',
      director: data['director'] ?? '',
      genre: data['genre'] ?? '',
      duration: data['duration']?.toInt() ?? 0,
      status: data['status'] ?? statusWantToWatch,
      rating: (data['rating'] ?? 0.0).toDouble(),
      notes: data['notes'] ?? '',
    );
  }

  // Converter do formato Dart para guardar no Firestore (Create/Update)
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'director': director,
      'genre': genre,
      'duration': duration,
      'status': status,
      'rating': rating,
      'notes': notes,
    };
  }
}
