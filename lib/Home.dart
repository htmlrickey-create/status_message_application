import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:status_message_application/CompanyService.dart';
import 'package:status_message_application/Login.dart';
import 'package:status_message_application/Pages/MyPage.dart';
import 'package:status_message_application/Pages/shiftPage.dart';

Future<void> logOut(BuildContext context) async {
  await FirebaseAuth.instance.signOut();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginPage()),
    (route) => false,
  );
}


class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final CompanyService _companyService = CompanyService();
  late Future<CompanyInfo> _companyInfo;

  int _selectedIndex = 0;

  final List<Widget> _pages = [
    const Center(child: Text('ホーム')),
    const Shiftpage(),
    const Center(child: Text('トーク')),
    const Center(child: Text('仕事'),),
    const  MyPage(),
  ];

  Widget _buildBottomNavigationBar() {

    const icons = [
      Icons.home_outlined,
      Icons.calendar_month_outlined,
      Icons.chat_bubble_outline,
      Icons.badge_outlined,
      Icons.person_outline,
    ];

    return Container(
      height: 75,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 40),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / 5;

          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                left: itemWidth * _selectedIndex,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),

              Row(
                children: List.generate(5, (index) {
                  final selected = _selectedIndex == index;

                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(85),
                      onTap: () {
                        setState(() {
                          _selectedIndex = index;
                        });
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icons[index],
                            size: 30,
                            color: selected
                                ? Colors.black
                                : Colors.white,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _companyInfo = _companyService.getMyCompanyInfo();
  }

  void _reload() {
    setState(() {
      _companyInfo = _companyService.getMyCompanyInfo();
    });
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('参加コードをコピーしました。')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: FutureBuilder<CompanyInfo>(
        future: _companyInfo,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.error?.toString() ?? 'グループ情報を取得できませんでした。',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _reload,
                      child: const Text('再読み込み'),
                    ),
                  ],
                ),
              ),
            );
          }
          return _pages[_selectedIndex];
        },
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }
}
