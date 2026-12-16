import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, User;
import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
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

/// Filmes do utilizador com sessão iniciada.
///
/// Segue o `authStateChanges` do Firebase Auth: quando o utilizador muda
/// (entrar, sair ou trocar de conta) cria um novo [FirestoreService] e novos
/// streams, para que nunca apareçam filmes da sessão anterior.
class DataProvider with ChangeNotifier {
  /// [authStateChanges] serve para os testes; por omissão usa o
  /// `FirebaseAuth.instance`.
  DataProvider({Stream<User?>? authStateChanges}) {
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
  FirestoreService? _service;

  bool _isLoading = false;
  String _errorMessage = '';
  bool _sortDescending = true;
  String? _statusFilter;
  Stream<List<Movie>>? _moviesStream;
  Stream<int>? _movieCountStream;

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  bool get sortDescending => _sortDescending;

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
    _statusFilter = null;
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

  Future<OperationResult> addMovie(Movie movie) {
    return _write(
      'addMovie "${movie.title}"',
      'adicionar o filme',
      (service) => service.addMovie(movie),
    );
  }

  Future<OperationResult> updateMovie(Movie movie) {
    return _write(
      'updateMovie ID=${movie.id}',
      'atualizar o filme',
      (service) => service.updateMovie(movie),
    );
  }

  Future<OperationResult> deleteMovie(String id) {
    return _write(
      'deleteMovie ID=$id',
      'apagar o filme',
      (service) => service.deleteMovie(id),
    );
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
    super.dispose();
  }
}
