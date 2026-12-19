import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/movie.dart';
import '../../providers/data_provider.dart';
import '../../utils/constants.dart';
import '../../utils/error_messages.dart';
import '../../widgets/specific/movie_card.dart';
import '../../widgets/common/quote_banner.dart';
import '../form/add_edit_screen.dart';
import '../detail/movie_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../quotes/quotes_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Pede confirmação e marca todos os filmes do utilizador como "Visto".
  Future<void> _markAllAsWatched(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Marcar todos como vistos?'),
        content: const Text(
          'Todos os teus filmes passam para o estado "Visto", incluindo os '
          'que não aparecem com o filtro atual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Marcar todos'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final provider = context.read<DataProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final (result, count) = await provider.markAllAsWatched();

    final marcados = count == 1
        ? '1 filme marcado como visto'
        : '$count filmes marcados como vistos';
    switch (result) {
      case OperationResult.success:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? 'Todos os filmes já estavam marcados como vistos.'
                  : '$marcados.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      case OperationResult.pending:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Sem ligação ao servidor. Alteração guardada no dispositivo '
              '($marcados), será sincronizada quando houver ligação.',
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
    // TODO: done!! - Observar alterações do Provider para atualizar a ordenação
    final dataProvider = context.watch<DataProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Movie Library 🎬'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          // TODO: done!! - Botão para alternar ordenação por rating (Crescente / Decrescente)
          IconButton(
            tooltip: dataProvider.sortDescending
                ? 'Ordenar por Rating: Crescente'
                : 'Ordenar por Rating: Decrescente',
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, color: Colors.amber, size: 20),
                Icon(
                  dataProvider.sortDescending
                      ? Icons.arrow_downward
                      : Icons.arrow_upward,
                  size: 20,
                ),
              ],
            ),
            onPressed: () {
              dataProvider.toggleSortOrder();
            },
          ),
          IconButton(
            tooltip: 'Marcar todos como vistos',
            icon: const Icon(Icons.done_all),
            onPressed: dataProvider.isLoading
                ? null
                : () => _markAllAsWatched(context),
          ),
          IconButton(
            tooltip: 'Perfil',
            icon: const Icon(Icons.account_circle),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // API externa: citação do dia (QuoteProvider) e acesso às citações.
          QuoteBanner(
            onShowAll: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QuotesScreen()),
              );
            },
          ),

          _StatusFilterBar(
            selected: dataProvider.statusFilter,
            onSelected: dataProvider.setStatusFilter,
          ),

          // Lista de filmes do Firebase
          Expanded(
            child: dataProvider.moviesStream == null
                // Ainda sem utilizador no DataProvider (dura um instante).
                ? const Center(child: CircularProgressIndicator())
                : StreamBuilder<List<Movie>>(
                    // A key muda com o utilizador: o StreamBuilder começa do
                    // zero e não mostra os filmes da sessão anterior.
                    key: ValueKey(dataProvider.uid),
                    stream: dataProvider.moviesStream,
                    builder: (context, snapshot) => _buildMovieList(
                      context,
                      snapshot,
                      dataProvider.statusFilter,
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddEditScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildMovieList(
    BuildContext context,
    AsyncSnapshot<List<Movie>> snapshot,
    String? statusFilter,
  ) {
    // Ao trocar de Stream (ordenação ou filtro) o StreamBuilder mantém os
    // dados anteriores: só mostra o indicador se ainda não houver nenhuma
    // lista para apresentar.
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            friendlyErrorMessage(snapshot.error!, 'carregar os filmes'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (!snapshot.hasData || snapshot.data!.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.movie_creation_outlined,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              statusFilter == null
                  ? 'Nenhum filme adicionado ainda.'
                  : 'Nenhum filme no estado "$statusFilter".',
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
            if (statusFilter == null) const Text('Clica no + para começares!'),
          ],
        ),
      );
    }

    final movies = snapshot.data!;
    // Com o limit da consulta, uma lista cheia pode ter mais filmes por trás.
    final reachedLimit = movies.length >= moviesQueryLimit;

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: movies.length + (reachedLimit ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == movies.length) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 88, top: 4),
            child: Text(
              'A mostrar os primeiros $moviesQueryLimit filmes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          );
        }
        final movie = movies[index];
        return MovieCard(
          movie: movie,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => MovieDetailScreen(movie: movie),
              ),
            );
          },
        );
      },
    );
  }
}

/// Filtro por estado: Todos, Quero ver, A ver e Visto.
class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.selected, required this.onSelected});

  /// Estado selecionado (`null` = Todos).
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = <String?>[null, ...movieStatuses];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          for (final status in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(status ?? 'Todos'),
                selected: status == selected,
                onSelected: (_) => onSelected(status),
              ),
            ),
        ],
      ),
    );
  }
}
