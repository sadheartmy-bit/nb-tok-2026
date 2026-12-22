import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final supabaseUrl = Uri.https('kqyzwhfkxxojhzmpwone.supabase.co').toString();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: 'sb_publishable_T2OirKQm5b92Ny92so_jsA_gOgSPYQL',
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
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, snapshot) {
          final session = Supabase.instance.client.auth.currentSession;
          if (session != null) {
            return const HomeScreen();
          }
          return const AuthScreen();
        },
      ),
    );
  }
}
