import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiService {
  static const Duration requestTimeout = Duration(seconds: 6);

  Future<String> fetchRandomQuote() async {
    try {
      // TODO: done!! - Print statement to track HTTP GET request
      print('ApiService: A pedir citação aleatória à ZenQuotes API...');
      // Timeout para não ficar indefinidamente à espera sem rede; o
      // TimeoutException cai no catch e é usada a citação offline.
      final response = await http
          .get(Uri.parse('https://zenquotes.io/api/random'))
          .timeout(requestTimeout);

      print('ApiService: Resposta HTTP ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final quote = data[0]['q'];
        final author = data[0]['a'];
        print('ApiService: Citação carregada de $author');
        return '"$quote"\n- $author';
      } else {
        throw Exception('Falha ao carregar citação da API');
      }
    } catch (e) {
      // TODO: done!! - Print statement to track API fallback
      print('ApiService Erro: $e (a usar citação offline)');
      return '"A vida é como um filme, escreve o teu próprio final."\n- Modo Offline';
    }
  }
}
