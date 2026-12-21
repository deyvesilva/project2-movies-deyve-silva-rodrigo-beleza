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

/// Tempo máximo à espera da resposta da API ZenQuotes (`/api/random` e
/// `/api/today`).
const Duration quoteRequestTimeout = Duration(seconds: 6);

/// Tempo máximo à espera do lote de 50 citações (`/api/quotes`). A resposta
/// é maior e, nos testes, chegou a demorar cerca de 20 segundos.
const Duration quoteBatchRequestTimeout = Duration(seconds: 30);

// API ZenQuotes

/// Máximo de pedidos à ZenQuotes em cada [quoteApiWindow] (o limite da API
/// gratuita é de 5 pedidos por 30 segundos por IP).
const int quoteApiMaxRequests = 5;

/// Janela do limite de pedidos à ZenQuotes.
const Duration quoteApiWindow = Duration(seconds: 30);

/// Durante quanto tempo o lote de citações guardado na cache é válido.
const Duration quoteBatchMaxAge = Duration(hours: 24);

// Autenticação

/// Comprimento mínimo da password (o mínimo exigido pelo Firebase Auth).
const int minPasswordLength = 6;

// Firestore

/// Número máximo de filmes pedidos de cada vez na lista do ecrã principal.
const int moviesQueryLimit = 50;

/// Número máximo de operações num batch write do Firestore.
const int firestoreBatchLimit = 500;

// Bloqueio com biometria

/// Tempo em segundo plano a partir do qual a app volta a pedir a biometria
/// (só conta se for mais do que este valor).
const Duration appLockTimeout = Duration(seconds: 30);

// Posters (Firebase Storage)

/// Lado maior do poster depois de comprimido, em píxeis.
const int posterMaxDimension = 1024;

/// Qualidade JPEG do poster comprimido (0 a 100).
const int posterJpegQuality = 80;

/// Lado maior pedido ao `image_picker`. O Android reduz a foto logo ao
/// escolher (e converte formatos como HEIC para JPEG), para a compressão
/// final ([posterMaxDimension]) ser mais rápida.
const double posterPickMaxDimension = 2048;

/// Tempo máximo para confirmar que há ligação ao Storage antes do upload.
const Duration storageConnectionCheckTimeout = Duration(seconds: 5);

/// Durante quanto tempo o Storage volta a tentar um upload ou outra operação
/// sem rede antes de desistir (por omissão são 10 minutos e 2 minutos).
const Duration storageRetryTime = Duration(seconds: 30);
