import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/movie.dart';
import '../../providers/data_provider.dart';
import '../../widgets/common/status_snack_bar.dart';
import '../../widgets/specific/movie_poster.dart';
import '../form/add_edit_screen.dart';

class MovieDetailScreen extends StatefulWidget {
  final Movie movie;

  const MovieDetailScreen({super.key, required this.movie});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  // Cópia local do filme: é substituída depois de uma edição guardada, para
  // que o ecrã não continue a mostrar os dados antigos.
  late Movie movie = widget.movie;

  Future<void> _openEdit() async {
    final updated = await Navigator.push<Movie>(
      context,
      MaterialPageRoute(builder: (context) => AddEditScreen(movie: movie)),
    );
    // null = edição cancelada: os detalhes ficam abertos e sem alterações.
    if (updated != null && mounted) {
      setState(() => movie = updated);
    }
  }

  Future<void> _confirmDeletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar Filme?'),
        content: Text(
          'Tens a certeza que queres apagar "${movie.title}" da tua biblioteca? Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = Provider.of<DataProvider>(context, listen: false);
    final snackBars = StatusSnackBars.of(context);
    final result = await provider.deleteMovie(movie);

    if (!mounted) return;

    switch (result) {
      case OperationResult.success:
        Navigator.pop(context);
        snackBars.info('Filme apagado com sucesso!');
      case OperationResult.pending:
        Navigator.pop(context);
        snackBars.warning(
          'Sem ligação ao servidor. O filme foi apagado no dispositivo e '
          'a alteração será sincronizada quando houver ligação.',
          duration: const Duration(seconds: 6),
        );
      case OperationResult.failure:
        snackBars.error(provider.errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<DataProvider>().isLoading;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do Filme'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit),
            onPressed: isLoading ? null : _openEdit,
          ),
          IconButton(
            tooltip: 'Apagar',
            icon: const Icon(Icons.delete),
            onPressed: isLoading ? null : _confirmDeletion,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sem poster, o ícone por omissão na cor principal.
                Center(
                  child: MoviePoster(
                    width: 160,
                    url: movie.posterUrl,
                    placeholderColor: scheme.primaryContainer,
                    placeholderIconColor: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 24),

                _buildDetailRow('Título', movie.title, isTitle: true),
                const Divider(),
                _buildDetailRow('Realizador', movie.director),
                const Divider(),
                _buildDetailRow(
                  'Género',
                  movie.genre.isNotEmpty ? movie.genre : 'Não definido',
                ),
                const Divider(),
                _buildDetailRow(
                  'Duração',
                  movie.duration > 0
                      ? '${movie.duration} minutos'
                      : 'Não definida',
                ),
                const Divider(),
                _buildDetailRow('Estado', movie.status),
                const Divider(),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Avaliação', style: _labelStyle(context)),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(
                          '${movie.rating} / 5.0',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                if (movie.notes.isNotEmpty) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  Text('Notas Pessoais', style: _labelStyle(context)),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      movie.notes,
                      style: const TextStyle(
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Estilo dos rótulos (Título, Realizador...): texto secundário com
  /// contraste nos dois temas.
  TextStyle _labelStyle(BuildContext context) => TextStyle(
    fontSize: 16,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  Widget _buildDetailRow(String label, String value, {bool isTitle = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: _labelStyle(context))),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontSize: isTitle ? 22 : 18,
                fontWeight: isTitle ? FontWeight.bold : FontWeight.w500,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
