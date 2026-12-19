import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/quote.dart';
import '../utils/constants.dart';
import 'rate_limiter.dart';

/// Tipos de erro de um pedido à ZenQuotes.
enum QuoteApiErrorType {
  /// Sem ligação à Internet (ou o servidor não aceitou a ligação).
  noConnection,

  /// O servidor não respondeu dentro do tempo limite.
  timeout,

  /// Limite de pedidos atingido: no cliente (5 em 30 segundos) ou no
  /// servidor (HTTP 429 ou a mensagem "Too many requests").
  rateLimited,

  /// O servidor respondeu com um erro HTTP (por exemplo 500 ou 503).
  server,

  /// A resposta não tem o formato esperado.
  invalidResponse,
}

/// Erro de um pedido à ZenQuotes. A mensagem para o utilizador vem de
/// `quoteErrorMessage` (em `utils/error_messages.dart`).
class QuoteApiException implements Exception {
  const QuoteApiException(this.type, [this.detail]);

  final QuoteApiErrorType type;

  /// Detalhe técnico, só para os registos.
  final String? detail;

  @override
  String toString() =>
      'QuoteApiException(${type.name}${detail == null ? '' : ': $detail'})';
}

/// Pedidos à API ZenQuotes (https://zenquotes.io), gratuita e sem chave.
///
/// Endpoints:
/// - `GET /api/random`: uma citação aleatória;
/// - `GET /api/today`: a citação do dia;
/// - `GET /api/quotes`: um lote de 50 citações aleatórias.
///
/// Todos os pedidos passam pelo [RateLimiter] (no máximo
/// [quoteApiMaxRequests] em [quoteApiWindow]); acima disso lança
/// [QuoteApiException] com [QuoteApiErrorType.rateLimited] sem chegar a
/// fazer o pedido.
class ApiService {
  ApiService({
    http.Client? client,
    RateLimiter? rateLimiter,
    this.timeout = quoteRequestTimeout,
    this.batchTimeout = quoteBatchRequestTimeout,
  }) : _client = client ?? http.Client(),
       rateLimiter =
           rateLimiter ??
           RateLimiter(
             maxRequests: quoteApiMaxRequests,
             window: quoteApiWindow,
           );

  static const String baseUrl = 'https://zenquotes.io/api';

  final http.Client _client;
  final RateLimiter rateLimiter;

  /// Tempo limite de `/api/random` e `/api/today`.
  final Duration timeout;

  /// Tempo limite de `/api/quotes` (a resposta é maior e mais lenta).
  final Duration batchTimeout;

  /// `GET /api/random`: uma citação aleatória.
  Future<Quote> fetchRandomQuote() async {
    final quotes = await _get('random', timeout);
    return quotes.first;
  }

  /// `GET /api/today`: a citação do dia (a mesma durante todo o dia).
  Future<Quote> fetchTodayQuote() async {
    final quotes = await _get('today', timeout);
    return quotes.first;
  }

  /// `GET /api/quotes`: um lote de 50 citações aleatórias.
  Future<List<Quote>> fetchQuotes() => _get('quotes', batchTimeout);

  Future<List<Quote>> _get(String endpoint, Duration limit) async {
    if (!rateLimiter.tryAcquire()) {
      final wait = rateLimiter.timeUntilNextSlot.inSeconds;
      print('ApiService: limite local atingido, /api/$endpoint não pedido');
      throw QuoteApiException(
        QuoteApiErrorType.rateLimited,
        'limite no cliente (${wait}s até haver vaga)',
      );
    }

    print('ApiService: GET /api/$endpoint');
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$baseUrl/$endpoint'))
          .timeout(limit);
    } on TimeoutException {
      throw QuoteApiException(
        QuoteApiErrorType.timeout,
        '/api/$endpoint sem resposta em ${limit.inSeconds}s',
      );
    } on http.ClientException catch (e) {
      // O http converte os erros de rede (SocketException) em ClientException.
      throw QuoteApiException(QuoteApiErrorType.noConnection, e.message);
    }

    print('ApiService: /api/$endpoint respondeu HTTP ${response.statusCode}');
    try {
      return parseQuotesResponse(response.statusCode, response.bodyBytes);
    } on QuoteApiException catch (e) {
      if (e.type == QuoteApiErrorType.rateLimited) {
        // O servidor já recusou: não vale a pena tentar até a janela passar.
        rateLimiter.blockFor(rateLimiter.window);
      }
      rethrow;
    }
  }
}

/// Lê a resposta de qualquer um dos três endpoints: uma lista JSON de
/// objetos com `q` (texto) e `a` (autor).
///
/// O corpo é descodificado como UTF-8 a partir dos bytes porque o
/// `/api/random` não indica o charset, e o package `http` assumiria latin1.
///
/// Lança [QuoteApiException]:
/// - [QuoteApiErrorType.rateLimited] com HTTP 429 ou quando a ZenQuotes
///   devolve a mensagem "Too many requests" no lugar da citação;
/// - [QuoteApiErrorType.server] com outro código HTTP que não 200;
/// - [QuoteApiErrorType.invalidResponse] se o JSON não tiver o formato
///   esperado ou a lista vier vazia.
List<Quote> parseQuotesResponse(int statusCode, List<int> bodyBytes) {
  if (statusCode == 429) {
    throw const QuoteApiException(QuoteApiErrorType.rateLimited, 'HTTP 429');
  }
  if (statusCode != 200) {
    throw QuoteApiException(QuoteApiErrorType.server, 'HTTP $statusCode');
  }

  final Object? data;
  try {
    data = jsonDecode(utf8.decode(bodyBytes));
  } on FormatException catch (e) {
    throw QuoteApiException(QuoteApiErrorType.invalidResponse, e.message);
  }
  if (data is! List || data.isEmpty) {
    throw const QuoteApiException(
      QuoteApiErrorType.invalidResponse,
      'era esperada uma lista de citações',
    );
  }

  final quotes = <Quote>[];
  for (final item in data) {
    if (item is! Map<String, dynamic>) {
      throw const QuoteApiException(
        QuoteApiErrorType.invalidResponse,
        'elemento da lista não é um objeto',
      );
    }
    if (isRateLimitMessage(item)) {
      throw const QuoteApiException(
        QuoteApiErrorType.rateLimited,
        'mensagem "Too many requests"',
      );
    }
    try {
      quotes.add(Quote.fromJson(item));
    } on FormatException catch (e) {
      throw QuoteApiException(QuoteApiErrorType.invalidResponse, e.message);
    }
  }
  return quotes;
}

/// `true` se o elemento é o aviso de limite de pedidos da ZenQuotes:
/// `{"q": "Too many requests. Obtain an auth key for unlimited access.",
/// "a": "zenquotes.io"}`.
bool isRateLimitMessage(Map<String, dynamic> item) {
  final text = item['q'];
  return item['a'] == 'zenquotes.io' &&
      text is String &&
      text.toLowerCase().startsWith('too many requests');
}
