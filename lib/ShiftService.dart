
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

    return snapshot.docs
        .where((doc) {
      return doc.data()['status'] != 'DRAFT';
    })
        .map((map) {
      return Shift(
        uid: map.data()['uid'] as String,
        username: map.data()['username'] as String,
        date: (map.data()['date'] as Timestamp).toDate(),
        startTime: map.data()['startTime'] as String,
        endTime: map.data()['endTime'] as String,
        breakTime: map.data()['breakTime'] as int,
        profileImageUrl:
        map.data()['profileImageUrl'] as String?,
      );
    }).toList();
        

  }

  Future<List<ShiftMembers>> getCompanyMembers() async {
    final companyId = await _getCompanyId();

    debugPrint('===== メンバー取得開始 =====');

    final snapshot = await _firestore
        .collection('companies')
        .doc(companyId)
        .collection('members')
        .where('role', isEqualTo: 'MEMBER')
        .get();

    final members = await Future.wait(
      snapshot.docs.map((doc) async {
        // 会社のメンバー情報
        final memberData = doc.data();

        // ユーザー情報を取得
        final userDoc = await _firestore
            .collection('users')
            .doc(doc.id)
            .get();

        final userData = userDoc.data();

        return ShiftMembers.fromMap(
          doc.id,
          {
            ...memberData,
            'username': userData?['username'] ?? '名前未設定',
            'profileImageUrl': userData?['profileImageUrl'],
          },
        );
      }),
    );

    debugPrint('取得メンバー数: ${members.length}');

    for (final member in members) {
      debugPrint(
        'メンバー: ${member.username}, UID: ${member.uid}',
      );
    }

    return members;
  }

  Future<void> saveDraftShifts({
    required DateTime date,
    required List<Map<String, dynamic>> members,
  }) async {
    final collection = await _getShiftCollection();
    final batch = _firestore.batch();

    final dateKey =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    for (final member in members) {
      final uid = member['uid'] as String;

      final docRef = collection.doc('${dateKey}_$uid');

      batch.set(docRef, {
        'uid': uid,
        'username': member['username'],
        'profileImageUrl': member['profileImageUrl'],
        'date': Timestamp.fromDate(
          DateTime(date.year, date.month, date.day),
        ),
        'dateKey': dateKey,
        'startTime': member['startTime'],
        'endTime': member['endTime'],
        'breakTime': member['breakTime'],
        'status': 'DRAFT',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  Future<void> publishShifts({
    required DateTime date,
  }) async {
    final collection = await _getShiftCollection();

    final dateKey =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final snapshot = await collection
        .where('dateKey', isEqualTo: dateKey)
        .where('status', isEqualTo: 'DRAFT')
        .get();

    if (snapshot.docs.isEmpty) {
      throw Exception('仮登録されたシフトがありません');
    }

    final batch = _firestore.batch();

    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'status': 'CONFIRMED',
        'confirmedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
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
    required String type,
    String? startTime,
    String? endTime,
}) async{
    final user = _firebaseAuth.currentUser;
    final companyId = await _getCompanyId();

    if(user == null){
      throw Exception('アカウントが見つかりません');
    }

    if (type != 'OFF' && type != 'WORK') {
      throw Exception('希望の種類が正しくありません');
    }

    if (type == 'WORK' && (startTime == null || endTime == null)) {
      throw Exception('希望出勤の場合は勤務時間が必要です');
    }
    final uid =user.uid;

    final collection = _firestore
        .collection('companies')
        .doc(companyId)
        .collection('shift_requests');

    final userSnapshot = await _userchenge.getUserinfo();
    final name = userSnapshot.data()?['username'] ?? '未設定';

    final oldRequests = await collection
        .where('uid', isEqualTo: uid)
        .get();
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
        'type': type,
        'startTime': startTime,
        'endTime': endTime,
        'submittedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<List<ShiftRequest>> getMyShiftRequest()async{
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

    return snapshot.docs.map((doc){
      return ShiftRequest.fromMap(doc.data());
    }).toList();

  }
  // 特定メンバーのシフト削除
  Future<void> deleteMemberShift({
    required DateTime date,
    required String uid,
  }) async {
    final collection = await _getShiftCollection();

    final dateKey =
        '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    final docId = '${dateKey}_$uid';

    await collection.doc(docId).delete();
  }

  // 指定した日の仮登録シフトを取得
  Future<List<Shift>> getDraftShifts({
    required DateTime date,
  }) async {
    final collection = await _getShiftCollection();

    final dateKey =
        '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    final snapshot = await collection
        .where('dateKey', isEqualTo: dateKey)
        .where('status', isEqualTo: 'DRAFT')
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();

      return Shift(
        uid: data['uid'] as String,
        username: data['username'] as String? ?? '名前未設定',
        date: (data['date'] as Timestamp).toDate(),
        startTime: data['startTime'] as String? ?? '09:00',
        endTime: data['endTime'] as String? ?? '18:00',
        breakTime: data['breakTime'] as int? ?? 60,
        profileImageUrl: data['profileImageUrl'] as String?,
      );
    }).toList();
  }

  Future<List<ShiftRequest>> getAllShiftRequests()async{


    final companyId = await _getCompanyId();

    final snapshot = await _firestore
        .collection('companies')
        .doc(companyId)
        .collection('shift_requests')
        .get();

    return snapshot.docs.map((doc){
      return ShiftRequest.fromMap(doc.data());
    }).toList();

  }


  String? get currentUid => _firebaseAuth.currentUser?.uid;
}

class ShiftRequest {
  final String uid;
  final String username;
  final DateTime date;
  final String type;
  final String? startTime;
  final String? endTime;

  const ShiftRequest({
    required this.uid,
    required this.username,
    required this.date,
    required this.type,
    this.startTime,
    this.endTime,
  });
  factory ShiftRequest.fromMap(
      Map<String, dynamic> data,
      ) {
    return ShiftRequest(
      uid: data['uid'] as String,
      username: data['username'] as String,
      date: (data['date'] as Timestamp).toDate(),
      type: data['type'] as String,
      startTime: data['startTime'] as String?,
      endTime: data['endTime'] as String?,
    );
  }
}

class ShiftMembers {
  const ShiftMembers({
    required this.uid,
    required this.username,
    required this.role,
    this.profileImageUrl,
  });

  final String uid;
  final String username;
  final String role;
  final String? profileImageUrl;

  factory ShiftMembers.fromMap(
      String uid,
      Map<String, dynamic> data,
      ) {
    return ShiftMembers(
      uid: uid,
      username: data['username'] as String? ?? '名前未設定',
      role: data['role'] as String? ?? 'Member',
      profileImageUrl: data['profileImageUrl'] as String?,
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
    this.profileImageUrl,
  });

  final String uid;
  final String username;
  final DateTime date;
  final String startTime;
  final String endTime;
  final int breakTime;
  final String? profileImageUrl;
}