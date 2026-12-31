
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:status_message_application/Home.dart';
import 'package:status_message_application/CompanyCode.dart';
import 'package:status_message_application/Login.dart';
import 'package:status_message_application/Register.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();


  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // デバッグ中はFirebase Emulatorに接続
  if (kDebugMode) {
    const host = '10.0.2.2';

    await FirebaseAuth.instance.useAuthEmulator(
      host,
      9099,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      8080,
    );

    FirebaseFunctions.instanceFor(
      region: 'asia-northeast1',
    ).useFunctionsEmulator(
      host,
      5001,
    );
    // Storage Emulator
    FirebaseStorage.instance.useStorageEmulator(
      host,
      9199,
    );
  }

  runApp(const StatusApp());
}

class StatusApp extends StatelessWidget {
  const StatusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        fontFamily: 'NotoSansJP',
      ),
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          debugPrint('認証状態: ${snapshot.data?.uid}'
          'UID: ${snapshot.data?.uid}, '
              'エラー: ${snapshot.error}',
          );

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          if (snapshot.hasError) {
            return const Scaffold(
              body: Center(
                child: Text('ログイン状態の取得に失敗しました'),
              ),
            );
          }

          final user = snapshot.data;

          // ログインしていない場合
          if (user == null) {
            return const LoginPage();
          }

          // ログイン済みならFirestoreからユーザー情報を取得
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .snapshots(),

            builder: (context, userSnapshot) {

              debugPrint('Firestore状態: ${userSnapshot.connectionState}');
              debugPrint('Firestoreエラー: ${userSnapshot.error}');

              if (userSnapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              if (userSnapshot.hasError) {
                return const Scaffold(
                  body: Center(
                    child: Text('ユーザー情報の取得に失敗しました'),
                  ),
                );
              }

              debugPrint('Firestoreデータ取得: ${userSnapshot.hasData}');
              debugPrint('ユーザードキュメント存在: ${userSnapshot.data?.exists}');
              debugPrint('ユーザー情報: ${userSnapshot.data?.data()}');


              if (!userSnapshot.hasData ||
                  !userSnapshot.data!.exists) {
                debugPrint('ユーザー情報なし：ログイン画面へ');
                return const LoginPage();
              }

              final userData = userSnapshot.data!.data()!;

              final companyId = userData['companyId'];

              if (companyId == null ||
                  companyId.toString().isEmpty) {

                debugPrint('会社IDなし：CompanyCodePageを表示');

                return const CompanyCodePage();
              }

              if (companyId == null ||
                  companyId.toString().isEmpty) {
                return const CompanyCodePage();
              }

              return HomePage();
            },
          );
        },
      ),
    );
  }
}
