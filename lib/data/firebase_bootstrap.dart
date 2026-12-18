import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// تهيئة Firebase لمشروع `cheezan-app` (نفس قاعدة بيانات CHIZEN).
///
/// تطبيق مدير القسم لا يعتمد على google-services.json إطلاقاً؛
/// تُمرَّر الإعدادات صراحةً على أندرويد وويندوز معاً.
abstract final class FirebaseBootstrap {
  static bool ready = false;
  static bool bundled = true;
  static String? error;

  static const FirebaseOptions fallbackOptions = FirebaseOptions(
    apiKey: 'AIzaSyC0Lux7QGw4sBCa69Cw8IDXyNw65I4xxx4',
    appId: '1:217459704853:android:e0072f259c1a368806ba1c',
    messagingSenderId: '217459704853',
    projectId: 'cheezan-app',
    storageBucket: 'cheezan-app.firebasestorage.app',
    authDomain: 'cheezan-app.firebaseapp.com',
    databaseURL: 'https://cheezan-app-default-rtdb.firebaseio.com',
  );

  static Future<bool> init() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: fallbackOptions);
      }
      ready = true;
      bundled = true;
      error = null;
      return true;
    } catch (e) {
      ready = false;
      error = e.toString();
      debugPrint('Firebase init failed: $e');
      return false;
    }
  }
}
