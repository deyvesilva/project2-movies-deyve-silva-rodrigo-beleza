import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Poster de um filme, com a proporção 2:3.
///
/// Mostra, por esta ordem: a imagem em memória [bytes] (pré-visualização no
/// formulário), a imagem do Storage [url], ou o ícone por omissão. Enquanto a
/// imagem do Storage carrega aparece um indicador; se falhar (sem rede, link
/// inválido ou ficheiro apagado) aparece um ícone de imagem partida e, nos
/// posters grandes, uma explicação.
class MoviePoster extends StatelessWidget {
  const MoviePoster({
    super.key,
    required this.width,
    this.url,
    this.bytes,
    this.placeholderColor,
    this.placeholderIconColor,
    this.borderRadius = 8,
  });

  final double width;
  final String? url;
  final Uint8List? bytes;

  /// Fundo e cor do ícone por omissão (por omissão, cores do tema).
  final Color? placeholderColor;
  final Color? placeholderIconColor;
  final double borderRadius;

  double get height => width * 1.5;

  /// A partir desta largura, o poster com erro mostra também o texto.
  static const double _showMessageFrom = 120;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Descodifica só os píxeis que se veem (poupa memória na lista).
    final cacheWidth = (width * MediaQuery.devicePixelRatioOf(context)).round();

    Widget child;
    final memory = bytes;
    final network = url;
    if (memory != null) {
      child = Image.memory(
        memory,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        errorBuilder: (context, _, _) => _error(context),
      );
    } else if (network != null) {
      child = Image.network(
        network,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        loadingBuilder: (context, image, progress) {
          if (progress == null) return image;
          return _placeholder(
            context,
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: progress.expectedTotalBytes == null
                    ? null
                    : progress.cumulativeBytesLoaded /
                          progress.expectedTotalBytes!,
              ),
            ),
          );
        },
        errorBuilder: (context, error, _) {
          print('MoviePoster: erro ao carregar o poster ($error).');
          return _error(context);
        },
      );
    } else {
      child = _placeholder(
        context,
        child: Icon(
          Icons.movie,
          size: width * 0.45,
          color: placeholderIconColor ?? scheme.onSurfaceVariant,
        ),
      );
    }

    return Semantics(
      label: memory != null || network != null
          ? 'Poster do filme'
          : 'Filme sem poster',
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(width: width, height: height, child: child),
      ),
    );
  }

  Widget _placeholder(BuildContext context, {required Widget child}) {
    return ColoredBox(
      color:
          placeholderColor ??
          Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(child: child),
    );
  }

  Widget _error(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return _placeholder(
      context,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, size: width * 0.35, color: color),
            if (width >= _showMessageFrom) ...[
              const SizedBox(height: 8),
              Text(
                'Não foi possível carregar o poster.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
