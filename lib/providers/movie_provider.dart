import 'dart:async';

import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/firestore_service.dart';
import '../utils/error_messages.dart';

/// Resultado de uma operação de escrita no Firestore.
enum OperationResult {
  /// O servidor confirmou a alteração.
  success,

  /// Sem resposta do servidor dentro do tempo limite: a alteração ficou
  /// guardada no dispositivo e é sincronizada quando houver ligação.
  pending,

  /// A operação falhou (ver [MovieProvider.errorMessage]).
  failure,
}

class MovieProvider with ChangeNotifier {
  /// Tempo máximo à espera da confirmação do servidor numa escrita.
  static const Duration writeTimeout = Duration(seconds: 8);

  final FirestoreService _service = FirestoreService();

  bool _isLoading = false;
  String _errorMessage = '';
  bool _sortDescending = true;
  late Stream<List<Movie>> _moviesStream = _createMoviesStream();

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  bool get sortDescending => _sortDescending;

  // O Stream é guardado e só é recriado quando muda a ordenação, para que
  // cada reconstrução do ecrã não abra uma nova ligação ao Firestore.
  Stream<List<Movie>> get moviesStream => _moviesStream;

  Stream<List<Movie>> _createMoviesStream() {
    return _service.getMoviesStream(descending: _sortDescending).handleError((
      Object e,
    ) {
      print('MovieProvider Erro (moviesStream): $e');
      throw e;
    });
  }

  void toggleSortOrder() {
    _sortDescending = !_sortDescending;
    _moviesStream = _createMoviesStream();
    // TODO: done!! - Print statement to track sort order change
    print('MovieProvider: Ordenação alterada para descending=$_sortDescending');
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

  Future<OperationResult> addMovie(Movie movie) async {
    _setLoading(true);
    try {
      // TODO: done!! - Print statement to track create flow
      print('MovieProvider: A adicionar filme "${movie.title}"...');
      await _service.addMovie(movie).timeout(writeTimeout);
      print('MovieProvider: Filme "${movie.title}" adicionado com sucesso.');
      return OperationResult.success;
    } on TimeoutException {
      print('MovieProvider: Sem resposta do servidor (addMovie), pendente.');
      return OperationResult.pending;
    } catch (e) {
      print('MovieProvider Erro (addMovie): $e');
      _setError(friendlyErrorMessage(e, 'adicionar o filme'));
      return OperationResult.failure;
    } finally {
      _setLoading(false);
    }
  }

  Future<OperationResult> updateMovie(Movie movie) async {
    _setLoading(true);
    try {
      // TODO: done!! - Print statement to track update flow
      print('MovieProvider: A atualizar filme ID=${movie.id}...');
      await _service.updateMovie(movie).timeout(writeTimeout);
      print('MovieProvider: Filme ID=${movie.id} atualizado com sucesso.');
      return OperationResult.success;
    } on TimeoutException {
      print('MovieProvider: Sem resposta do servidor (updateMovie), pendente.');
      return OperationResult.pending;
    } catch (e) {
      print('MovieProvider Erro (updateMovie): $e');
      _setError(friendlyErrorMessage(e, 'atualizar o filme'));
      return OperationResult.failure;
    } finally {
      _setLoading(false);
    }
  }

  Future<OperationResult> deleteMovie(String id) async {
    _setLoading(true);
    try {
      // TODO: done!! - Print statement to track delete flow
      print('MovieProvider: A apagar filme ID=$id...');
      await _service.deleteMovie(id).timeout(writeTimeout);
      print('MovieProvider: Filme ID=$id apagado com sucesso.');
      return OperationResult.success;
    } on TimeoutException {
      print('MovieProvider: Sem resposta do servidor (deleteMovie), pendente.');
      return OperationResult.pending;
    } catch (e) {
      print('MovieProvider Erro (deleteMovie): $e');
      _setError(friendlyErrorMessage(e, 'apagar o filme'));
      return OperationResult.failure;
    } finally {
      _setLoading(false);
    }
  }
}
