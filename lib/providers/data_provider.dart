import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, User;
import 'package:flutter/material.dart';

import '../models/movie.dart';
import 'settings_provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/error_messages.dart';

/// Resultado de uma operação de escrita no Firestore.
enum OperationResult {
  /// O servidor confirmou a alteração.
  success,

  /// Sem resposta do servidor dentro do tempo limite: a alteração ficou
  /// guardada no dispositivo e é sincronizada quando houver ligação.
  pending,

  /// A operação falhou (ver [DataProvider.errorMessage]).
  failure,
}

/// O que fazer ao poster ao guardar um filme.
class PosterEdit {
  /// Fica como está (sem poster, ou com o que já tinha).
  const PosterEdit.keep() : newImage = null, remove = false;

  /// Troca pelo poster [newImage] (JPEG já comprimido).
  const PosterEdit.replace(Uint8List this.newImage) : remove = false;

  /// Tira o poster ao filme.
  const PosterEdit.remove() : newImage = null, remove = true;

  final Uint8List? newImage;
  final bool remove;
}

/// Resultado de [DataProvider.saveMovie].
class SaveMovieResult {
  const SaveMovieResult(this.result, {this.movie, this.posterError});

  final OperationResult result;

  /// O filme guardado (com ID e poster), em caso de sucesso ou pendente.
  final Movie? movie;

  /// O upload do poster falhou e o filme não foi guardado.
  final PosterUploadError? posterError;
}

/// Filmes do utilizador com sessão iniciada.
///
/// Segue o `authStateChanges` do Firebase Auth: quando o utilizador muda
/// (entrar, sair ou trocar de conta) cria um novo [FirestoreService] e novos
/// streams, para que nunca apareçam filmes da sessão anterior.
///
/// Ordenação: começa com a ordenação por omissão do [SettingsProvider] e
/// volta a ela sempre que o utilizador muda. O botão do ecrã principal
/// ([toggleSortOrder]) só a troca até lá, sem a guardar. Mudar a ordenação
/// por omissão nas definições também a aplica logo à lista.
class DataProvider with ChangeNotifier {
  /// [authStateChanges] serve para os testes; por omissão usa o
  /// `FirebaseAuth.instance`. Sem [settings], a ordenação por omissão é a
  /// decrescente.
  DataProvider({Stream<User?>? authStateChanges, SettingsProvider? settings})
    : _settings = settings,
      _defaultSortDescending = settings?.defaultSortDescending ?? true {
    _sortDescending = _defaultSortDescending;
    settings?.addListener(_onSettingsChanged);
    final auth = authStateChanges == null ? FirebaseAuth.instance : null;
    // O utilizador atual é aplicado já, para o ecrã principal não ficar um
    // frame sem stream enquanto o authStateChanges não emite.
    _applyUser(auth?.currentUser);
    _authSubscription = (authStateChanges ?? auth!.authStateChanges()).listen((
      user,
    ) {
      if (_applyUser(user)) notifyListeners();
    });
  }

  late final StreamSubscription<User?> _authSubscription;
  final SettingsProvider? _settings;
  FirestoreService? _service;
  StorageService? _storage;
  double? _posterUploadProgress;

  bool _isLoading = false;
  String _errorMessage = '';
  bool _defaultSortDescending;
  late bool _sortDescending;
  String? _statusFilter;
  Stream<List<Movie>>? _moviesStream;
  Stream<int>? _movieCountStream;

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  bool get sortDescending => _sortDescending;

  /// Progresso do upload do poster (0 a 1), ou `null` se não houver nenhum
  /// upload em curso.
  double? get posterUploadProgress => _posterUploadProgress;
  bool get isUploadingPoster => _posterUploadProgress != null;

  /// UID do utilizador cujos filmes estão carregados (`null` sem sessão).
  String? get uid => _service?.uid;

  /// Estado usado no filtro da lista (`null` = todos os estados).
  String? get statusFilter => _statusFilter;

  // Os Streams são guardados e só são recriados quando muda o utilizador,
  // a ordenação ou o filtro, para que cada reconstrução do ecrã não abra uma
  // nova ligação ao Firestore. São `null` sem sessão iniciada.
  Stream<List<Movie>>? get moviesStream => _moviesStream;
  Stream<int>? get movieCountStream => _movieCountStream;

