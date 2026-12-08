import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Guarda o pedido da citação para que não seja repetido a cada
/// reconstrução do ecrã. Só é feito um novo pedido em [refreshQuote].
class QuoteProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  late Future<String> _quoteFuture = _apiService.fetchRandomQuote();

  Future<String> get quoteFuture => _quoteFuture;

  void refreshQuote() {
    _quoteFuture = _apiService.fetchRandomQuote();
    notifyListeners();
  }
}
