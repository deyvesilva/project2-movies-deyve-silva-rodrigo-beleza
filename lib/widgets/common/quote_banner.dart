import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/quote_provider.dart';
import '../../utils/app_theme.dart';

/// Faixa com a citação do dia (API ZenQuotes), o botão "Nova citação" e o
/// botão para abrir a lista de citações.
///
/// O fundo é o `primaryContainer` do tema, e o texto e os ícones usam o
/// `onPrimaryContainer`, para terem contraste nos temas claro e escuro.
class QuoteBanner extends StatelessWidget {
  const QuoteBanner({super.key, this.onShowAll});

  /// Abre a lista de citações (botão "Ver citações"). Sem ele, o botão não
  /// aparece.
  final VoidCallback? onShowAll;

  static String _label(QuoteSource source) {
    switch (source) {
      case QuoteSource.today:
        return 'Citação do dia';
      case QuoteSource.random:
        return 'Citação aleatória';
      case QuoteSource.cached:
        return 'Citação guardada';
      case QuoteSource.fallback:
        return 'Modo offline';
    }
  }

  @override
  Widget build(BuildContext context) {
    final quoteProvider = context.watch<QuoteProvider>();
    final scheme = Theme.of(context).colorScheme;
    final foreground = scheme.onPrimaryContainer;
    final quote = quoteProvider.currentQuote;
    final isLoading = quoteProvider.isLoading;
    final error = quoteProvider.errorMessage;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: Column(
          children: [
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: LinearProgressIndicator(),
              )
            else ...[
              Text(
                _label(quoteProvider.source),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: Text(
                  '"${quote.text}"\n- ${quote.author}',
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Text(
                    error,
                    style: TextStyle(
                      fontSize: 12,
                      color: StatusColors.of(context).warning,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
            Row(
              children: [
                // Atribuição obrigatória da API gratuita da ZenQuotes.
                Expanded(
                  child: Text(
                    'Citações: zenquotes.io',
                    style: TextStyle(
                      fontSize: 11,
                      color: foreground.withValues(alpha: 0.75),
                    ),
                  ),
                ),
                if (onShowAll != null)
                  IconButton(
                    tooltip: 'Ver citações',
                    color: foreground,
                    icon: const Icon(Icons.format_quote, size: 20),
                    onPressed: onShowAll,
                  ),
                IconButton(
                  tooltip: 'Nova citação',
                  color: foreground,
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: isLoading ? null : quoteProvider.loadRandomQuote,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
