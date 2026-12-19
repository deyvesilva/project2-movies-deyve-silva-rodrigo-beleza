import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movie_tracker_app/models/quote.dart';
import 'package:movie_tracker_app/providers/quote_provider.dart';
import 'package:movie_tracker_app/services/api_service.dart';
import 'package:movie_tracker_app/services/quote_cache.dart';
import 'package:movie_tracker_app/services/rate_limiter.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Respostas reais da ZenQuotes, obtidas em 16/12/2026.

const randomResponse =
    r'[{"q":"Whatever your heart clings to and confides in, that is really your God.","a":"Martin Luther","h":"<blockquote>&ldquo;Whatever your heart clings to and confides in, that is really your God.&rdquo; &mdash; <footer>Martin Luther<\/footer><\/blockquote>"}]';

const todayResponse =
    r'[{"q":"A dream you dream alone is only a dream. A dream you dream together is reality.","a":"Yoko Ono","i":"https:\/\/zenquotes.io\/img\/yoko-ono.jpg","h":"<blockquote>&ldquo;A dream you dream alone is only a dream. A dream you dream together is reality.&rdquo; &mdash; <footer>Yoko Ono<\/footer><\/blockquote>","date":"2026-12-16"}]';

/// Resposta com o limite atingido (veio com HTTP 429).
const tooManyRequestsResponse =
    '[{"q":"Too many requests. Obtain an auth key for unlimited access.","a":"zenquotes.io","h":"Too many requests. Obtain an auth key for unlimited access @ zenquotes.io"}]';

/// `/api/quotes` completo (50 citações), em `test/fixtures`.
final quotesResponse = File('test/fixtures/zenquotes_quotes.json')
    .readAsStringSync();

List<int> bytes(String body) => utf8.encode(body);

QuoteApiErrorType? errorTypeOf(void Function() action) {
  try {
    action();
  } on QuoteApiException catch (e) {
    return e.type;
  }
  return null;
}

/// Relógio falso: só avança quando o teste muda [now].
class FakeClock {
  DateTime now = DateTime(2026, 12, 16, 10);
  DateTime call() => now;
  void advance(Duration duration) => now = now.add(duration);
}

/// ApiService com um cliente HTTP falso que responde a cada endpoint e
/// conta os pedidos que chegaram a ser feitos.
class FakeApi {
  FakeApi(this.clock, {Map<String, http.Response>? responses})
    : responses = responses ?? {};

  final FakeClock clock;
  final Map<String, http.Response> responses;
  final List<String> requested = [];

  late final ApiService service = ApiService(
    client: MockClient((request) async {
      final endpoint = request.url.pathSegments.last;
      requested.add(endpoint);
      final response = responses[endpoint];
      if (response == null) {
        throw http.ClientException('Failed host lookup', request.url);
      }
      return response;
    }),
    rateLimiter: RateLimiter(
      maxRequests: 5,
      window: const Duration(seconds: 30),
      clock: clock.call,
    ),
  );
}

