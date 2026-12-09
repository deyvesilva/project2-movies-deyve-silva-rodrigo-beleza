import 'package:flutter/material.dart';

import '../../models/movie.dart';
import '../../utils/constants.dart';

/// Cartão de um filme na lista do ecrã principal.
class MovieCard extends StatelessWidget {
  final Movie movie;
  final VoidCallback onTap;

  const MovieCard({super.key, required this.movie, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final duration = movie.duration > 0 ? ' • ${movie.duration} min' : '';

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          radius: 25,
          backgroundColor: _getStatusColor(movie.status),
          child: const Icon(Icons.movie, color: Colors.white),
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

  Color _getStatusColor(String status) {
    switch (status) {
      case statusWatched:
        return Colors.green;
      case statusWatching:
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }
}
