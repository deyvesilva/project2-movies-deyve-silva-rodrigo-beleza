import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/movie.dart';
import '../../models/quote.dart';
import '../../providers/data_provider.dart';
import '../../providers/quote_provider.dart';
import '../../utils/constants.dart';
import '../../utils/validators.dart';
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

  @override
  void initState() {
    super.initState();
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Citação inserida nas notas.'),
        duration: Duration(seconds: 2),
      ),
    );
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
          ElevatedButton(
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
    final messenger = ScaffoldMessenger.of(context);

    final movie = Movie(
      id: widget.movie?.id ?? '',
      title: _titleController.text.trim(),
      director: _directorController.text.trim(),
      genre: _genre,
      duration: int.tryParse(_durationController.text.trim()) ?? 0,
      status: _status,
      rating: _rating,
      notes: _notesController.text.trim(),
    );

    final result = isEditing
        ? await provider.updateMovie(movie)
        : await provider.addMovie(movie);

    if (!mounted) return;

    switch (result) {
      case OperationResult.success:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Alterações guardadas com sucesso!'
                  : 'Filme adicionado com sucesso!',
            ),
            backgroundColor: Colors.green,
          ),
        );
        // Devolve o filme guardado para o ecrã de detalhes se atualizar.
        Navigator.pop(context, movie);
      case OperationResult.pending:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Sem ligação ao servidor. As alterações ficaram guardadas '
                        'no dispositivo e serão sincronizadas quando houver ligação.'
                  : 'Sem ligação ao servidor. O filme ficou guardado no '
                        'dispositivo e será sincronizado quando houver ligação.',
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 6),
          ),
        );
        Navigator.pop(context, movie);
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
    final isEditing = widget.movie != null;
    final isLoading = context.watch<DataProvider>().isLoading;
    final quoteProvider = context.watch<QuoteProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Editar Filme' : 'Adicionar Filme'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                          child: ElevatedButton(
                            onPressed: _saveForm,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: Theme.of(context).primaryColor,
                              foregroundColor: Colors.white,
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
    );
  }
}
