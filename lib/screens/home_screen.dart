import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../providers/movie_provider.dart';
import '../utils/error_messages.dart';
import '../widgets/movie_card.dart';
import '../widgets/quote_banner.dart';
import 'add_edit_screen.dart';
import 'movie_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO: done!! - Observar alterações do Provider para atualizar a ordenação
    final movieProvider = context.watch<MovieProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Movie Library 🎬'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          // TODO: done!! - Botão para alternar ordenação por rating (Crescente / Decrescente)
          IconButton(
            tooltip: movieProvider.sortDescending
                ? 'Ordenar por Rating: Crescente'
                : 'Ordenar por Rating: Decrescente',
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, color: Colors.amber, size: 20),
                Icon(
                  movieProvider.sortDescending
                      ? Icons.arrow_downward
                      : Icons.arrow_upward,
                  size: 20,
                ),
              ],
            ),
            onPressed: () {
              movieProvider.toggleSortOrder();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Integração da API Externa (citação guardada no QuoteProvider)
          const QuoteBanner(),

          // Lista de filmes do Firebase
          Expanded(
            child: StreamBuilder<List<Movie>>(
              stream: movieProvider.moviesStream,
              builder: (context, snapshot) {
                // Ao trocar de Stream (mudança de ordenação) o StreamBuilder
                // mantém os dados anteriores: só mostra o indicador se ainda
                // não houver nenhuma lista para apresentar.
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        friendlyErrorMessage(
                          snapshot.error!,
                          'carregar os filmes',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.movie_creation_outlined,
                          size: 80,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Nenhum filme adicionado ainda.',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                        Text('Clica no + para começares!'),
                      ],
                    ),
                  );
                }

                final movies = snapshot.data!;

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: movies.length,
                  itemBuilder: (context, index) {
                    final movie = movies[index];
                    return MovieCard(
                      movie: movie,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                MovieDetailScreen(movie: movie),
                          ),
                        );
                      },
                    );
                  },
                );
              },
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
}
