import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService{
  final FirebaseAuth _auth = FirebaseAuth.instance;

  //新規登録メソッド
  Future <UserCredential> signUp(String email, String password, String Username)async{

    final result = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    await FirebaseFirestore.instance
    .collection('users')
    .doc(result.user!.uid)
    .set({
      'username': Username,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return result;
  }

  //ログインメソッド
  Future <UserCredential> signIn(String email, String password){
    return _auth.signInWithEmailAndPassword(email: email, password: password);
}

  //ログアウトメソッド
  Future <void> signOut()=> _auth.signOut();

}