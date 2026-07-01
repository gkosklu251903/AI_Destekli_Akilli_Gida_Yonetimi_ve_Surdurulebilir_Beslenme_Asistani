import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;
import '../models/user.dart';
import '../database/db_helper.dart';

class UserProfileService {
  UserProfileService._();
  static final UserProfileService instance = UserProfileService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<User> loadAppUser(fa.User firebaseUser) async {
    // Önce yerel veritabanını dene
    final localData = await DatabaseHelper().getUser(firebaseUser.uid);
    if (localData != null) {
      return User.fromMap(localData);
    }

    // Yerelde yoksa Firestore'dan çek (varsa)
    try {
      final snap = await _db.collection('users').doc(firebaseUser.uid).get();
      if (snap.exists && snap.data() != null) {
        final user = User.fromFirestore(
          snap.data()!,
          firebaseUser.uid,
          firebaseUser.email ?? '',
        );
        // Yerel veritabanına da kaydet
        await DatabaseHelper().insertUser(user.toMap());
        return user;
      }
    } catch (e) {
      // Firebase hatası durumunda yerel boş kullanıcı dön
    }
    
    return User(uid: firebaseUser.uid, email: firebaseUser.email ?? '');
  }

  Future<User?> getProfile(String uid) async {
    // Önce yerel veritabanı
    final localData = await DatabaseHelper().getUser(uid);
    if (localData != null) {
      return User.fromMap(localData);
    }

    // Bulut (Firestore)
    try {
      final snap = await _db.collection('users').doc(uid).get();
      if (!snap.exists || snap.data() == null) return null;
      final data = snap.data()!;
      final user = User.fromFirestore(
        data,
        uid,
        data['email'] as String? ?? '',
      );
      // Yerel senkronizasyon
      await DatabaseHelper().insertUser(user.toMap());
      return user;
    } catch (e) {
      return null;
    }
  }

  Future<void> saveProfile(User user) async {
    // Önce yerel veritabanı (garanti çalışma)
    await DatabaseHelper().insertUser(user.toMap());

    // Sonra bulut (internet varsa)
    try {
      await _db.collection('users').doc(user.uid).set(
            user.toFirestoreMap(),
            SetOptions(merge: true),
          );
    } catch (e) {
      // Çevrimdışı modda hata görmezden gelinir
    }
  }

  Future<void> ensureEmailOnCreate(fa.User firebaseUser) async {
    final data = {'uid': firebaseUser.uid, 'email': firebaseUser.email ?? ''};
    await DatabaseHelper().insertUser(data);
    
    try {
      await _db.collection('users').doc(firebaseUser.uid).set(
        data,
        SetOptions(merge: true),
      );
    } catch (e) {}
  }
}
