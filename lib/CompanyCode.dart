import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:status_message_application/CompanyService.dart';
import 'package:status_message_application/Home.dart';
import 'package:status_message_application/NewCodePage.dart';

class CompanyCodePage extends StatefulWidget {
  const CompanyCodePage({super.key});

  @override
  State<CompanyCodePage> createState() => _CompanyCodePageState();
}

class _CompanyCodePageState extends State<CompanyCodePage> {
  final TextEditingController codeController = TextEditingController();
  final CompanyService _companyService = CompanyService();
  bool isLoading = false;

  Future<void> joinTalk() async {
    final code = codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('参加コードを入力してください。')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      await _companyService.joinCompany(code);
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'not-found' => '参加コードが見つかりません。コードを確認してください。',
        'invalid-argument' => '参加コードの形式を確認してください。',
        'failed-precondition' => error.message ?? '現在のグループから先に退出してください。',
        _ => error.message ?? 'グループに参加できませんでした。',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('グループに参加できませんでした: $error')),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('グループに参加'),
        backgroundColor: Colors.white54,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'グループの参加コードを入力してください。',
                style: TextStyle(fontSize: 17),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: TextFormField(
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: '参加コード',
                    hintText: 'TR-0000-0000',
                    prefixIcon: const Icon(Icons.key),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isLoading ? null : joinTalk,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('トークに参加する'),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NewCodePage(),
                      ),
                    );
                  },
                  child: const Text('新しいグループを作成する'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
