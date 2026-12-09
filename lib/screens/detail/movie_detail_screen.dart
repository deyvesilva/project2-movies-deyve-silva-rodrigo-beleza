import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/movie.dart';
import '../../providers/data_provider.dart';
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = Provider.of<DataProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.deleteMovie(movie.id);

    if (!mounted) return;

    switch (result) {
      case OperationResult.success:
        Navigator.pop(context);
        messenger.showSnackBar(
          const SnackBar(content: Text('Filme apagado com sucesso!')),
        );
      case OperationResult.pending:
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            content: const Text(
              'Sem ligação ao servidor. O filme foi apagado no dispositivo e '
              'a alteração será sincronizada quando houver ligação.',
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 6),
          ),
        );
      case OperationResult.failure:
        messenger.showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<DataProvider>().isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do Filme'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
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
                Center(
                  child: Icon(
                    Icons.movie_filter,
                    size: 80,
                    color: Theme.of(context).primaryColor,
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
                    const Text(
                      'Avaliação',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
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
                  const Text(
                    'Notas Pessoais',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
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

  Widget _buildDetailRow(String label, String value, {bool isTitle = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),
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
