import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/quote_provider.dart';

/// Faixa com a citação do dia, obtida da API ZenQuotes.
class QuoteBanner extends StatelessWidget {
  const QuoteBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final quoteProvider = context.watch<QuoteProvider>();
    final primary = Theme.of(context).primaryColor;

    // Integração da API Externa com FutureBuilder (o Future vem do Provider)
    return FutureBuilder<String>(
      future: quoteProvider.quoteFuture,
      builder: (context, snapshot) {
        final isLoading = snapshot.connectionState == ConnectionState.waiting;

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: primary.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: LinearProgressIndicator(),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Text(
                    snapshot.data ?? 'Bem-vindo à tua biblioteca!',
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Citações: zenquotes.io',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Nova citação',
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: isLoading ? null : quoteProvider.refreshQuote,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
