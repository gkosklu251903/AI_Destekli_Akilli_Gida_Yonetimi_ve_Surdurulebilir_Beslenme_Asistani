// Firebase projesi: food-proje
// Gerçek apiKey / appId / messagingSenderId değerleri için:
//   flutterfire configure
// veya Firebase Console → Proje ayarları → Genel → Uygulamalarınız
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web için Firebase yapılandırılmadı.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Bu platform için DefaultFirebaseOptions tanımlı değil.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC9DdpaPzDFTBbCWnYxAmyGaYs4x_Ubh1o',
    appId: '1:970111712421:android:f972a9774a6af3062ca14c',
    messagingSenderId: '970111712421',
    projectId: 'food-proje',
    storageBucket: 'food-proje.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'REPLACE_ME',
    appId: 'REPLACE_ME',
    messagingSenderId: 'REPLACE_ME',
    projectId: 'food-proje',
    storageBucket: 'food-proje.firebasestorage.app',
    iosBundleId: 'com.example.foodTrackerApp',
  );
}
