import 'dart:async';
import 'package:flutter/material.dart';

class NbSplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const NbSplashScreen({super.key, required this.nextScreen});

  @override
  State<NbSplashScreen> createState() => _NbSplashScreenState();
}

class _NbSplashScreenState extends State<NbSplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => widget.nextScreen),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Center(
              child: Image.asset(
                'image_dde703ea.jpg',
                width: 190,
                height: 190,
                fit: BoxFit.contain,
              ),
            ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.only(bottom: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'from',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF65676B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'NB Global',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF1877F2),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
