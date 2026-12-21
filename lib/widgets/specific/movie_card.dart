import 'package:flutter/material.dart';

import '../../models/movie.dart';
import '../../utils/app_theme.dart';
import '../../utils/constants.dart';
import 'movie_poster.dart';

/// Cartão de um filme na lista do ecrã principal.
class MovieCard extends StatelessWidget {
  final Movie movie;
  final VoidCallback onTap;

  const MovieCard({super.key, required this.movie, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final duration = movie.duration > 0 ? ' • ${movie.duration} min' : '';
    final (background, foreground) = _statusColors(context, movie.status);

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        // Sem poster, o ícone por omissão tem a cor do estado.
        leading: MoviePoster(
          width: 50,
          url: movie.posterUrl,
          placeholderColor: background,
          placeholderIconColor: foreground,
          borderRadius: 6,
        ),
        title: Text(
          movie.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text('${movie.director}$duration\nEstado: ${movie.status}'),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.star, color: Colors.amber, size: 20),
            const SizedBox(height: 4),
            Text(
              movie.rating.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  /// Fundo e cor do ícone por omissão de cada estado, do tema atual: verde
  /// (Visto), cor principal (A ver) e laranja (Quero ver).
  static (Color, Color) _statusColors(BuildContext context, String status) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    switch (status) {
      case statusWatched:
        return (colors.success, colors.onSuccess);
      case statusWatching:
        return (scheme.primary, scheme.onPrimary);
      default:
        return (colors.warning, colors.onWarning);
    }
  }
}
