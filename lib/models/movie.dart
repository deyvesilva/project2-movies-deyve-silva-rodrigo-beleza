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

  /// Link de download do poster no Firebase Storage (`null` sem poster).
  final String? posterUrl;

  /// Caminho do poster no Storage (`users/{uid}/posters/...`), usado para o
  /// apagar. `null` sem poster.
  final String? posterPath;

  Movie({
    required this.id,
    required this.title,
    required this.director,
    required this.genre,
    required this.duration,
    required this.status,
    required this.rating,
    this.notes = '',
    this.posterUrl,
    this.posterPath,
  });

  /// `true` se o filme tem poster (link e caminho).
  bool get hasPoster => posterUrl != null && posterPath != null;

  // Converter de Firestore para o formato Dart (Read)
  //
  // Os filmes antigos não têm posterUrl nem posterPath: ficam sem poster.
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
      posterUrl: _nonEmptyString(data['posterUrl']),
      posterPath: _nonEmptyString(data['posterPath']),
    );
  }

  /// [value] se for um texto não vazio; caso contrário `null`.
  static String? _nonEmptyString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  // Converter do formato Dart para guardar no Firestore (Create/Update)
  //
  // Sem poster, os campos posterUrl e posterPath não são escritos (igual aos
  // filmes antigos). Para os apagar numa edição, ver
  // FirestoreService.updateMovie.
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'director': director,
      'genre': genre,
      'duration': duration,
      'status': status,
      'rating': rating,
      'notes': notes,
      if (posterUrl != null) 'posterUrl': posterUrl,
      if (posterPath != null) 'posterPath': posterPath,
    };
  }

  /// Cópia com outro [id] e/ou outro poster. Com [removePoster], a cópia
  /// fica sem poster.
  Movie copyWith({
    String? id,
    String? posterUrl,
    String? posterPath,
    bool removePoster = false,
  }) {
    return Movie(
      id: id ?? this.id,
      title: title,
      director: director,
      genre: genre,
      duration: duration,
      status: status,
      rating: rating,
      notes: notes,
      posterUrl: removePoster ? null : posterUrl ?? this.posterUrl,
      posterPath: removePoster ? null : posterPath ?? this.posterPath,
    );
  }
}
