import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://supabase.co',
    anonKey: 'placeholder-key',
  );

  runApp(const NbTokApp());
}

class NbTokApp extends StatelessWidget {
  const NbTokApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NB Tok',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF0F2F5),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1877F2),
          primary: const Color(0xFF1877F2),
        ),
        textTheme: GoogleFonts.interTextTheme(
          Theme.of(context).textTheme,
        ).apply(
          bodyColor: const Color(0xFF050505),
          displayColor: const Color(0xFF050505),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF1877F2),
          elevation: 0.5,
          titleTextStyle: TextStyle(
            color: Color(0xFF1877F2),
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
        ),
      ),
      home: const AuthScreen(),
    );
  }
}
