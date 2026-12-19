/// Uma citação da API ZenQuotes: o texto e o autor.
class Quote {
  const Quote({required this.text, required this.author});

  final String text;
  final String author;

  /// Lê um elemento da resposta da ZenQuotes (`q` = texto, `a` = autor).
  /// Os outros campos (`h`, `i`, `c`, `date`) são ignorados.
  ///
  /// Lança [FormatException] se faltar o texto ou o autor.
  factory Quote.fromJson(Map<String, dynamic> json) {
    final text = json['q'];
    final author = json['a'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException('Citação sem texto (campo "q").');
    }
    if (author is! String || author.trim().isEmpty) {
      throw const FormatException('Citação sem autor (campo "a").');
    }
    return Quote(text: text.trim(), author: author.trim());
  }

  /// Formato guardado na cache local (o mesmo da API: `q` e `a`).
  Map<String, dynamic> toJson() => {'q': text, 'a': author};

  /// Texto pronto a inserir nas notas de um filme: `"texto" — autor`.
  String get formatted => '"$text" — $author';

  @override
  bool operator ==(Object other) =>
      other is Quote && other.text == text && other.author == author;

  @override
  int get hashCode => Object.hash(text, author);

  @override
  String toString() => formatted;
}
