
import 'package:flutter/material.dart';
import 'package:status_message_application/ShiftService.dart';
import 'package:table_calendar/table_calendar.dart';

class Shiftpage extends StatefulWidget {
  const Shiftpage({super.key});

  @override
  State<Shiftpage> createState() => _ShiftPageState();
}

class _ShiftPageState extends State<Shiftpage> {
  final Shiftservice _shiftservice = Shiftservice();

  DateTime focusedDay = DateTime.now();
  DateTime? selectedDay;

  List<Shift> shifts = [];
  List<ShiftMembers> companyMembers = [];

  String? role;

  bool isLoading = true;
  bool isShiftLoading = false;
  bool isMemberLoading = false;
  bool isSaving = false;
  bool draftSaved = false;

  final Set<String> selectedMemberUids = {};

  // メンバーごとの勤務時間
  final Map<String, TimeOfDay> startTimes = {};
  final Map<String, TimeOfDay> endTimes = {};
  final Map<String, int> breakTimes = {};

  @override
  void initState() {
    super.initState();
    loadRole();
    loadShifts(focusedDay);
  }

  Future<void> loadRole() async {
    try {
      final myRole = await _shiftservice.getMyRole();

      if (!mounted) return;

      setState(() {
        role = myRole;
        isLoading = false;
      });

      if (myRole == 'ADMIN') {
        await loadCompanyMembers();
      }
    } catch (e) {
      debugPrint('ロール取得エラー: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> loadShifts(DateTime month) async {
    if (!mounted) return;

    setState(() {
      isShiftLoading = true;
    });

    try {
      final result = await _shiftservice.getShift(
        year: month.year,
        month: month.month,
      );

      if (!mounted) return;

      setState(() {
        shifts = result;
        isShiftLoading = false;
      });
    } catch (e) {
      debugPrint('シフト取得エラー: $e');

      if (!mounted) return;

      setState(() {
        isShiftLoading = false;
      });
    }
  }

  // 指定した日の仮登録を画面に復元
  Future<void> loadDraftForSelectedDate(DateTime date) async {
    try {
      final drafts = await _shiftservice.getDraftShifts(
        date: date,
      );

      if (!mounted || !isSameDay(selectedDay, date)) return;

      setState(() {
        selectedMemberUids.clear();
        startTimes.clear();
        endTimes.clear();
        breakTimes.clear();

        for (final shift in drafts) {
          selectedMemberUids.add(shift.uid);

          final startParts = shift.startTime.split(':');
          final endParts = shift.endTime.split(':');

          startTimes[shift.uid] = TimeOfDay(
            hour: int.parse(startParts[0]),
            minute: int.parse(startParts[1]),
          );

          endTimes[shift.uid] = TimeOfDay(
            hour: int.parse(endParts[0]),
            minute: int.parse(endParts[1]),
          );

          breakTimes[shift.uid] = shift.breakTime;
        }

        draftSaved = drafts.isNotEmpty;
      });
    } catch (e) {
      debugPrint('仮登録読み込みエラー: $e');
    }
  }

  Future<void> loadCompanyMembers() async {
    setState(() {
      isMemberLoading = true;
    });

    try {
      final result = await _shiftservice.getCompanyMembers();

      if (!mounted) return;

      setState(() {
        companyMembers = result;
        isMemberLoading = false;
      });
    } catch (e) {
      debugPrint('メンバー取得エラー: $e');

      if (!mounted) return;

      setState(() {
        isMemberLoading = false;
      });
    }
  }

  List<Shift> getSelectedDayShifts() {
    if (selectedDay == null) {
      return [];
    }

    return shifts.where((shift) {
      return isSameDay(shift.date, selectedDay);
    }).toList();
  }

  String formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  TimeOfDay getStartTime(String uid) {
    return startTimes[uid] ??
        const TimeOfDay(hour: 9, minute: 0);
  }

  TimeOfDay getEndTime(String uid) {
    return endTimes[uid] ??
        const TimeOfDay(hour: 18, minute: 0);
  }

  int getBreakTime(String uid) {
    return breakTimes[uid] ?? 60;
  }

  void resetDraftState() {
    draftSaved = false;
  }

  Future<void> selectTime(
      String uid,
      bool isStart,
      ) async {
    final initialTime = isStart
        ? getStartTime(uid)
        : getEndTime(uid);

    final result = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (result == null || !mounted) return;

    setState(() {
      if (isStart) {
        startTimes[uid] = result;
      } else {
        endTimes[uid] = result;
      }

      resetDraftState();
    });
  }

  Widget buildShiftCalendar(){
    return TableCalendar(
      firstDay: DateTime.utc(2020, 1, 1),
      lastDay: DateTime.utc(2035, 12, 31),
      focusedDay: focusedDay,

      selectedDayPredicate: (day) {
        return isSameDay(selectedDay, day);
      },

      onDaySelected: (selected, focused) async {
        setState(() {
          selectedDay = selected;
          focusedDay = focused;
          selectedMemberUids.clear();
          startTimes.clear();
          endTimes.clear();
          breakTimes.clear();
          draftSaved = false;
        });

        // 選択した日付の仮登録を読み込む
        if (role == 'ADMIN') {
          await loadDraftForSelectedDate(selected);
        }
      },

      onPageChanged: (focused) {
        setState(() {
          focusedDay = focused;
        });

        loadShifts(focused);
      },

      calendarFormat: CalendarFormat.month,

      headerStyle: const HeaderStyle(
        titleCentered: true,
        formatButtonVisible: false,
      ),
    );
  }

  Widget buildMemberList() {
    if (isMemberLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (companyMembers.isEmpty) {
      return const Text('メンバーが登録されていません');
    }

    return Column(
      children: companyMembers.map((member) {
        final isSelected =
        selectedMemberUids.contains(member.uid);

        return CheckboxListTile(
          value: isSelected,

          onChanged: isSaving
              ? null
              : (value) {
            setState(() {
              if (value == true) {
                selectedMemberUids.add(member.uid);
              } else {
                selectedMemberUids.remove(member.uid);
              }

              resetDraftState();
            });
          },

          title: Text(
            member.username.isEmpty
                ? '名前未設定'
                : '${member.username}さん',
          ),

          subtitle: Text(member.role),

          secondary: CircleAvatar(
            radius: 23,
            backgroundColor: Colors.grey.shade200,
            backgroundImage:
            member.profileImageUrl != null &&
                member.profileImageUrl!.isNotEmpty
                ? NetworkImage(member.profileImageUrl!)
                : null,
            child: member.profileImageUrl == null ||
                member.profileImageUrl!.isEmpty
                ? const Icon(
              Icons.person,
              color: Colors.black54,
            )
                : null,
          ),

          controlAffinity: ListTileControlAffinity.trailing,
        );
      }).toList(),
    );
  }

  // 選択したメンバーの勤務時間入力欄
  Widget buildSelectedMemberTimes() {
    final selectedMembers = companyMembers
        .where((member) =>
        selectedMemberUids.contains(member.uid))
        .toList();

    if (selectedMembers.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 25),

        const Text(
          '勤務時間の設定',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 10),

        ...selectedMembers.map((member) {
          final uid = member.uid;

          return Card(
            margin: const EdgeInsets.only(bottom: 15),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage:
                        member.profileImageUrl != null &&
                            member.profileImageUrl!.isNotEmpty
                            ? NetworkImage(
                          member.profileImageUrl!,
                        )
                            : null,
                        child: member.profileImageUrl == null ||
                            member.profileImageUrl!.isEmpty
                            ? const Icon(Icons.person)
                            : null,
                      ),

                      const SizedBox(width: 10),

                      Text(
                        member.username,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving
                              ? null
                              : () => selectTime(uid, true),
                          child: Column(
                            children: [
                              const Text('出勤時間'),
                              Text(
                                formatTime(getStartTime(uid)),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving
                              ? null
                              : () => selectTime(uid, false),
                          child: Column(
                            children: [
                              const Text('退勤時間'),
                              Text(
                                formatTime(getEndTime(uid)),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  Row(
                    children: [
                      const Text('休憩時間'),

                      const Spacer(),

                      DropdownButton<int>(
                        value: getBreakTime(uid),
                        items: const [
                          DropdownMenuItem(
                            value: 0,
                            child: Text('なし'),
                          ),
                          DropdownMenuItem(
                            value: 30,
                            child: Text('30分'),
                          ),
                          DropdownMenuItem(
                            value: 45,
                            child: Text('45分'),
                          ),
                          DropdownMenuItem(
                            value: 60,
                            child: Text('60分'),
                          ),
                          DropdownMenuItem(
                            value: 90,
                            child: Text('90分'),
                          ),
                          DropdownMenuItem(
                            value: 120,
                            child: Text('120分'),
                          ),
                        ],
                        onChanged: isSaving
                            ? null
                            : (value) {
                          if (value == null) return;

                          setState(() {
                            breakTimes[uid] = value;
                            resetDraftState();
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // 仮登録
  Future<void> saveDraft() async {
    if (selectedDay == null) {
      showMessage('日付を選択してください');
      return;
    }

    if (selectedMemberUids.isEmpty) {
      showMessage('メンバーを選択してください');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final members = companyMembers
          .where((member) =>
          selectedMemberUids.contains(member.uid))
          .map((member) {
        return {
          'uid': member.uid,
          'username': member.username,
          'profileImageUrl': member.profileImageUrl,
          'startTime': formatTime(getStartTime(member.uid)),
          'endTime': formatTime(getEndTime(member.uid)),
          'breakTime': getBreakTime(member.uid),
        };
      }).toList();

      await _shiftservice.saveDraftShifts(
        date: selectedDay!,
        members: members,
      );

      if (!mounted) return;

      setState(() {
        draftSaved = true;
        isSaving = false;
      });

      showMessage('シフトを仮登録しました');
    } catch (e) {
      debugPrint('仮登録エラー: $e');

      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      showMessage('仮登録に失敗しました');
    }
  }

  // シフト確定
  Future<void> publishShift() async {
    if (selectedDay == null || !draftSaved) {
      showMessage('先にシフトを仮登録してください');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await _shiftservice.publishShifts(
        date: selectedDay!,
      );

      await loadShifts(focusedDay);

      if (!mounted) return;

      setState(() {
        isSaving = false;
        draftSaved = false;
        selectedMemberUids.clear();
      });

      showMessage('シフトを作成しました');
    } catch (e) {
      debugPrint('シフト確定エラー: $e');

      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      showMessage('シフトの作成に失敗しました');
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // シフト削除確認
  Future<void> confirmDeleteShift(Shift shift) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('シフト削除'),
          content: Text(
            '${shift.username}さんのシフトを削除しますか？',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text(
                '削除する',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (result != true) return;

    try {
      await _shiftservice.deleteMemberShift(
        date: shift.date,
        uid: shift.uid,
      );

      await loadShifts(focusedDay);

      if (!mounted) return;

      showMessage('シフトを削除しました');
    } catch (e) {
      debugPrint('シフト削除エラー: $e');

      if (!mounted) return;

      showMessage('シフトの削除に失敗しました');
    }
  }

  // 管理者用画面
  Widget buildAdminShiftPage() {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(10),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              const Text(
                'シフト&シフト作成',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              buildShiftCalendar(),

              buildSelectedDate(),

              const SizedBox(height: 25),

              const Text(
                'メンバー選択',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                '選択したメンバー：${selectedMemberUids.length}人',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 10),

              buildMemberList(),

              buildSelectedMemberTimes(),

              const SizedBox(height: 25),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isSaving ? null : saveDraft,
                  child: isSaving
                      ? const CircularProgressIndicator()
                      : const Text('まとめて登録'),
                ),
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                  isSaving || !draftSaved ? null : publishShift,
                  child: const Text('シフトを作成'),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  // 選択した日のシフト表示
  Widget buildSelectedDate() {
    if (selectedDay == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 25),
        child: Text('日付を選択してください'),
        );
    }

    final dayShifts = getSelectedDayShifts();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 25),

        Text(
          '${selectedDay!.year}年'
              '${selectedDay!.month}月'
              '${selectedDay!.day}日',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        const Text(
          '出勤者',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 20),

        if (isShiftLoading)
          const Center(
            child: CircularProgressIndicator(),
          )
        else if (dayShifts.isEmpty)
          const Text('この日はだれもいないようです....?')
        else
          ...dayShifts.map((shift) {
            return Card(
              color: Colors.black,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage:
                      shift.profileImageUrl != null &&
                          shift.profileImageUrl!.isNotEmpty
                          ? NetworkImage(shift.profileImageUrl!)
                          : null,
                      child: shift.profileImageUrl == null ||
                          shift.profileImageUrl!.isEmpty
                          ? const Icon(Icons.person)
                          : null,
                    ),

                    const SizedBox(width: 15),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${shift.username}さん',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            '出勤 ${shift.startTime} ～ '
                                '退勤 ${shift.endTime}',
                            style: const TextStyle(
                              color: Colors.white,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            '休憩 ${shift.breakTime}分',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 管理者だけ削除ボタンを表示
                    if (role == 'ADMIN')
                      IconButton(
                        onPressed: isSaving
                            ? null
                            : () => confirmDeleteShift(shift),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
    ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (role == 'ADMIN') {
      return buildAdminShiftPage();
    }

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
        builder: (context, constraints) {
            return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 15,
            ),
          child: ConstrainedBox(
                 constraints: BoxConstraints(
                 minHeight: constraints.maxHeight,
                 ),
              child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
  const SizedBox(height: 20,),
  const Text('シフト表', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 15),

buildShiftCalendar(),

const SizedBox(height: 25),

buildSelectedDate(),

const SizedBox(height: 30),

],
              ),
          ),
            );
        },
        ),
      ),
    );
  }
}