  /// Muda para o utilizador [user]. Devolve `true` se o utilizador mudou.
  bool _applyUser(User? user) {
    if (user?.uid == _service?.uid) return false;
    print('DataProvider: Utilizador alterado para uid=${user?.uid}.');

    _service = user == null ? null : FirestoreService(user.uid);
    _storage = user == null ? null : StorageService(user.uid);
    _posterUploadProgress = null;
    _statusFilter = null;
    _sortDescending = _defaultSortDescending;
    _errorMessage = '';
    _moviesStream = _createMoviesStream();
    _movieCountStream = _service?.movieCountStream();

    if (user != null) _ensureUserDocument(user);
    return true;
  }

  /// Cria `users/{uid}` se ainda não existir. Um erro aqui (por exemplo, sem
  /// rede) não impede o uso da app: volta a tentar no próximo login.
  Future<void> _ensureUserDocument(User user) async {
    final service = _service;
    if (service == null) return;
    try {
      await service
          .ensureUserDocument(
            email: user.email,
            provider: AuthService.providerIdOf(user),
          )
          .timeout(firestoreWriteTimeout);
      print('DataProvider: Documento users/${user.uid} verificado.');
    } catch (e) {
      print('DataProvider Erro (ensureUserDocument): $e');
    }
  }

  Stream<List<Movie>>? _createMoviesStream() {
    return _service
        ?.getMoviesStream(descending: _sortDescending, status: _statusFilter)
        .handleError((Object e) {
          print('DataProvider Erro (moviesStream): $e');
          throw e;
        });
  }

  /// A ordenação por omissão mudou nas definições: aplica-a já à lista.
  void _onSettingsChanged() {
    final value = _settings!.defaultSortDescending;
    if (value == _defaultSortDescending) return;
    _defaultSortDescending = value;
    if (value == _sortDescending) return;
    _sortDescending = value;
    _moviesStream = _createMoviesStream();
    print('DataProvider: Ordenação por omissão: descending=$value');
    notifyListeners();
  }

  void toggleSortOrder() {
    _sortDescending = !_sortDescending;
    _moviesStream = _createMoviesStream();
    // TODO: done!! - Print statement to track sort order change
    print('DataProvider: Ordenação alterada para descending=$_sortDescending');
    notifyListeners();
  }

