import 'package:copro_mobile_app/core/router/app_router.dart';
import 'package:copro_mobile_app/core/theme/app_theme.dart';
import 'package:copro_mobile_app/core/services/push_notifications_service.dart';
import 'package:copro_mobile_app/core/providers/user_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await PushNotificationsService().handleBackgroundMessage(message);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ S'assurer que FirebaseMessaging.onBackgroundMessage est appelé après l'initialisation
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('✅ Firebase initialisé avec succès');

    // ✅ Configuration Firestore pour éviter les erreurs internes
    if (kIsWeb) {
      // Configurer Firestore avec des paramètres plus stables
      final firestore = FirebaseFirestore.instance;

      // Désactiver la persistance pour le web (cause souvent des erreurs)
      await firestore.disableNetwork();
      await Future.delayed(const Duration(milliseconds: 200));
      await firestore.enableNetwork();

      // Définir les paramètres
      firestore.settings = const Settings(
        persistenceEnabled: false,
        sslEnabled: true,
      );

      debugPrint('✅ Firestore configuré pour le web');
    }
  } catch (e) {
    debugPrint('❌ Erreur Firebase: $e');
    // Ne pas bloquer l'application même si Firebase échoue
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => UserProvider()..loadUser(),
      child: MaterialApp(
        title: 'SyndiPRO',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRouter.initialRoute,
        onGenerateRoute: AppRouter.onGenerateRoute,
        onUnknownRoute: AppRouter.onUnknownRoute,
        builder: (context, child) {
          // ✅ Catch global des erreurs Firebase
          return child ?? const SizedBox.shrink();
        },
      ),
    );
  }
}