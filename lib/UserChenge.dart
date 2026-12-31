import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class Userchenge {

  final  FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  //ユーザー情報の取得
  Future<DocumentSnapshot<Map <String, dynamic>>>
      getUserinfo() async{
    final user = _auth.currentUser;

    if(user == null){
      throw Exception('ログインしていません');
    }

    return await _firestore
        .collection('users')
        .doc(user.uid)
        .get();
  }

  //メールアドレスの変更
  Future<void> updateEmail(String email)async{
    final user = _auth.currentUser;

    if(user == null){
      throw Exception('アカウントが見つかりません。');
    }

    await _firestore
         .collection('users')
         .doc(user.uid)
         .update({'email': email});
  }

  //ユーザーネームの変更
  Future<void> updateName(String name)async{
    final user = _auth.currentUser;

    if(user == null){
      throw Exception('アカウントが見つかりません。');
    }

    await  _firestore
         .collection('users')
         .doc(user.uid)
         .update({'username': name});
  }


  //アイコン設定
  Future<String> uploadProfileImage(File image) async{

    final user = _auth.currentUser;

    if(user == null){
      throw Exception("アカウントが見つかりません。");
    }

    final ref = _storage
        .ref()
        .child('profile_image')
        .child(user.uid)
        .child('profile.jpg');

    await ref.putFile(image);

    final imageUrl = await ref.getDownloadURL();

    await _firestore
        .collection('users')
        .doc(user.uid)
        .update({'profileImageUrl':imageUrl,});

    return imageUrl;

  }
}