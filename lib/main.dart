import 'package:copro_mobile_app/screens/auth/login_page.dart';
import 'package:copro_mobile_app/screens/home/admin_home_page.dart';
import 'package:copro_mobile_app/screens/home/home_page.dart';
import 'package:copro_mobile_app/screens/splash_screen.dart';
import 'package:copro_mobile_app/theme/app_theme.dart';
import 'package:copro_mobile_app/utils/theme.dart' hide AppTheme;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('✅ Firebase initialisé avec succès');
  } catch (e) {
    print('❌ Erreur Firebase: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SyndiPRO',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginPage(),
        '/home': (context) => const HomePage(),
        '/admin': (context) => const AdminHomePage(),
      },
    );
  }
}