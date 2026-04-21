import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:table_calendar/table_calendar.dart';

class CalendarTab extends StatefulWidget {
  final User? user;
  final Function(Map<String, dynamic>) onShowDetails;

  const CalendarTab({super.key, required this.user, required this.onShowDetails});

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay = DateTime.now();

  // ĐÃ KHÔI PHỤC 100% DANH SÁCH NGÀY LỄ CỦA BẠN (XIN LỖI VÌ ĐÃ XÓA NHẦM NHÉ!)
  final Map<String, Map<String, dynamic>> holidaysDetails = {
    '01/01': {'name': 'Tết Dương Lịch', 'color': Colors.orangeAccent},
    '14/02': {'name': 'Lễ Tình Nhân (Valentine)', 'color': Colors.redAccent},
    '27/02': {'name': 'Ngày Thầy Thuốc VN', 'color': Colors.blue},
    '08/03': {'name': 'Quốc Tế Phụ Nữ', 'color': Colors.pinkAccent},
    '26/03': {'name': 'Ngày Thành Lập Đoàn', 'color': Colors.blueAccent},
    '01/04': {'name': 'Cá Tháng Tư', 'color': Colors.deepPurpleAccent},
    '30/04': {'name': 'Giải Phóng Miền Nam', 'color': Colors.green.shade700},
    '01/05': {'name': 'Quốc Tế Lao Động', 'color': Colors.green.shade700},
    '07/05': {'name': 'Chiến thắng Điện Biên Phủ', 'color': Colors.green},
    '19/05': {'name': 'Sinh Nhật Bác Hồ', 'color': Colors.amber},
    '01/06': {'name': 'Quốc Tế Thiếu Nhi', 'color': Colors.lightBlue},
    '28/06': {'name': 'Ngày Gia Đình VN', 'color': Colors.lightGreen},
    '27/07': {'name': 'Ngày Thương Binh Liệt Sĩ', 'color': Colors.red.shade900},
    '19/08': {'name': 'Cách Mạng Tháng Tám', 'color': Colors.red},
    '02/09': {'name': 'Lễ Quốc Khánh', 'color': Colors.green.shade900},
    '01/10': {'name': 'Ngày Người Cao Tuổi', 'color': Colors.brown},
    '20/10': {'name': 'Phụ Nữ Việt Nam', 'color': Colors.pink},
    '31/10': {'name': 'Lễ hội Halloween', 'color': Colors.purple},
    '20/11': {'name': 'Nhà Giáo Việt Nam', 'color': Colors.lime},
    '22/12': {'name': 'Thành Lập QĐND VN', 'color': Colors.red},
    '24/12': {'name': 'Lễ Giáng Sinh', 'color': Colors.blueAccent},
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16), 
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))], border: Border.all(color: Colors.grey.shade200)),
          child: TableCalendar(
            firstDay: DateTime.utc(2020, 1, 1), 
            lastDay: DateTime.utc(2030, 12, 31), 
            focusedDay: _focusedDay, 
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) { setState(() { _selectedDay = selectedDay; _focusedDay = focusedDay; }); },
            calendarFormat: CalendarFormat.month, 
            startingDayOfWeek: StartingDayOfWeek.monday,
            headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true, titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                String dateKey = DateFormat('dd/MM').format(day);
                if (holidaysDetails.containsKey(dateKey)) {
                  bool isSelected = isSameDay(_selectedDay, day); 
                  Color dotColor = holidaysDetails[dateKey]!['color'] as Color;
                  return Positioned(bottom: 6, child: Center(child: Container(width: 6.5, height: 6.5, decoration: BoxDecoration(color: isSelected ? Colors.yellowAccent : dotColor, shape: BoxShape.circle, boxShadow: [BoxShadow(color: dotColor.withOpacity(0.4), blurRadius: 4, offset: const Offset(0, 2))]))));
                }
                return null;
              },
            ),
            calendarStyle: CalendarStyle(
              selectedDecoration: BoxDecoration(color: Colors.blueAccent.shade700, shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8)), 
              todayDecoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.3), shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8)), 
              defaultDecoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8)), 
              weekendDecoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8)), 
              outsideDecoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8)), 
              disabledDecoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(8))
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [const Icon(Icons.list_alt, color: Colors.blueGrey), const SizedBox(width: 8), Expanded(child: Text(_selectedDay != null ? 'Lịch ngày ${DateFormat('dd/MM/yyyy').format(_selectedDay!)}' : 'Hãy chọn một ngày', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)))]),
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('tasks').snapshots(),
            builder: (context, taskSnapshot) {
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('time_management').snapshots(),
                builder: (context, timeSnapshot) {
                  if (taskSnapshot.hasError || timeSnapshot.hasError) return const Center(child: Text('Đã xảy ra lỗi!'));
                  if (taskSnapshot.connectionState == ConnectionState.waiting || timeSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                  String selectedDateStr = _selectedDay != null ? DateFormat('dd/MM/yyyy').format(_selectedDay!) : '';
                  List<Map<String, dynamic>> combinedList = [];

                  // Tìm Tasks trùng ngày
                  for (var doc in taskSnapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['userId'] == widget.user?.uid && data['dateStr'] == selectedDateStr) {
                      data['docId'] = doc.id;
                      data['collection'] = 'tasks';
                      combinedList.add(data);
                    }
                  }

                  // Tìm Cá nhân trùng ngày
                  for (var doc in timeSnapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['userId'] == widget.user?.uid) {
                      DateTime? startTime = data['startTime'] != null ? (data['startTime'] as Timestamp).toDate() : null;
                      if (startTime != null && DateFormat('dd/MM/yyyy').format(startTime) == selectedDateStr) {
                        data['docId'] = doc.id;
                        data['collection'] = 'time_management';
                        combinedList.add(data);
                      }
                    }
                  }

                  // Sắp xếp theo giờ
                  combinedList.sort((a, b) {
                    DateTime? timeA = a['collection'] == 'tasks' ? (a['dueDate'] as Timestamp?)?.toDate() : (a['startTime'] as Timestamp?)?.toDate();
                    DateTime? timeB = b['collection'] == 'tasks' ? (b['dueDate'] as Timestamp?)?.toDate() : (b['startTime'] as Timestamp?)?.toDate();
                    if (timeA == null && timeB == null) return 0;
                    if (timeA == null) return 1;
                    if (timeB == null) return -1;
                    return timeA.compareTo(timeB);
                  });

                  String? holidayName; Color? holidayColor;
                  if (_selectedDay != null) {
                    String dateKey = DateFormat('dd/MM').format(_selectedDay!);
                    if (holidaysDetails.containsKey(dateKey)) { 
                      holidayName = holidaysDetails[dateKey]!['name'] as String; 
                      holidayColor = holidaysDetails[dateKey]!['color'] as Color; 
                    }
                  }

                  if (holidayName == null && combinedList.isEmpty) return const Center(child: Text('Bạn được nghỉ ngơi!\nKhông có sự kiện nào trong ngày này.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)));

                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
                    itemCount: combinedList.length + (holidayName != null ? 1 : 0), 
                    itemBuilder: (context, index) {
                      if (holidayName != null && index == 0) {
                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 6), padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: holidayColor!.withOpacity(0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: holidayColor.withOpacity(0.3), width: 1.5)),
                          child: Row(children: [Icon(Icons.event_available_rounded, color: holidayColor, size: 32), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('SỰ KIỆN HÔM NAY', style: TextStyle(fontSize: 11, color: Colors.blueGrey, fontWeight: FontWeight.bold, letterSpacing: 1.2)), const SizedBox(height: 4), Text(holidayName, style: TextStyle(fontSize: 18, color: holidayColor, fontWeight: FontWeight.w900))]))]),
                        );
                      }
                      
                      final itemIndex = holidayName != null ? index - 1 : index;
                      final item = combinedList[itemIndex];
                      final isTask = item['collection'] == 'tasks';

                      if (isTask) {
                        bool isDone = item['status'] == 'Completed';
                        DateTime? dueDateTime = item['dueDate'] != null ? (item['dueDate'] as Timestamp).toDate() : null;
                        String timeDisplay = dueDateTime != null ? DateFormat('HH:mm').format(dueDateTime) : '';

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6), elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.grey.shade200)), color: isDone ? Colors.grey.shade50 : Colors.white,
                          child: ListTile(
                            onTap: () => widget.onShowDetails(item), // MỞ BẢNG CHI TIẾT
                            leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.assignment, color: Colors.blue)),
                            title: Text(item['title'] ?? '', style: TextStyle(fontWeight: FontWeight.bold, decoration: isDone ? TextDecoration.lineThrough : TextDecoration.none, color: isDone ? Colors.grey : Colors.black87)), 
                            subtitle: Text('Hạn chót: $timeDisplay'),
                            trailing: Checkbox(value: isDone, activeColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)), onChanged: (val) {
                              FirebaseFirestore.instance.collection('tasks').doc(item['docId']).update({'status': val == true ? 'Completed' : 'Pending'});
                            }),
                          ),
                        );
                      } else {
                        DateTime? startTime = item['startTime'] != null ? (item['startTime'] as Timestamp).toDate() : null;
                        String timeDisplay = startTime != null ? DateFormat('HH:mm').format(startTime) : '';

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6), elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.purple.shade100)),
                          child: ListTile(
                            onTap: () => widget.onShowDetails(item), // MỞ BẢNG CHI TIẾT
                            leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.purple.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.self_improvement, color: Colors.purple)),
                            title: Text(item['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)), 
                            subtitle: Text('Bắt đầu: $timeDisplay'),
                          ),
                        );
                      }
                    },
                  );
                }
              );
            },
          ),
        ),
      ],
    );
  }
}