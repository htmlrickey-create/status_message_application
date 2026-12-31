

import 'package:flutter/cupertino.dart';
import 'package:material_ui/material_ui.dart';
import 'package:status_message_application/ShiftService.dart';

class Shiftpage extends StatefulWidget {
  const Shiftpage({super.key});

  @override
  State<Shiftpage> createState() => _ShiftPageState();
}

class _ShiftPageState extends State<Shiftpage>{
  final Shiftservice _shiftservice = Shiftservice();

  String? role;
  bool isLoading = true;

  @override
  void initState(){
    super.initState();
    loadRole();
  }

  Future<void> loadRole()async{
    final myRole = await _shiftservice.getMyRole();

    debugPrint('画面で取得したrole: $myRole');

    if(!mounted)return;

    setState(() {
          role = myRole;
          isLoading = false;
        });
  }

  @override
    Widget build(BuildContext context) {
      if(isLoading){
        return const Center(
          child: CircularProgressIndicator(),
        );
      }
      if(role == 'ADMIN'){
        return const Center(
          child:  Text('管理者シフト作成画面'),);

      }else {
        return const Center(
          child: Text('一般閲覧者シフト画面'),
        );
      }

    }
}