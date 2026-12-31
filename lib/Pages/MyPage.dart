import 'dart:developer';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:status_message_application/CompanyService.dart';
import 'package:status_message_application/UserChenge.dart';
import 'package:status_message_application/Service.dart';

class MyPage extends StatefulWidget {
  const MyPage({super.key});

  @override
  State<MyPage> createState() => _MyPageState();
}

class _MyPageState extends State<MyPage> {
  CompanyInfo? _companyInfo;

  final Userchenge _userchenge = Userchenge();
  final AuthService _service = AuthService();

  Map<String, dynamic>? _userData;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  //SignOut
  Future<void> _logout() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('ログアウト'),
          content: const Text('ログアウトしますか？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('ログアウト'),
            ),
          ],
        );
      },
    );

    if (result != true) return;

    try {
      await _service.signOut();
      debugPrint('ログアウト成功');
    } catch (e) {
      debugPrint('ログアウトエラー: $e');
    }
  }

  // ユーザー情報の取得
  Future<void> _loadUser() async {
    try {
      final snapshot = await _userchenge.getUserinfo();

      final companyInfo =
      await CompanyService().getMyCompanyInfo();

      if (!mounted) return;

      setState(() {
        _userData = snapshot.data();
        _companyInfo = companyInfo;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }

  // ユーザーネームの変更
  Future<void> _editName() async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return EditNameDialog(
          initialName: _userData?['username'] ?? '',
        );
      },
    );

    if (!mounted || result == null || result.isEmpty) return;

    try {
      await _userchenge.updateName(result);
      await _loadUser();
    } catch (e) {
      debugPrint('ユーザーネーム変更エラー: $e');
    }
  }

  // メールアドレスの変更
  Future<void> _editEmail() async {
    final EmailController = TextEditingController(
      text: _userData?['email'] ?? '',
    );

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('メールアドレスの変更'),
          content: TextField(
            controller: EmailController,
            decoration: const InputDecoration(
              hintText: '例: ooooo@iiii.com',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  EmailController.text.trim(),
                );
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );

    EmailController.dispose();

    if (result == null || result.isEmpty) return;

    try {
      await _userchenge.updateEmail(result);
      await _loadUser();
    } catch (e) {
      debugPrint('メールアドレス変更エラー: $e');
    }
  }

  // アイコン画像選択
  Future<void> _selectImage() async {
    debugPrint('画像選択ボタンが押されました');

    final picker = ImagePicker();

    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1200,
    );

    if (image == null) return;

    try {
      await _userchenge.uploadProfileImage(
        File(image.path),
      );

      await _loadUser();
    } catch (e) {
      debugPrint('画像アップロードに失敗しました。: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_userData == null) {
      return const Center(
        child: Text('アカウントが見つかりません。'),
      );
    }

    final name = _userData!['username'] ?? '未設定';
    final email = _userData!['email'] ?? '未設定';
    final imageUrl = _userData!['profileImageUrl'];

    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        child: Stack(
          children: [

            // メインコンテンツ
            SingleChildScrollView(
              padding: const EdgeInsets.all(24),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  const Text(
                    'マイページ',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 35),

                  // プロフィール画像
                  Center(
                    child: GestureDetector(
                      onTap: _selectImage,
                      child: CircleAvatar(
                        radius: 80,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage:
                        imageUrl != null && imageUrl.isNotEmpty
                            ? NetworkImage(imageUrl)
                            : null,
                        child: imageUrl == null || imageUrl.isEmpty
                            ? const Icon(
                          Icons.person_outline,
                          size: 56,
                          color: Colors.white,
                        )
                            : null,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // プロフィール画像変更
                  Center(
                    child: TextButton(
                      onPressed: _selectImage,
                      child: const Text('プロフィール画像を変更'),
                    ),
                  ),

                  const SizedBox(height: 60),

                  // アカウント情報
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 12),
                          child: Text(
                            'アカウント情報',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),

                        const SizedBox(height: 15),

                        ListTile(
                          title: const Text(
                            '名前',
                            style: TextStyle(color: Colors.white,
                            fontSize: 18),
                          ),
                          subtitle: Text(
                            name,
                            style: const TextStyle(color: Colors.white),
                          ),
                          trailing: const Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                          ),
                          onTap: _editName,
                        ),

                        ListTile(
                          title: const Text(
                            'Email',
                            style: TextStyle(color: Colors.white,
                            fontSize: 18),
                          ),
                          subtitle: Text(
                            email,
                            style: const TextStyle(color: Colors.white),
                          ),
                          trailing: const Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                          ),
                          onTap: _editEmail,
                        ),

                        const Divider(color: Colors.white24),

                        ListTile(
                          title: const Text(
                            '参加トークグループ',
                            style: TextStyle(color: Colors.white,
                            fontSize: 18),
                          ),
                          subtitle: Text(
                            _companyInfo?.companyName ?? '取得エラー',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        Align(
                          alignment: AlignmentGeometry.bottomRight,
                          child: IconButton(onPressed: _logout, icon: Icon(Icons.logout,size: 25,color: Colors.white),
                    ),
                  ),
              ],
            ),
            ),
          ],
        ),
      ),
      ],
        ),
      )
    );
  }
}

// 名前変更
class EditNameDialog extends StatefulWidget {
  final String initialName;

  const EditNameDialog({
    super.key,
    required this.initialName,
  });

  @override
  State<EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(
      text: widget.initialName,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('名前を変更'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(
          hintText: '変更後の名前を入力してください',
          hintStyle: TextStyle(fontSize: 10),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('キャンセル'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(
              context,
              _controller.text.trim(),
            );
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