  /// Mostra só os filmes no estado [status] (`null` = todos).
  void setStatusFilter(String? status) {
    if (status == _statusFilter) return;
    _statusFilter = status;
    _moviesStream = _createMoviesStream();
    print('DataProvider: Filtro alterado para status=$status');
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  /// Executa uma escrita no Firestore com tempo limite e trata os erros.
  ///
  /// Com [applyTimeout] a `false`, a própria [action] aplica o tempo limite
  /// (uma TimeoutException lançada por ela também conta como pendente).
  Future<OperationResult> _write(
    String label,
    String acao,
    Future<void> Function(FirestoreService service) action, {
    bool applyTimeout = true,
  }) async {
    final service = _service;
    if (service == null) {
      _setError('Inicia sessão para $acao.');
      return OperationResult.failure;
    }
    _setLoading(true);
    try {
      print('DataProvider: $label...');
      final future = action(service);
      await (applyTimeout ? future.timeout(firestoreWriteTimeout) : future);
      print('DataProvider: $label concluído.');
      return OperationResult.success;
    } on TimeoutException {
      print('DataProvider: Sem resposta do servidor ($label), pendente.');
      return OperationResult.pending;
    } catch (e) {
      print('DataProvider Erro ($label): $e');
      _setError(friendlyErrorMessage(e, acao));
      return OperationResult.failure;
    } finally {
      _setLoading(false);
    }
  }

  /// Adiciona (sem [Movie.id]) ou atualiza [movie] e aplica [poster].
  ///
  /// 1. Um filme novo recebe já o ID (`newMovieId`), para o poster poder ir
  ///    para `users/{uid}/posters/{movieId}_{n}.jpg` antes de o gravar.
  /// 2. Com um poster novo, faz primeiro o upload (progresso em
  ///    [posterUploadProgress]). Se falhar, não grava nada e devolve
  ///    [SaveMovieResult.posterError]: o ecrã pode propor guardar sem poster.
  /// 3. Grava o filme no Firestore.
  /// 4. Limpa o Storage ([PosterCleanup]): se gravar falhou, apaga o poster
  ///    acabado de enviar; se correu bem (ou ficou pendente), apaga o antigo
  ///    trocado ou removido. Estas limpezas correm em segundo plano e uma
  ///    falha só fica registada: nunca desfaz a gravação.
  Future<SaveMovieResult> saveMovie(
    Movie movie, {
    PosterEdit poster = const PosterEdit.keep(),
  }) async {
    final isNew = movie.id.isEmpty;
    final acao = isNew ? 'adicionar o filme' : 'atualizar o filme';
    final firestore = _service;
    final storage = _storage;
    if (firestore == null || storage == null) {
      _setError('Inicia sessão para $acao.');
      return const SaveMovieResult(OperationResult.failure);
    }

    var toSave = isNew ? movie.copyWith(id: firestore.newMovieId()) : movie;
    StoredPoster? uploaded;

    final image = poster.newImage;
    if (image != null) {
      _errorMessage = '';
      _setUploadProgress(0);
      try {
        uploaded = await storage.uploadPoster(
          movieId: toSave.id,
          jpegBytes: image,
          onProgress: _setUploadProgress,
        );
      } on PosterUploadException catch (e) {
        _errorMessage = posterUploadErrorMessage(e.error);
        _setUploadProgress(null);
        return SaveMovieResult(OperationResult.failure, posterError: e.error);
      }
      _setUploadProgress(null);
      toSave = toSave.copyWith(
        posterUrl: uploaded.url,
        posterPath: uploaded.path,
      );
    } else if (poster.remove) {
      toSave = toSave.copyWith(removePoster: true);
    }

    final saved = toSave;
    final result = await _write(
      isNew ? 'addMovie "${saved.title}"' : 'updateMovie ID=${saved.id}',
      acao,
      (service) => isNew ? service.addMovie(saved) : service.updateMovie(saved),
    );

    final toDelete = result == OperationResult.failure
        ? PosterCleanup.afterFailedSave(
            uid: storage.uid,
            newPath: uploaded?.path,
          )
        : PosterCleanup.afterSave(
            uid: storage.uid,
            oldPath: movie.posterPath,
            newPath: uploaded?.path,
            removed: poster.remove,
          );
    _deletePostersInBackground(storage, toDelete);

    return result == OperationResult.failure
        ? const SaveMovieResult(OperationResult.failure)
        : SaveMovieResult(result, movie: saved);
  }

  /// Apaga o filme e, depois, o poster dele no Storage (em segundo plano:
  /// uma falha a apagar o ficheiro fica registada e não muda o resultado).
  Future<OperationResult> deleteMovie(Movie movie) async {
    final storage = _storage;
    final result = await _write(
      'deleteMovie ID=${movie.id}',
      'apagar o filme',
      (service) => service.deleteMovie(movie.id),
    );
    if (result != OperationResult.failure && storage != null) {
      _deletePostersInBackground(
        storage,
        PosterCleanup.afterDelete(
          uid: storage.uid,
          posterPath: movie.posterPath,
        ),
      );
    }
    return result;
  }

  void _deletePostersInBackground(StorageService storage, List<String> paths) {
    for (final path in paths) {
      // deletePoster nunca lança: regista a falha e segue.
      unawaited(storage.deletePoster(path));
    }
  }

  void _setUploadProgress(double? value) {
    _posterUploadProgress = value;
    notifyListeners();
  }

  /// Marca todos os filmes como "Visto" (batch write). Devolve o resultado e
  /// o número de filmes alterados.
  Future<(OperationResult, int)> markAllAsWatched() async {
    var count = 0;
    final result = await _write(
      'markAllAsWatched',
      'marcar os filmes como vistos',
      (service) async {
        final (changed, committed) = await service.markAllAsWatched();
        count = changed;
        // A leitura dos filmes já tem o seu tempo limite (com recurso à
        // cache): aqui só se espera pela confirmação das escritas.
        await committed.timeout(firestoreWriteTimeout);
      },
      applyTimeout: false,
    );
    return (result, count);
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _settings?.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
