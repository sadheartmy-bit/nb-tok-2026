import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'splash_screen.dart';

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
    final baseTextTheme = GoogleFonts.robotoTextTheme(
      Theme.of(context).textTheme,
    );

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
        textTheme: baseTextTheme.copyWith(
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
            color: const Color(0xFF050505),
            fontSize: 15.5,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
            color: const Color(0xFF050505),
            fontSize: 14.5,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF050505),
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF050505),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1877F2),
          elevation: 0.5,
          titleTextStyle: GoogleFonts.roboto(
            color: const Color(0xFF1877F2),
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
      ),
      home: NbSplashScreen(
        nextScreen: StreamBuilder<AuthState>(
          stream: Supabase.instance.client.auth.onAuthStateChange,
          builder: (context, snapshot) {
            final session = Supabase.instance.client.auth.currentSession;
            if (session != null) {
              return const HomeScreen();
            }
            return const AuthScreen();
          },
        ),
      ),
    );
  }
}
