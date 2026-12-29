import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:status_message_application/CompanyService.dart';
import 'package:status_message_application/Home.dart';

class NewCodePage extends StatefulWidget {
  const NewCodePage({super.key});

  @override
  State<NewCodePage> createState() => _NewCodePageState();
}

class _NewCodePageState extends State<NewCodePage> {
  final TextEditingController companyController = TextEditingController();
  final CompanyService _companyService = CompanyService();
  bool isLoading = false;

  Future<void> createCompany() async {
    final companyName = companyController.text.trim();
    if (companyName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('グループ名を入力してください。')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      await _companyService.createCompany(companyName);
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'グループを作成できませんでした。')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('グループを作成できませんでした: $error')),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    companyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('新しいグループを作成'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'グループ名を入力してください。',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: companyController,
                maxLength: 50,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'グループ名',
                  prefixIcon: const Icon(Icons.groups),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isLoading ? null : createCompany,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('グループを作成'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
