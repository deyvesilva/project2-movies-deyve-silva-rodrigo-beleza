import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/movie.dart';
import '../../models/quote.dart';
import '../../providers/data_provider.dart';
import '../../providers/quote_provider.dart';
import '../../utils/constants.dart';
import '../../utils/validators.dart';
import '../../services/poster_picker_service.dart';
import '../../services/storage_service.dart' show PosterUploadError;
import '../../utils/error_messages.dart';
import '../../widgets/common/status_snack_bar.dart';
import '../../widgets/specific/movie_poster.dart';
import '../quotes/quotes_screen.dart';

class AddEditScreen extends StatefulWidget {
  final Movie? movie;

  const AddEditScreen({super.key, this.movie});

  @override
  State<AddEditScreen> createState() => _AddEditScreenState();
}

class _AddEditScreenState extends State<AddEditScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _directorController;
  late TextEditingController _durationController;
  late TextEditingController _notesController;

  String _status = statusWantToWatch;
  String _genre = defaultMovieGenre;
  double _rating = 0.0;

  /// Poster novo, já comprimido, ainda por enviar (é enviado ao guardar).
  Uint8List? _newPoster;

  /// O utilizador removeu o poster que o filme tinha.
  bool _removePoster = false;

  /// A abrir a câmara/galeria ou a comprimir a imagem.
  bool _preparingPoster = false;

  /// Poster já guardado que continua a valer (nem trocado nem removido).
  String? get _currentPosterUrl =>
      _removePoster || _newPoster != null ? null : widget.movie?.posterUrl;

  bool get _hasPoster => _newPoster != null || _currentPosterUrl != null;

  @override
  void initState() {
    super.initState();
    // Android: se a app foi fechada enquanto a câmara estava aberta, a foto
    // tirada fica disponível ao voltar.
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostPhoto());
    _titleController = TextEditingController(text: widget.movie?.title ?? '');
    _directorController = TextEditingController(
      text: widget.movie?.director ?? '',
    );
    _durationController = TextEditingController(
      text: widget.movie?.duration != null && widget.movie!.duration > 0
          ? widget.movie!.duration.toString()
          : '',
    );
    _notesController = TextEditingController(text: widget.movie?.notes ?? '');

    if (widget.movie != null) {
      if (movieStatuses.contains(widget.movie!.status)) {
        _status = widget.movie!.status;
      }
      _rating = widget.movie!.rating;
      if (movieGenres.contains(widget.movie!.genre)) {
        _genre = widget.movie!.genre;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _directorController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Acrescenta [quote] (com o autor) ao fim das notas, numa linha nova.
  void _appendQuoteToNotes(Quote quote) {
    final current = _notesController.text.trimRight();
    final text = current.isEmpty
        ? quote.formatted
        : '$current\n${quote.formatted}';
    _notesController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    StatusSnackBars.of(
      context,
    ).info('Citação inserida nas notas.', duration: const Duration(seconds: 2));
  }

  /// Abre o ecrã de citações em modo de escolha e insere a escolhida.
  Future<void> _pickQuoteForNotes() async {
    final quote = await Navigator.push<Quote>(
      context,
      MaterialPageRoute(
        builder: (_) => const QuotesScreen(selectForNotes: true),
      ),
    );
    if (quote != null && mounted) _appendQuoteToNotes(quote);
  }

  Future<void> _recoverLostPhoto() async {
    if (!mounted) return;
    final snackBars = StatusSnackBars.of(context);
    final result = await context.read<PosterPickerService>().recoverLostPhoto();
    if (result == null || !mounted) return;
    final bytes = result.bytes;
    if (bytes != null) {
      setState(() {
        _newPoster = bytes;
        _removePoster = false;
      });
      snackBars.info(
        'Recuperámos a foto tirada antes de a app ser reiniciada. Confirma o '
        'poster antes de guardar.',
      );
    } else if (result.error != PosterPickError.cancelled) {
      snackBars.error(posterPickErrorMessage(result.error!));
    }
  }

  /// Pergunta se o poster vem da câmara ou da galeria e prepara-o.
  Future<void> _choosePoster() async {
    final source = await showModalBottomSheet<PosterSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.pop(ctx, PosterSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.pop(ctx, PosterSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picker = context.read<PosterPickerService>();
    final snackBars = StatusSnackBars.of(context);
    setState(() => _preparingPoster = true);
    final result = await picker.pick(source);
    if (!mounted) return;
    setState(() {
      _preparingPoster = false;
      final bytes = result.bytes;
      if (bytes != null) {
        _newPoster = bytes;
        _removePoster = false;
      }
    });

    final error = result.error;
    if (error == null) return;
    if (error == PosterPickError.cancelled) {
      snackBars.info(posterPickErrorMessage(error));
    } else {
      snackBars.error(posterPickErrorMessage(error));
    }
  }

  void _onRemovePoster() {
    setState(() {
      _newPoster = null;
      // Só há algo a apagar se o filme já tinha poster.
      _removePoster = widget.movie?.hasPoster ?? false;
    });
  }

  /// O upload do poster falhou: propõe guardar o filme sem o poster novo.
  Future<bool> _askSaveWithoutPoster(PosterUploadError error) async {
    final keepsOld = widget.movie?.hasPoster == true && !_removePoster;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          error == PosterUploadError.noConnection
              ? Icons.wifi_off
              : Icons.cloud_off,
        ),
        title: const Text('Poster não enviado'),
        content: Text(
          '${posterUploadErrorMessage(error)}\n\n'
          '${keepsOld ? 'Podes guardar o filme agora com o poster que já tinha' : 'Podes guardar o filme agora sem poster'} '
          'e acrescentar o novo mais tarde, a editar o filme.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar sem o poster'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  // Pede confirmação antes de guardar as alterações a um filme existente.
  Future<bool> _confirmEdit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar alterações?'),
        content: Text(
          'Queres guardar as alterações a "${_titleController.text.trim()}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _saveForm() async {
    if (!_formKey.currentState!.validate()) return;

    final isEditing = widget.movie != null;
    if (isEditing && !await _confirmEdit()) return;
    if (!mounted) return;

    final provider = Provider.of<DataProvider>(context, listen: false);
    // Guardado antes do pop: a SnackBar continua visível no ecrã anterior.
    final snackBars = StatusSnackBars.of(context);

    final movie = Movie(
      id: widget.movie?.id ?? '',
      title: _titleController.text.trim(),
      director: _directorController.text.trim(),
      genre: _genre,
      duration: int.tryParse(_durationController.text.trim()) ?? 0,
      status: _status,
      rating: _rating,
      notes: _notesController.text.trim(),
      // O poster atual: o DataProvider decide o que fazer com ele.
      posterUrl: widget.movie?.posterUrl,
      posterPath: widget.movie?.posterPath,
    );

    final newPoster = _newPoster;
    final withoutNewPoster = _removePoster
        ? const PosterEdit.remove()
        : const PosterEdit.keep();
    var save = await provider.saveMovie(
      movie,
      poster: newPoster != null
          ? PosterEdit.replace(newPoster)
          : withoutNewPoster,
    );

    // O upload falhou (por exemplo, sem rede): nada foi guardado.
    final posterError = save.posterError;
    if (posterError != null) {
      if (!mounted) return;
      if (posterError == PosterUploadError.canceled ||
          !await _askSaveWithoutPoster(posterError)) {
        // Fica no formulário, com o poster escolhido, para tentar de novo.
        return;
      }
      save = await provider.saveMovie(movie, poster: withoutNewPoster);
    }
    if (!mounted) return;

    final noPoster = posterError != null
        ? ' O poster não foi enviado: podes acrescentá-lo mais tarde, a '
              'editar o filme.'
        : '';
    switch (save.result) {
      case OperationResult.success:
        final done = isEditing
            ? 'Alterações guardadas com sucesso!'
            : 'Filme adicionado com sucesso!';
        if (posterError == null) {
          snackBars.success(done);
        } else {
          snackBars.warning(
            '$done$noPoster',
            duration: const Duration(seconds: 6),
          );
        }
        // Devolve o filme guardado para o ecrã de detalhes se atualizar.
        Navigator.pop(context, save.movie);
      case OperationResult.pending:
        final pending = isEditing
            ? 'Sem ligação ao servidor. As alterações ficaram guardadas no '
                  'dispositivo e serão sincronizadas quando houver ligação.'
            : 'Sem ligação ao servidor. O filme ficou guardado no '
                  'dispositivo e será sincronizado quando houver ligação.';
        snackBars.warning(
          '$pending$noPoster',
          duration: const Duration(seconds: 6),
        );
        Navigator.pop(context, save.movie);
      case OperationResult.failure:
        snackBars.error(provider.errorMessage);
    }
  }

  Widget _buildPosterSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final String hint;
    if (_newPoster != null) {
      hint = 'Poster novo: é enviado quando guardares o filme.';
    } else if (_removePoster) {
      hint = 'O poster é removido quando guardares o filme.';
    } else if (_hasPoster) {
      hint = 'Poster atual.';
    } else {
      hint = 'Sem poster. Podes tirar uma foto ou escolher uma imagem.';
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            MoviePoster(width: 100, bytes: _newPoster, url: _currentPosterUrl),
            if (_preparingPoster) const CircularProgressIndicator(),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Poster', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                _preparingPoster ? 'A preparar a imagem...' : hint,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _preparingPoster ? null : _choosePoster,
                icon: const Icon(Icons.add_a_photo),
                label: Text(_hasPoster ? 'Trocar poster' : 'Escolher poster'),
              ),
              if (_hasPoster)
                TextButton.icon(
                  onPressed: _preparingPoster ? null : _onRemovePoster,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remover poster'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Por cima do formulário enquanto guarda: progresso do upload do poster
  /// (snapshotEvents) ou da gravação do filme.
  Widget _buildBusyOverlay(BuildContext context, DataProvider provider) {
    final progress = provider.posterUploadProgress;
    return Stack(
      children: [
        const ModalBarrier(dismissible: false, color: Colors.black38),
        Center(
          child: Card(
            margin: const EdgeInsets.all(32),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (progress != null) ...[
                    Text(
                      'A enviar o poster... ${(progress * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 220,
                      child: LinearProgressIndicator(value: progress),
                    ),
                  ] else ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      'A guardar o filme...',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.movie != null;
    final provider = context.watch<DataProvider>();
    final busy = provider.isLoading || provider.isUploadingPoster;
    final quoteProvider = context.watch<QuoteProvider>();

    return PopScope(
      // Não sai a meio do upload ou da gravação.
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? 'Editar Filme' : 'Adicionar Filme'),
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPosterSection(context),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Título do Filme *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.movie),
                      ),
                      validator: (value) =>
                          validateRequired(value, 'Por favor, insere o título'),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _directorController,
                      decoration: const InputDecoration(
                        labelText: 'Realizador *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (value) => validateRequired(
                        value,
                        'Por favor, insere o realizador',
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            initialValue: _genre,
                            decoration: const InputDecoration(
                              labelText: 'Género',
                              border: OutlineInputBorder(),
                            ),
                            items: movieGenres.map((genre) {
                              return DropdownMenuItem(
                                value: genre,
                                child: Text(genre),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) setState(() => _genre = value);
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: _durationController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Minutos',
                              border: OutlineInputBorder(),
                              errorMaxLines: 2,
                            ),
                            validator: validateDuration,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Estado de Visualização',
                        border: OutlineInputBorder(),
                      ),
                      items: movieStatuses.map((status) {
                        return DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _status = value);
                      },
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      'Avaliação Pessoal (Estrelas):',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Slider(
                      value: _rating,
                      min: 0,
                      max: 5,
                      divisions: 10,
                      label: _rating.toStringAsFixed(1),
                      activeColor: Colors.amber,
                      onChanged: (value) => setState(() => _rating = value),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _notesController,
                      minLines: 3,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        labelText: 'Notas Pessoais',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                    // API externa: citações da ZenQuotes nas notas.
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: quoteProvider.isLoading
                              ? null
                              : () => _appendQuoteToNotes(
                                  quoteProvider.currentQuote,
                                ),
                          icon: const Icon(Icons.format_quote),
                          label: const Text('Inserir citação nas notas'),
                        ),
                        TextButton.icon(
                          onPressed: _pickQuoteForNotes,
                          icon: const Icon(Icons.list),
                          label: const Text('Escolher outra'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            // Sai sem guardar nada.
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: FilledButton(
                            onPressed: _saveForm,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: const Text(
                              'Guardar Filme',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // O formulário fica por baixo (não perde nada se falhar).
            if (busy) _buildBusyOverlay(context, provider),
          ],
        ),
      ),
    );
  }
}
