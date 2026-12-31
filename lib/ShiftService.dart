
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:status_message_application/CompanyService.dart';
import 'package:status_message_application/UserChenge.dart';

class Shiftservice {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final CompanyService _service = CompanyService();

  final Userchenge _userchenge = Userchenge();

  Future<String> _getCompanyId()async{
    final companyInfo = await _service.getMyCompanyInfo();

    return companyInfo.companyId;
  }

  Future <CollectionReference<Map<String, dynamic>>> _getShiftCollection()async{
    final companyId = await _getCompanyId();

    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('shifts');
  }

  Future<void> saveShift({
    required String uid,
    required String username,
    required DateTime date,
    required String startTime,
    required String endTime,
    required int breakTime,
  })async{
    final collection = await _getShiftCollection();

    final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final docId = '${dateKey}_$uid';

    await collection.doc(docId).set({
      'uid': uid,
      'username': username,
      'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day)),
      'dateKey': dateKey,
      'startTime': startTime,
      'endTime': endTime,
      'breakTime': breakTime,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<List<Shift>> getShift({required int year , required int month})async{
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month +1,1);
    final collection = await _getShiftCollection();


    final snapshot = await collection
        .where(
      'date',
      isGreaterThanOrEqualTo: Timestamp.fromDate(startDate),
    )
        .where(
      'date',
      isLessThan: Timestamp.fromDate(endDate),
    )
        .get();
    
    return snapshot.docs.map((map){
      return Shift(uid:  map.data()['uid'] as String, username: map.data()['username'] as String,
          date: (map.data()['date'] as Timestamp).toDate(),
          startTime: map.data()['startTime'] as String, endTime: map.data()['endTime'] as String,
          breakTime: map.data()['breakTime'] as int,
      );
      }).toList();
        

  }

  Future<List<ShiftMembers>> getCompanyMembers()async{
    final companyId = await _getCompanyId();

    final snapshot = await _firestore
        .collection('companies')
        .doc(companyId)
        .collection('members')
        .get();



    return snapshot.docs.map((doc){
      return ShiftMembers.fromMap(doc.id, doc.data(),
      );
      }).toList();
  }

  Future<String> getMyRole()async{
    final companyId = await _getCompanyId();
    final userUid = await _firebaseAuth.currentUser?.uid;

    final memberRef = _firestore
        .collection('companies')
        .doc(companyId)
        .collection('members')
        .doc(userUid);

    debugPrint('参照パス: ${memberRef.path}');

    final snapshot = await memberRef.get();

    debugPrint('存在: ${snapshot.exists}');
    debugPrint('データ: ${snapshot.data()}');


    debugPrint('Firebase Project ID: ${_firestore.app.options.projectId}');
    debugPrint('ログインUID: $userUid');
    debugPrint('取得companyId: $companyId');
    debugPrint('メンバードキュメント存在: ${snapshot.exists}');
    debugPrint('メンバー情報: ${snapshot.data()}');
    debugPrint('ドキュメント存在: ${snapshot.exists}');
    debugPrint('取得したデータ: ${snapshot.data()}');


    return snapshot.data()?['role']as String? ?? 'Member';

  }

  Future<void> saveShiftRequests({
    required List<DateTime> dates,
    required String startTime,
    required String endTime,
}) async{
    final user = _firebaseAuth.currentUser;
    final companyId = await _getCompanyId();

    if(user == null){
      throw Exception('アカウントが見つかりません');
    }
    final uid =user.uid;

    final collection = _firestore
        .collection('companies')
        .doc(companyId)
        .collection('shift_requests');

    final userSnapshot = await _userchenge.getUserinfo();
    final name = userSnapshot.data()?['username'] ?? '未設定';

    final batch = _firestore.batch();
    for(final date in dates) {
      final dateKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

      final docId = '${uid}_$dateKey';
      final docRef = collection.doc(docId);
      batch.set(docRef, {
        'uid': uid,
        'username': name,
        'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day)),
        'dateKey': dateKey,
        'startTime': startTime,
        'endTime': endTime,
        'submittedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> getMyShiftRequests()async{
    final user = _firebaseAuth.currentUser;

    if(user == null){
      throw Exception('ユーザーが見つかりません');
    }

    final companyId = await _getCompanyId();

    final snapshot = await _firestore
        .collection('companies')
        .doc(companyId)
        .collection('shift_requests')
        .where('uid', isEqualTo: user.uid)
        .get();

    return snapshot.docs;

  }

  String? get currentUid => _firebaseAuth.currentUser?.uid;
}

class ShiftMembers {
  const ShiftMembers({
    required this.uid,
    required this.username,
    required this.role,
});
  final String uid;
  final String username;
  final String role;

  factory ShiftMembers.fromMap(
      String uid,
      Map<String, dynamic> data,
      ){
    return ShiftMembers(uid: uid, username: data['username'] as String? ?? ''
        , role: data['role'] as String? ?? 'Member',
    );
  }
}

class Shift {
  const Shift({
    required this.uid,
    required this.username,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.breakTime,
  });

  final String uid;
  final String username;
  final DateTime date;
  final String startTime;
  final String endTime;
  final int breakTime;
}