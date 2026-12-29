import 'package:cloud_functions/cloud_functions.dart';

class CompanyInfo {
  const CompanyInfo({
    required this.companyId,
    required this.companyName,
    this.joinCode,
    this.isCreator = false,
  });

  final String companyId;
  final String companyName;
  final String? joinCode;
  final bool isCreator;

  factory CompanyInfo.fromMap(Map<String, dynamic> data) {
    return CompanyInfo(
      companyId: data['companyId'] as String? ?? '',
      companyName: data['companyName'] as String? ?? '',
      joinCode: data['joinCode'] as String?,
      isCreator: data['isCreator'] as bool? ?? false,
    );
  }
}

class CompanyService {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'asia-northeast1');

  Future<CompanyInfo> createCompany(String companyName) async {
    final callable = _functions.httpsCallable('createCompany');
    final result = await callable.call({'companyName': companyName});
    return CompanyInfo.fromMap(Map<String, dynamic>.from(result.data));
  }

  Future<CompanyInfo> getMyCompanyInfo() async {
    final callable = _functions.httpsCallable('getMyCompanyInfo');
    final result = await callable.call();
    return CompanyInfo.fromMap(Map<String, dynamic>.from(result.data));
  }

  Future<CompanyInfo> joinCompany(String code) async {
    final callable = _functions.httpsCallable('joinCompany');
    final result = await callable.call({'code': code});
    return CompanyInfo.fromMap(Map<String, dynamic>.from(result.data));
  }

  Future<String> createJoinCode() async {
    final callable = _functions.httpsCallable('createJoinCode');
    final result = await callable.call();
    final data = Map<String, dynamic>.from(result.data);
    return data['code'] as String;
  }
}
