import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/quote.dart';
import '../../providers/quote_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common/status_snack_bar.dart';

/// Lista do lote de 50 citações da ZenQuotes (guardado na cache durante 24
/// horas).
///
/// - Aberto a partir do formulário de um filme ([selectForNotes] `true`): um
///   toque numa citação fecha o ecrã e devolve-a ao formulário, que a
///   acrescenta às notas.
/// - Aberto a partir do ecrã principal (sem filme em edição): um toque mostra
///   a citação num diálogo, com a opção de a copiar.
class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key, this.selectForNotes = false});

  final bool selectForNotes;

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  @override
  void initState() {
    super.initState();
    // Só faz o pedido se o lote guardado não existir ou tiver mais de 24 h.
    // Depois do primeiro frame: o Provider não pode notificar durante o build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<QuoteProvider>().loadBatch();
    });
  }

  void _onTap(Quote quote) {
    if (widget.selectForNotes) {
      Navigator.pop(context, quote);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(quote.author),
        content: Text(
          '"${quote.text}"',
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final snackBars = StatusSnackBars.of(context);
              await Clipboard.setData(ClipboardData(text: quote.formatted));
              if (ctx.mounted) Navigator.pop(ctx);
              snackBars.info('Citação copiada.');
            },
            child: const Text('Copiar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)} às '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuoteProvider>();
    final quotes = provider.batch;
    final fetchedAt = provider.batchFetchedAt;
    final error = provider.batchErrorMessage;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selectForNotes ? 'Escolher citação' : 'Citações'),
      ),
      body: Column(
        children: [
          if (provider.isLoadingBatch) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              widget.selectForNotes
                  ? 'Toca numa citação para a acrescentar às notas do filme.'
                  : 'Toca numa citação para a ver. Puxa para baixo para '
                        'pedir um lote novo.',
              style: TextStyle(color: muted),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                quotes.isEmpty
                    ? error
                    : '$error A mostrar as citações guardadas.',
                style: TextStyle(color: StatusColors.of(context).warning),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => provider.loadBatch(force: true),
              child: quotes.isEmpty
                  ? _buildEmpty(provider)
                  : ListView.separated(
                      itemCount: quotes.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final quote = quotes[index];
                        return ListTile(
                          leading: const Icon(Icons.format_quote),
                          title: Text(quote.text),
                          subtitle: Text(quote.author),
                          trailing: widget.selectForNotes
                              ? const Icon(Icons.note_add_outlined)
                              : null,
                          onTap: () => _onTap(quote),
                        );
                      },
                    ),
            ),
          ),
          // Atribuição obrigatória da API gratuita da ZenQuotes.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                fetchedAt == null
                    ? 'Citações: zenquotes.io'
                    : 'Citações: zenquotes.io · obtidas a '
                          '${_formatDate(fetchedAt)}',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(QuoteProvider provider) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    // ListView para o RefreshIndicator também funcionar com a lista vazia.
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        if (provider.isLoadingBatch)
          Text(
            'A carregar citações...',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          )
        else ...[
          Icon(Icons.format_quote, size: 64, color: muted),
          const SizedBox(height: 8),
          Text(
            'Ainda não há citações guardadas.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: muted),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => provider.loadBatch(force: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ),
        ],
      ],
    );
  }
}
