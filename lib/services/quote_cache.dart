import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/quote.dart';
import '../utils/constants.dart';

/// Citação do dia guardada, com o dia (local) em que foi obtida.
class CachedDailyQuote {
  const CachedDailyQuote(this.quote, this.day);

  final Quote quote;

  /// Dia local da obtenção, no formato `aaaa-mm-dd` (ver [dayKey]).
  final String day;
}

/// Lote de citações guardado, com o momento em que foi obtido.
class CachedQuoteBatch {
  const CachedQuoteBatch(this.quotes, this.fetchedAt);

  final List<Quote> quotes;
  final DateTime fetchedAt;
}

/// Dia local de [time] no formato `aaaa-mm-dd`.
String dayKey(DateTime time) {
  final local = time.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

/// A citação do dia guardada em [savedDay] ainda serve em [now] se for do
/// mesmo dia local. Quando o dia muda, volta a pedir-se `/api/today`.
bool isDailyQuoteValid(String savedDay, DateTime now) =>
    savedDay == dayKey(now);

/// O lote obtido em [fetchedAt] ainda é válido em [now] se tiver menos de
/// [maxAge] (24 horas). Uma data no futuro (relógio do dispositivo mudado)
/// conta como inválida, para não ficar com o lote preso.
bool isBatchValid(
  DateTime fetchedAt,
  DateTime now, {
  Duration maxAge = quoteBatchMaxAge,
}) {
  final age = now.difference(fetchedAt);
  return !age.isNegative && age < maxAge;
}

/// Cache local das citações, guardada com `shared_preferences`.
///
/// - `quote_cache.daily`: `{"q", "a", "day"}`;
/// - `quote_cache.batch`: `{"fetchedAt": <ms desde 1970>, "quotes": [...]}`.
///
/// Os métodos de leitura devolvem sempre o que estiver guardado, mesmo que já
/// não seja válido: quem decide se é preciso pedir de novo é o
/// `QuoteProvider`, com [isDailyQuoteValid] e [isBatchValid]. Assim, sem rede,
/// ainda se pode usar um lote antigo. Dados estragados são ignorados (`null`).
class QuoteCache {
  static const String dailyKey = 'quote_cache.daily';
  static const String batchKey = 'quote_cache.batch';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<CachedDailyQuote?> readDaily() async {
    final raw = (await _prefs).getString(dailyKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return CachedDailyQuote(Quote.fromJson(json), json['day'] as String);
    } catch (e) {
      print('QuoteCache: citação do dia estragada, ignorada ($e)');
      return null;
    }
  }

  Future<void> saveDaily(Quote quote, DateTime now) async {
    final json = {...quote.toJson(), 'day': dayKey(now)};
    await (await _prefs).setString(dailyKey, jsonEncode(json));
  }

  Future<CachedQuoteBatch?> readBatch() async {
    final raw = (await _prefs).getString(batchKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final quotes = (json['quotes'] as List)
          .map((item) => Quote.fromJson(item as Map<String, dynamic>))
          .toList();
      if (quotes.isEmpty) return null;
      final fetchedAt = DateTime.fromMillisecondsSinceEpoch(
        json['fetchedAt'] as int,
      );
      return CachedQuoteBatch(quotes, fetchedAt);
    } catch (e) {
      print('QuoteCache: lote estragado, ignorado ($e)');
      return null;
    }
  }

  Future<void> saveBatch(List<Quote> quotes, DateTime fetchedAt) async {
    final json = {
      'fetchedAt': fetchedAt.millisecondsSinceEpoch,
      'quotes': quotes.map((quote) => quote.toJson()).toList(),
    };
    await (await _prefs).setString(batchKey, jsonEncode(json));
  }
}
