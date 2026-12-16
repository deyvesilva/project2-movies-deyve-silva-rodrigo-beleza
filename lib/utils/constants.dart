/// Valores fixos usados em vários pontos da app.
library;

// Géneros

/// Géneros disponíveis no formulário, pela ordem em que aparecem.
const List<String> movieGenres = [
  'Ação',
  'Animação',
  'Comédia',
  'Documentário',
  'Drama',
  'Fantasia',
  'Ficção Científica',
  'Mistério',
  'Romance',
  'Terror',
  'Thriller',
  'Outro',
];

/// Género pré-selecionado ao adicionar um filme.
const String defaultMovieGenre = 'Ação';

// Estados de visualização

const String statusWantToWatch = 'Quero ver';
const String statusWatching = 'A ver';
const String statusWatched = 'Visto';

/// Estados disponíveis no formulário, pela ordem em que aparecem.
const List<String> movieStatuses = [
  statusWantToWatch,
  statusWatching,
  statusWatched,
];

// Tempos limite

/// Tempo máximo à espera da confirmação do servidor numa escrita no Firestore.
const Duration firestoreWriteTimeout = Duration(seconds: 8);

/// Tempo máximo à espera da resposta da API ZenQuotes.
const Duration quoteRequestTimeout = Duration(seconds: 6);

// Autenticação

/// Comprimento mínimo da password (o mínimo exigido pelo Firebase Auth).
const int minPasswordLength = 6;

// Firestore

/// Número máximo de filmes pedidos de cada vez na lista do ecrã principal.
const int moviesQueryLimit = 50;

/// Número máximo de operações num batch write do Firestore.
const int firestoreBatchLimit = 500;
