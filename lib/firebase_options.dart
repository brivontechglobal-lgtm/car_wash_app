import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static bool get isWebConfigured => kIsWeb;

  static FirebaseOptions? get currentPlatform {
    if (kIsWeb) {
      return const FirebaseOptions(
        apiKey: 'AIzaSyAiNroLA9apxSVfD7RZVlLRVaex-fWp2jw',
        appId: '1:557164960500:web:3941c50b4d114460a2dca1',
        messagingSenderId: '557164960500',
        projectId: 'car-wash-app-e3e06',
        authDomain: 'car-wash-app-e3e06.firebaseapp.com',
        storageBucket: 'car-wash-app-e3e06.firebasestorage.app',
        measurementId: 'G-5VFF7VSLNV',
      );
    }
    return null;
  }
}
