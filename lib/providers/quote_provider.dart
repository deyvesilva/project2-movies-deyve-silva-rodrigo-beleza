import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/quote.dart';
import '../services/api_service.dart';
import '../services/quote_cache.dart';
import '../utils/error_messages.dart';

/// De onde vem a citação mostrada na faixa do ecrã principal.
enum QuoteSource {
  /// Citação do dia (`/api/today` ou a cache do próprio dia).
  today,

  /// Citação aleatória (`/api/random`).
  random,

  /// Citação do lote guardado, usada sem rede ou com o limite atingido.
  cached,

  /// Frase de reserva, quando não há rede nem nada na cache.
  fallback,
}

/// Citações da ZenQuotes: a citação do dia, a citação aleatória e o lote de
/// 50 citações do ecrã de citações.
///
/// - A citação do dia é pedida uma vez por dia; no resto do dia vem da cache.
/// - O lote é pedido no máximo uma vez a cada 24 horas.
/// - Se um pedido falhar (sem rede, limite de pedidos, resposta inválida),
///   mostra uma citação do lote guardado e, se não houver lote, a
///   [fallbackQuote].
class QuoteProvider with ChangeNotifier {
  QuoteProvider({
    ApiService? apiService,
    QuoteCache? cache,
    DateTime Function()? clock,
    Random? random,
  }) : _api = apiService ?? ApiService(),
       _cache = cache ?? QuoteCache(),
       _clock = clock ?? DateTime.now,
       _random = random ?? Random();

  /// Frase mostrada quando não há rede nem citações na cache.
  static const Quote fallbackQuote = Quote(
    text: 'A vida é como um filme, escreve o teu próprio final.',
    author: 'Modo Offline',
  );

  final ApiService _api;
  final QuoteCache _cache;
  final DateTime Function() _clock;
  final Random _random;

  Quote _currentQuote = fallbackQuote;
  QuoteSource _source = QuoteSource.fallback;
  bool _isLoading = false;
  String? _errorMessage;

  List<Quote> _batch = const [];
  DateTime? _batchFetchedAt;
  bool _isLoadingBatch = false;
  String? _batchErrorMessage;

  /// Citação mostrada na faixa (e a que o formulário insere nas notas).
  Quote get currentQuote => _currentQuote;
  QuoteSource get source => _source;

  /// `true` enquanto se espera pela citação do dia ou por uma aleatória.
  bool get isLoading => _isLoading;

  /// Porque é que a citação mostrada não veio da API (`null` se veio).
  String? get errorMessage => _errorMessage;

  /// Lote de citações (pode ter mais de 24 horas, se não foi possível
  /// atualizá-lo).
  List<Quote> get batch => _batch;
  DateTime? get batchFetchedAt => _batchFetchedAt;
  bool get isLoadingBatch => _isLoadingBatch;

  /// Porque é que o lote não pôde ser obtido ou atualizado (`null` se pôde).
  String? get batchErrorMessage => _batchErrorMessage;

  /// Carrega o lote guardado, mostra a citação do dia e atualiza o lote em
  /// segundo plano se tiver mais de 24 horas. Chamado uma vez, em `main`.
  Future<void> init() async {
    final cachedBatch = await _cache.readBatch();
    if (cachedBatch != null) {
      _batch = cachedBatch.quotes;
      _batchFetchedAt = cachedBatch.fetchedAt;
    }
    await loadTodayQuote();
    // O lote demora (até ~20 s) e não é preciso para a faixa: não se espera.
    unawaited(loadBatch());
  }

  /// Mostra a citação do dia: da cache, se for de hoje; senão, de
  /// `/api/today` (e guarda-a na cache).
  Future<void> loadTodayQuote() async {
    _isLoading = true;
    notifyListeners();

    final now = _clock();
    final cached = await _cache.readDaily();
    if (cached != null && isDailyQuoteValid(cached.day, now)) {
      print('QuoteProvider: citação do dia da cache (${cached.day})');
      _show(cached.quote, QuoteSource.today);
      return;
    }

    try {
      final quote = await _api.fetchTodayQuote();
      await _cache.saveDaily(quote, now);
      _show(quote, QuoteSource.today);
    } catch (e) {
      print('QuoteProvider Erro (citação do dia): $e');
      _showOffline(e);
    }
  }

  /// Botão "Nova citação": pede uma citação aleatória a `/api/random`.
  /// Sem rede ou com o limite atingido, usa uma citação do lote guardado.
  Future<void> loadRandomQuote() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();

    try {
      final quote = await _api.fetchRandomQuote();
      _show(quote, QuoteSource.random);
    } catch (e) {
      print('QuoteProvider Erro (citação aleatória): $e');
      _showOffline(e);
    }
  }

  /// Pede o lote de 50 citações a `/api/quotes`, se o guardado tiver mais de
  /// 24 horas ou não existir. Com [force] pede sempre (puxar para atualizar
  /// no ecrã de citações).
  Future<void> loadBatch({bool force = false}) async {
    if (_isLoadingBatch) return;
    final fetchedAt = _batchFetchedAt;
    if (!force &&
        _batch.isNotEmpty &&
        fetchedAt != null &&
        isBatchValid(fetchedAt, _clock())) {
      return;
    }

    _isLoadingBatch = true;
    _batchErrorMessage = null;
    notifyListeners();

    try {
      final quotes = await _api.fetchQuotes();
      final now = _clock();
      await _cache.saveBatch(quotes, now);
      _batch = List.unmodifiable(quotes);
      _batchFetchedAt = now;
      print('QuoteProvider: lote de ${quotes.length} citações guardado');
    } catch (e) {
      print('QuoteProvider Erro (lote): $e');
      _batchErrorMessage = quoteErrorMessage(e);
    } finally {
      _isLoadingBatch = false;
      notifyListeners();
    }
  }

  void _show(Quote quote, QuoteSource source) {
    _currentQuote = quote;
    _source = source;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Mostra uma citação do lote guardado (diferente da atual, se possível) ou,
  /// sem lote, a [fallbackQuote], com a explicação do erro.
  void _showOffline(Object error) {
    final others = _batch.where((quote) => quote != _currentQuote).toList();
    final options = others.isNotEmpty ? others : _batch;
    final reason = quoteErrorMessage(error);
    if (options.isNotEmpty) {
      _currentQuote = options[_random.nextInt(options.length)];
      _source = QuoteSource.cached;
      _errorMessage = '$reason A mostrar uma citação guardada.';
    } else {
      _currentQuote = fallbackQuote;
      _source = QuoteSource.fallback;
      _errorMessage = reason;
    }
    _isLoading = false;
    notifyListeners();
  }
}