http.Response ok(String body) => http.Response.bytes(
  bytes(body),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  group('Leitura das respostas da ZenQuotes', () {
    test('/api/random: uma citação com texto e autor', () {
      final quotes = parseQuotesResponse(200, bytes(randomResponse));
      expect(quotes, [
        const Quote(
          text:
              'Whatever your heart clings to and confides in, that is really '
              'your God.',
          author: 'Martin Luther',
        ),
      ]);
    });

    test('/api/today: ignora os campos extra (i, h, date)', () {
      final quotes = parseQuotesResponse(200, bytes(todayResponse));
      expect(quotes.single.author, 'Yoko Ono');
      expect(quotes.single.text, startsWith('A dream you dream alone'));
    });

    test('/api/quotes: lote de 50 citações', () {
      final quotes = parseQuotesResponse(200, bytes(quotesResponse));
      expect(quotes, hasLength(50));
      expect(quotes.first.author, 'Harry S. Truman');
      expect(
        quotes.every((q) => q.text.isNotEmpty && q.author.isNotEmpty),
        isTrue,
      );
    });

    test('descodifica UTF-8 mesmo sem charset no cabeçalho', () {
      const body = '[{"q":"Ação — coração","a":"José Saramago"}]';
      final quotes = parseQuotesResponse(200, bytes(body));
      expect(quotes.single.text, 'Ação — coração');
      expect(quotes.single.author, 'José Saramago');
    });

    test('"Too many requests" com HTTP 200 conta como limite de pedidos', () {
      expect(
        errorTypeOf(
          () => parseQuotesResponse(200, bytes(tooManyRequestsResponse)),
        ),
        QuoteApiErrorType.rateLimited,
      );
    });

    test('HTTP 429 conta como limite de pedidos', () {
      expect(
        errorTypeOf(
          () => parseQuotesResponse(429, bytes(tooManyRequestsResponse)),
        ),
        QuoteApiErrorType.rateLimited,
      );
      expect(
        errorTypeOf(() => parseQuotesResponse(429, bytes(''))),
        QuoteApiErrorType.rateLimited,
      );
    });

    test('outros códigos HTTP são erro do servidor', () {
      expect(
        errorTypeOf(
          () => parseQuotesResponse(503, bytes('Service Unavailable')),
        ),
        QuoteApiErrorType.server,
      );
    });

    test('respostas com formato errado são inválidas', () {
      for (final body in [
        '<html>erro</html>',
        '[]',
        '{"q":"x","a":"y"}',
        '[{"q":"","a":"Alguém"}]',
        '[{"q":"Texto"}]',
        '["texto"]',
      ]) {
        expect(
          errorTypeOf(() => parseQuotesResponse(200, bytes(body))),
          QuoteApiErrorType.invalidResponse,
          reason: body,
        );
      }
    });
  });

  group('ApiService', () {
    test('cada método pede o seu endpoint', () async {
      final api = FakeApi(
        FakeClock(),
        responses: {
          'random': ok(randomResponse),
          'today': ok(todayResponse),
          'quotes': ok(quotesResponse),
        },
      );
      expect((await api.service.fetchRandomQuote()).author, 'Martin Luther');
      expect((await api.service.fetchTodayQuote()).author, 'Yoko Ono');
      expect(await api.service.fetchQuotes(), hasLength(50));
      expect(api.requested, ['random', 'today', 'quotes']);
    });

    test('sem rede lança noConnection', () async {
      final api = FakeApi(FakeClock());
      await expectLater(
        api.service.fetchRandomQuote(),
        throwsA(
          isA<QuoteApiException>().having(
            (e) => e.type,
            'type',
            QuoteApiErrorType.noConnection,
          ),
        ),
      );
    });

    test('depois de um 429 do servidor não pede nada durante 30 s', () async {
      final clock = FakeClock();
      final api = FakeApi(
        clock,
        responses: {'random': http.Response(tooManyRequestsResponse, 429)},
      );
      await expectLater(
        api.service.fetchRandomQuote(),
        throwsA(isA<QuoteApiException>()),
      );
      api.responses['random'] = ok(randomResponse);

      clock.advance(const Duration(seconds: 29));
      await expectLater(
        api.service.fetchRandomQuote(),
        throwsA(isA<QuoteApiException>()),
      );
      expect(api.requested, hasLength(1));

      clock.advance(const Duration(seconds: 1));
      expect((await api.service.fetchRandomQuote()).author, 'Martin Luther');
      expect(api.requested, hasLength(2));
    });

    test('o 6.º pedido em 30 s nem chega a ser feito', () async {
      final clock = FakeClock();
      final api = FakeApi(clock, responses: {'random': ok(randomResponse)});
      for (var i = 0; i < 5; i++) {
        await api.service.fetchRandomQuote();
        clock.advance(const Duration(seconds: 1));
      }
      await expectLater(
        api.service.fetchRandomQuote(),
        throwsA(
          isA<QuoteApiException>().having(
            (e) => e.type,
            'type',
            QuoteApiErrorType.rateLimited,
          ),
        ),
      );
      expect(api.requested, hasLength(5));
    });
  });

  group('RateLimiter (5 pedidos por 30 segundos)', () {
    late FakeClock clock;
    late RateLimiter limiter;

    setUp(() {
      clock = FakeClock();
      limiter = RateLimiter(
        maxRequests: 5,
        window: const Duration(seconds: 30),
        clock: clock.call,
      );
    });

    test('aceita 5 pedidos seguidos e recusa o 6.º', () {
      for (var i = 0; i < 5; i++) {
        expect(limiter.tryAcquire(), isTrue, reason: 'pedido ${i + 1}');
      }
      expect(limiter.tryAcquire(), isFalse);
      expect(limiter.timeUntilNextSlot, const Duration(seconds: 30));
    });

    test('volta a aceitar quando passam 30 s desde o primeiro', () {
      for (var i = 0; i < 5; i++) {
        limiter.tryAcquire();
      }
      clock.advance(const Duration(seconds: 29, milliseconds: 999));
      expect(limiter.tryAcquire(), isFalse);
      clock.advance(const Duration(milliseconds: 1));
      expect(limiter.tryAcquire(), isTrue);
    });

    test('a janela é deslizante: liberta uma vaga de cada vez', () {
      for (var i = 0; i < 5; i++) {
        expect(limiter.tryAcquire(), isTrue);
        clock.advance(const Duration(seconds: 5)); // pedidos em 0, 5, ..., 20 s
      }
      // Agora: 25 s. O pedido dos 0 s só sai da janela aos 30 s.
      expect(limiter.tryAcquire(), isFalse);
      expect(limiter.timeUntilNextSlot, const Duration(seconds: 5));
      clock.advance(const Duration(seconds: 5)); // 30 s
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse); // o dos 5 s ainda conta
    });

    test('um pedido recusado não ocupa vaga', () {
      for (var i = 0; i < 5; i++) {
        limiter.tryAcquire();
      }
      for (var i = 0; i < 10; i++) {
        limiter.tryAcquire();
      }
      clock.advance(const Duration(seconds: 30));
      for (var i = 0; i < 5; i++) {
        expect(limiter.tryAcquire(), isTrue);
      }
    });

    test('blockFor recusa tudo até o tempo passar', () {
      limiter.blockFor(const Duration(seconds: 30));
      expect(limiter.tryAcquire(), isFalse);
      expect(limiter.timeUntilNextSlot, const Duration(seconds: 30));
      clock.advance(const Duration(seconds: 30));
      expect(limiter.tryAcquire(), isTrue);
    });
  });

  group('Validade da cache', () {
    test('citação do dia: válida no mesmo dia local', () {
      expect(
        isDailyQuoteValid('2026-12-16', DateTime(2026, 12, 16, 0, 0)),
        isTrue,
      );
      expect(
        isDailyQuoteValid('2026-12-16', DateTime(2026, 12, 16, 23, 59)),
        isTrue,
      );
    });

    test('citação do dia: inválida quando o dia muda', () {
      expect(
        isDailyQuoteValid('2026-12-16', DateTime(2026, 12, 17, 0, 0)),
        isFalse,
      );
      expect(
        isDailyQuoteValid('2026-12-16', DateTime(2026, 12, 15, 23, 59)),
        isFalse,
      );
      expect(isDailyQuoteValid('2026-12-16', DateTime(2027, 12, 16)), isFalse);
    });

    test('dayKey usa dois dígitos no mês e no dia', () {
      expect(dayKey(DateTime(2027, 1, 5, 8)), '2027-01-05');
    });

    test('lote: válido durante 24 horas', () {
      final fetchedAt = DateTime(2026, 12, 16, 10);
      expect(isBatchValid(fetchedAt, fetchedAt), isTrue);
      expect(
        isBatchValid(
          fetchedAt,
          fetchedAt.add(const Duration(hours: 23, minutes: 59)),
        ),
        isTrue,
      );
      expect(
        isBatchValid(fetchedAt, fetchedAt.add(const Duration(hours: 24))),
        isFalse,
      );
      expect(
        isBatchValid(fetchedAt, fetchedAt.add(const Duration(days: 3))),
        isFalse,
      );
    });

    test('lote: data no futuro (relógio mudado) conta como inválida', () {
      final fetchedAt = DateTime(2026, 12, 16, 10);
      expect(
        isBatchValid(fetchedAt, fetchedAt.subtract(const Duration(minutes: 1))),
        isFalse,
      );
    });

    group('QuoteCache', () {
      setUp(() => SharedPreferences.setMockInitialValues({}));

      test('guarda e lê a citação do dia com a data', () async {
        final cache = QuoteCache();
        const quote = Quote(text: 'Texto', author: 'Autor');
        await cache.saveDaily(quote, DateTime(2026, 12, 16, 9));

        final saved = await cache.readDaily();
        expect(saved!.quote, quote);
        expect(saved.day, '2026-12-16');
      });

      test('guarda e lê o lote com a data de obtenção', () async {
        final cache = QuoteCache();
        final quotes = parseQuotesResponse(200, bytes(quotesResponse));
        final fetchedAt = DateTime(2026, 12, 16, 9, 30);
        await cache.saveBatch(quotes, fetchedAt);

        final saved = await cache.readBatch();
        expect(saved!.quotes, quotes);
        expect(saved.fetchedAt, fetchedAt);
      });

      test('sem dados ou com dados estragados devolve null', () async {
        expect(await QuoteCache().readDaily(), isNull);
        expect(await QuoteCache().readBatch(), isNull);

        SharedPreferences.setMockInitialValues({
          QuoteCache.dailyKey: 'não é JSON',
          QuoteCache.batchKey: '{"fetchedAt": 1, "quotes": []}',
        });
        expect(await QuoteCache().readDaily(), isNull);
        expect(await QuoteCache().readBatch(), isNull);
      });
    });
  });

  group('QuoteProvider', () {
    late FakeClock clock;

    setUp(() {
      clock = FakeClock();
      SharedPreferences.setMockInitialValues({});
    });

    QuoteProvider providerFor(FakeApi api) => QuoteProvider(
      apiService: api.service,
      cache: QuoteCache(),
      clock: clock.call,
      random: Random(1),
    );

    test('pede /api/today uma vez por dia', () async {
      final api = FakeApi(
        clock,
        responses: {'today': ok(todayResponse), 'quotes': ok(quotesResponse)},
      );
      await providerFor(api).loadTodayQuote();
      clock.advance(const Duration(hours: 5));
      final second = providerFor(api);
      await second.loadTodayQuote();

      expect(second.currentQuote.author, 'Yoko Ono');
      expect(second.source, QuoteSource.today);
      expect(api.requested.where((e) => e == 'today'), hasLength(1));

      clock.advance(const Duration(days: 1));
      await providerFor(api).loadTodayQuote();
      expect(api.requested.where((e) => e == 'today'), hasLength(2));
    });

    test('pede o lote só quando tem mais de 24 horas', () async {
      final api = FakeApi(clock, responses: {'quotes': ok(quotesResponse)});
      final provider = providerFor(api);
      await provider.loadBatch();
      await provider.loadBatch();
      expect(provider.batch, hasLength(50));
      expect(api.requested, ['quotes']);

      clock.advance(const Duration(hours: 24));
      await provider.loadBatch();
      expect(api.requested, ['quotes', 'quotes']);
    });

    test('com o limite atingido, a citação aleatória vem do lote', () async {
      final api = FakeApi(
        clock,
        responses: {'random': ok(randomResponse), 'quotes': ok(quotesResponse)},
      );
      final provider = providerFor(api);
      await provider.loadBatch(); // 1 pedido
      for (var i = 0; i < 4; i++) {
        await provider.loadRandomQuote(); // mais 4: total 5
      }
      expect(provider.source, QuoteSource.random);

      await provider.loadRandomQuote(); // 6.º: não é feito
      expect(api.requested, hasLength(5));
      expect(provider.source, QuoteSource.cached);
      expect(provider.batch, contains(provider.currentQuote));
      expect(provider.errorMessage, contains('citação guardada'));
      expect(provider.isLoading, isFalse);
    });

    test('sem rede e sem cache mostra a frase de reserva', () async {
      final provider = providerFor(FakeApi(clock));
      await provider.loadRandomQuote();
      expect(provider.currentQuote, QuoteProvider.fallbackQuote);
      expect(provider.source, QuoteSource.fallback);
      expect(provider.errorMessage, 'Sem ligação à Internet.');
    });

    test('sem rede usa o lote guardado de uma sessão anterior', () async {
      // Lote com 3 dias: já não é válido, mas serve sem rede.
      final old = clock.now.subtract(const Duration(days: 3));
      final quotes = parseQuotesResponse(200, bytes(quotesResponse));
      await QuoteCache().saveBatch(quotes, old);

      final provider = providerFor(FakeApi(clock));
      await provider.init();
      await pumpEventQueue(); // deixa terminar o loadBatch em segundo plano

      expect(provider.source, QuoteSource.cached);
      expect(quotes, contains(provider.currentQuote));
      expect(provider.batch, hasLength(50));
      expect(provider.batchErrorMessage, 'Sem ligação à Internet.');
    });
  });

  group('quoteErrorMessage', () {
    test('tem uma mensagem em português para cada tipo de erro', () {
      final messages = {
        for (final type in QuoteApiErrorType.values)
          type: quoteErrorMessage(QuoteApiException(type)),
      };
      expect(
        messages.values.toSet(),
        hasLength(QuoteApiErrorType.values.length),
      );
      expect(messages[QuoteApiErrorType.rateLimited], contains('demasiadas'));
      expect(
        quoteErrorMessage(Exception('x')),
        'Não foi possível obter uma citação.',
      );
    });
  });
}
