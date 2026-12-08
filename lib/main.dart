import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/movie_provider.dart';
import 'providers/quote_provider.dart';
import 'screens/home_screen.dart'; // ADICIONA ESTE IMPORT

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MovieProvider()),
        ChangeNotifierProvider(create: (_) => QuoteProvider()),
      ],
      child: const MovieTrackerApp(),
    ),
  );
}

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Movie Tracker',
      debugShowCheckedModeBanner: false, // Tira a fita chata de "DEBUG"
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        primaryColor: Colors.indigo,
        useMaterial3: true,
      ),
      home: const HomeScreen(), // ATUALIZA AQUI!
    );
  }
}
