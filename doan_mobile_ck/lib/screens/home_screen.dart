import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; 

import '../services/weather_service.dart';
import '../services/ai_service.dart'; 
import 'weather_detail_screen.dart'; 
import 'dart:math' as math; 

import 'analytics_tab.dart';
import 'profile_tab.dart';
import 'weather_box.dart';
import 'calendar_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  bool _isMenuOpen = false;
  late AnimationController _animationController;
  late Animation<double> _rotateAnimation; 
  late Animation<double> _menuAnimation; 

  int _currentIndex = 0;
  final User? _user = FirebaseAuth.instance.currentUser;

  String _currentFilter = 'Tất cả'; 
  final List<String> _filterOptions = ['Tất cả', 'Hôm nay', 'Sắp tới', 'Trễ hạn', 'Đã xong'];

  String _locationName = 'Đang tải...'; 
  int _minTemp = 0; int _maxTemp = 0; int _currentTemp = 0;
  String _currentDesc = 'Đang tải...'; String _currentCondition = '';
  bool _isWeatherLoaded = false;
  
  List<dynamic> _forecastList = [];

  // Lịch sử trò chuyện của AI
  List<Map<String, String>> _chatHistory = [
    {"sender": "ai", "message": "Chào bạn! Mình là Trợ lý AI. Mình có thể giúp bạn lên lịch tự động, hoặc báo cáo thời tiết, lịch trình công việc. Bạn cần gì nào?"}
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
    _rotateAnimation = Tween<double>(begin: 0.0, end: 0.125).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOut));
    _menuAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic));
    _fetchWeather();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // --- HÀM GOM DỮ LIỆU ĐỂ "MỚM" CHO AI BIẾT TÌNH HÌNH ---
  Future<String> _buildScheduleContext() async {
    if (_user == null) return "Không có dữ liệu.";
    String contextStr = "";
    DateTime now = DateTime.now();

    final taskSnap = await FirebaseFirestore.instance.collection('tasks').where('userId', isEqualTo: _user!.uid).where('status', isEqualTo: 'Pending').get();
    final timeSnap = await FirebaseFirestore.instance.collection('time_management').where('userId', isEqualTo: _user!.uid).where('status', isEqualTo: 'Pending').get();

    for (var doc in taskSnap.docs) {
      if (doc['dueDate'] != null) {
        DateTime dt = (doc['dueDate'] as Timestamp).toDate();
        if (dt.difference(now).inDays <= 7) { 
          contextStr += "- [Công việc] ${doc['title']} (Hạn chót: ${DateFormat('dd/MM HH:mm').format(dt)})\n";
        }
      }
    }
    for (var doc in timeSnap.docs) {
      if (doc['startTime'] != null) {
        DateTime dt = (doc['startTime'] as Timestamp).toDate();
        if (dt.difference(now).inDays <= 7) {
          contextStr += "- [Cá nhân] ${doc['title']} (Bắt đầu: ${DateFormat('dd/MM HH:mm').format(dt)})\n";
        }
      }
    }
    return contextStr.isEmpty ? "Hiện tại chưa có lịch trình nào đang chờ." : contextStr;
  }

  // --- HÀM TẠO NÚT GỢI Ý ---
  Widget _buildSuggestionChip(String text, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ActionChip(
        label: Text(text, style: const TextStyle(fontSize: 13, color: Colors.deepPurple, fontWeight: FontWeight.w500)),
        backgroundColor: Colors.purple.shade50,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onPressed: () {
          // Gắn chữ vào ô nhập
          controller.text = text;
          // Tự động đẩy con trỏ nháy chuột xuống cuối cùng để dễ sửa
          controller.selection = TextSelection.fromPosition(TextPosition(offset: text.length));
        },
      ),
    );
  }

  // ======================================================================
  // GIAO DIỆN KHUNG CHAT AI
  // ======================================================================
  void _showAIAssistant() {
    final aiController = TextEditingController();
    bool isProcessing = false;
    final scrollController = ScrollController();

    void _scrollToBottom() {
      if (scrollController.hasClients) {
        scrollController.animateTo(scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    }

    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.8, // Cao 80% màn hình
            margin: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(
              children: [
                // Header AI
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Colors.purpleAccent, Colors.deepPurple]), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.auto_awesome, color: Colors.white, size: 24)),
                          const SizedBox(width: 12),
                          const Text('Gemini Assistant', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.black87)),
                        ],
                      ),
                      Row(
                        children: [
                          // Nút Xóa Lịch Sử Chat (Clean)
                          IconButton(
                            icon: const Icon(Icons.cleaning_services_rounded, color: Colors.grey),
                            tooltip: 'Dọn dẹp lịch sử',
                            onPressed: () {
                              setModalState(() {
                                _chatHistory.clear();
                                _chatHistory.add({"sender": "ai", "message": "Đã dọn dẹp sạch sẽ! Bạn cần mình giúp gì tiếp theo?"});
                              });
                            },
                          ),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                        ],
                      )
                    ],
                  ),
                ),
                
                // Khung hiển thị Chat
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _chatHistory.length,
                    itemBuilder: (context, index) {
                      final chat = _chatHistory[index];
                      final isAI = chat['sender'] == 'ai';
                      return Align(
                        alignment: isAI ? Alignment.centerLeft : Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: isAI ? Colors.purple.shade50 : Colors.blueAccent.shade700,
                            borderRadius: BorderRadius.circular(16).copyWith(
                              bottomLeft: isAI ? const Radius.circular(0) : const Radius.circular(16),
                              bottomRight: isAI ? const Radius.circular(16) : const Radius.circular(0),
                            )
                          ),
                          child: Text(chat['message']!, style: TextStyle(color: isAI ? Colors.black87 : Colors.white, fontSize: 14, height: 1.4)),
                        ),
                      );
                    },
                  ),
                ),

                if (isProcessing)
                  const Padding(padding: EdgeInsets.all(8.0), child: Text("Gemini đang suy nghĩ...", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic))),

                // Ô NHẬP DỮ LIỆU & GỢI Ý
                Container(
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 16),
                  decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Colors.grey.shade200))),
                  child: Column(
                    children: [
                      // --- THANH GỢI Ý (Lướt ngang) ---
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildSuggestionChip('Thời tiết hôm nay?', aiController),
                            _buildSuggestionChip('Lịch trình tuần này', aiController),
                            _buildSuggestionChip('Mai 8h đi uống cafe 2 tiếng', aiController),
                            _buildSuggestionChip('Thứ 7 lúc 19h chạy bộ ngoài trời', aiController),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // --- Ô NHẬP LIỆU CHÍNH ---
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: aiController,
                              decoration: InputDecoration(hintText: 'Nhắn với AI...', filled: true, fillColor: Colors.grey.shade100, border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                              onSubmitted: (val) async {
                                 // Có thể gắn logic nhấn Enter trên bàn phím tại đây
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: const BoxDecoration(color: Colors.deepPurpleAccent, shape: BoxShape.circle),
                            child: IconButton(
                              icon: const Icon(Icons.send, color: Colors.white),
                              onPressed: isProcessing ? null : () async {
                                final text = aiController.text.trim();
                                if (text.isEmpty) return;
                                
                                aiController.clear();
                                setModalState(() {
                                  _chatHistory.add({"sender": "user", "message": text});
                                  isProcessing = true;
                                });
                                Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);

                                try {
                                  String weatherCtx = "$_currentCondition ($_currentDesc), Nhiệt độ: $_currentTemp°C, tại $_locationName";
                                  String scheduleCtx = await _buildScheduleContext();
                                  String timeCtx = DateFormat('EEEE, dd/MM/yyyy HH:mm').format(DateTime.now());

                                  final response = await AIService.processCommand(
                                    input: text, userId: _user?.uid,
                                    weatherContext: weatherCtx, scheduleContext: scheduleCtx, currentTimeContext: timeCtx
                                  );

                                  if (mounted) {
                                    setModalState(() {
                                      _chatHistory.add({"sender": "ai", "message": response['message']});
                                    });
                                    Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
                                  }
                                } catch (e) {
                                  String errorMsg = e.toString();
                                  if (errorMsg.contains('503') || errorMsg.contains('high demand')) {
                                    errorMsg = "Hệ thống AI đang hơi quá tải do có nhiều người sử dụng. Bạn vui lòng đợi vài giây rồi gửi lại nhé!";
                                  } else {
                                    errorMsg = "Xin lỗi, mình đang bị lỗi kết nối: ${errorMsg.replaceAll('Exception: ', '')}";
                                  }
                                  setModalState(() {
                                    _chatHistory.add({"sender": "ai", "message": "Xin lỗi, mình đang bị lỗi kết nối: ${e.toString().replaceAll('Exception: ', '')}"});
                                  });
                                  Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
                                } finally {
                                  if (mounted) setModalState(() => isProcessing = false);
                                }
                              },
                            ),
                          )
                        ],
                      )
                    ],
                  ),
                )
              ],
            ),
          );
        }
      ),
    );
  }

  // --- CÁC HÀM CÒN LẠI GIỮ NGUYÊN ---
  void _toggleMenu() {
    setState(() {
      _isMenuOpen = !_isMenuOpen;
      if (_isMenuOpen) _animationController.forward();
      else _animationController.reverse();
    });
  }

  void _handleRadialTap(VoidCallback action) async {
    _toggleMenu(); 
    await Future.delayed(const Duration(milliseconds: 250)); 
    if (mounted) action(); 
  }

  Future<void> _fetchWeather() async {
    final data = await WeatherService.getWeather();
    final forecastData = await WeatherService.getForecast();
    
    if (mounted) {
      setState(() {
        if (data != null) {
          _currentTemp = data['main']['temp'].round();
          _currentDesc = data['weather'][0]['description'];
          _currentCondition = data['weather'][0]['main'];
          _locationName = data['name']; 
          _minTemp = data['main']['temp_min'].round(); 
          _maxTemp = data['main']['temp_max'].round(); 
          _isWeatherLoaded = true;
        } else {
          _currentDesc = 'Không kết nối được'; _isWeatherLoaded = false; 
        }
        
        if (forecastData != null) {
          _forecastList = forecastData['list'] as List<dynamic>;
        }
      });
    }
  }

  String? _getForecastWarning(DateTime targetTime) {
    if (_forecastList.isEmpty) return null;
    var closestItem;
    int minDiff = 999999999; 
    for (var item in _forecastList) {
      int timestamp = item['dt'] as int;
      DateTime forecastTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toLocal();
      int diff = forecastTime.difference(targetTime).abs().inMinutes;
      if (diff < minDiff) { minDiff = diff; closestItem = item; }
    }
    if (closestItem != null && minDiff <= 180) {
      String condition = closestItem['weather'][0]['main'];
      if (condition == 'Rain' || condition == 'Thunderstorm' || condition == 'Drizzle') {
        String desc = closestItem['weather'][0]['description'];
        return desc[0].toUpperCase() + desc.substring(1); 
      }
    }
    return null;
  }

  String _getWeatherIcon(String condition) {
    final now = DateTime.now(); final isNight = now.hour >= 18 || now.hour < 6;
    if (condition == 'Clear') return isNight ? 'assets/night.png' : 'assets/sun.png';
    if (condition == 'Clouds') return 'assets/partly-cloudy-day.png';
    if (condition == 'Rain' || condition == 'Drizzle') return 'assets/rain.png';
    if (condition == 'Thunderstorm') return 'assets/storm.png';
    if (condition == 'Snow') return 'assets/wet.png';
    return 'assets/partly-cloudy-day.png'; 
  }

  List<Color> _getWeatherGradient(String condition) {
    final now = DateTime.now(); final isNight = now.hour >= 18 || now.hour < 6;
    if (condition == 'Rain' || condition == 'Thunderstorm' || condition == 'Drizzle') return [const Color(0xFF4A5568), const Color(0xFF2D3748)]; 
    if (condition == 'Clear') return isNight ? [const Color(0xFF2B4162), const Color(0xFF12100E)] : [const Color(0xFF56CCF2), const Color(0xFF2F80ED)]; 
    if (condition == 'Clouds') return [const Color(0xFF8CA6DB), const Color(0xFFB9935A)]; 
    return [const Color(0xFF6dd5ed), const Color(0xFF2193b0)]; 
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), backgroundColor: color, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))));
  }

  DateTime _combineDateAndTime(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  void _showItemDetails(Map<String, dynamic> item) {
    final isTask = item['collection'] == 'tasks';
    final isDone = item['status'] == 'Completed';
    
    DateTime? targetTime = isTask 
        ? (item['startDate'] != null ? (item['startDate'] as Timestamp).toDate() : null)
        : (item['startTime'] != null ? (item['startTime'] as Timestamp).toDate() : null);

    String? forecastWarning = targetTime != null && !isDone ? _getForecastWarning(targetTime) : null;
    bool showWarning = forecastWarning != null && item['type'] == 'Ngoài trời'; 

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: isTask ? Colors.blue.shade50 : Colors.purple.shade50, borderRadius: BorderRadius.circular(20)),
                    child: Text(isTask ? 'CÔNG VIỆC' : 'CÁ NHÂN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isTask ? Colors.blueAccent.shade700 : Colors.purpleAccent.shade700)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.grey), 
                    onPressed: () {
                      Navigator.pop(context); 
                      if (isTask) _showTaskForm(item['docId'], item); 
                      else _showPersonalTimeForm(item['docId'], item);
                    }
                  )
                ]
              ),
              const SizedBox(height: 12),
              Text(item['title'] ?? 'Không có tiêu đề', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87)),
              const Divider(height: 30, color: Colors.black12),
              
              if (isTask) ...[
                if (item['description'] != null && item['description'].toString().isNotEmpty) ...[
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.description_outlined, size: 20, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(item['description'], style: const TextStyle(fontSize: 15)))]),
                  const SizedBox(height: 16),
                ],
                Row(children: [const Icon(Icons.flag_outlined, size: 20, color: Colors.grey), const SizedBox(width: 8), Text('Mức độ ưu tiên: ${item['priority'] == 1 ? 'Cao' : item['priority'] == 2 ? 'Trung bình' : 'Thấp'}', style: TextStyle(fontWeight: FontWeight.bold, color: item['priority'] == 1 ? Colors.red : item['priority'] == 2 ? Colors.orange : Colors.green))]),
                const SizedBox(height: 16),
                Row(children: [const Icon(Icons.play_circle_outline, size: 20, color: Colors.grey), const SizedBox(width: 8), Text('Bắt đầu: ${targetTime != null ? DateFormat('dd/MM/yyyy - HH:mm').format(targetTime) : 'Không có'}', style: const TextStyle(fontSize: 15))]),
                const SizedBox(height: 12),
                Row(children: [const Icon(Icons.stop_circle_outlined, size: 20, color: Colors.grey), const SizedBox(width: 8), Text('Hạn chót: ${item['dueDate'] != null ? DateFormat('dd/MM/yyyy - HH:mm').format((item['dueDate'] as Timestamp).toDate()) : 'Không có'}', style: const TextStyle(fontSize: 15))]),
              ] else ...[
                if (item['location'] != null && item['location'].toString().isNotEmpty) ...[
                  Row(children: [const Icon(Icons.location_on_outlined, size: 20, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(item['location'], style: const TextStyle(fontSize: 15)))]),
                  const SizedBox(height: 16),
                ],
                if (item['note'] != null && item['note'].toString().isNotEmpty) ...[
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.edit_note, size: 20, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(item['note'], style: const TextStyle(fontSize: 15)))]),
                  const SizedBox(height: 16),
                ],
                Row(children: [const Icon(Icons.play_circle_outline, size: 20, color: Colors.grey), const SizedBox(width: 8), Text('Bắt đầu: ${targetTime != null ? DateFormat('dd/MM/yyyy - HH:mm').format(targetTime) : 'Không có'}', style: const TextStyle(fontSize: 15))]),
                const SizedBox(height: 12),
                Row(children: [const Icon(Icons.stop_circle_outlined, size: 20, color: Colors.grey), const SizedBox(width: 8), Text('Kết thúc: ${item['endTime'] != null ? DateFormat('dd/MM/yyyy - HH:mm').format((item['endTime'] as Timestamp).toDate()) : 'Không có'}', style: const TextStyle(fontSize: 15))]),
              ],

              if (showWarning) ...[
                 const SizedBox(height: 20),
                 Container(
                   padding: const EdgeInsets.all(12),
                   decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.red.shade200)),
                   child: Row(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24), 
                       const SizedBox(width: 12),
                       Expanded(
                         child: Column(
                           crossAxisAlignment: CrossAxisAlignment.start,
                           children: [
                             Text('Cảnh báo thời tiết', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red.shade800)), 
                             const SizedBox(height: 4),
                             Text('Dự báo lúc ${DateFormat('HH:mm').format(targetTime!)} có $forecastWarning. Bạn nên cân nhắc dời lịch hoạt động!', style: TextStyle(color: Colors.red.shade900, fontSize: 13, height: 1.4)),
                           ],
                         )
                       ),
                     ]
                   )
                 )
              ],

              const SizedBox(height: 30),
              SizedBox(width: double.infinity, height: 45, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade200, foregroundColor: Colors.black87, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: () => Navigator.pop(context), child: const Text('ĐÓNG', style: TextStyle(fontWeight: FontWeight.bold))))
            ]
          )
        );
      }
    );
  }

 Widget _buildItemCard(Map<String, dynamic> item) {
    final docId = item['docId'];
    final isTask = item['collection'] == 'tasks';
    bool isDone = item['status'] == 'Completed';

    DateTime? startTarget = isTask 
        ? (item['startDate'] != null ? (item['startDate'] as Timestamp).toDate() : null) 
        : (item['startTime'] != null ? (item['startTime'] as Timestamp).toDate() : null);
        
    DateTime? endTarget = isTask 
        ? (item['dueDate'] != null ? (item['dueDate'] as Timestamp).toDate() : null) 
        : (item['endTime'] != null ? (item['endTime'] as Timestamp).toDate() : null);

    String? forecastWarning = startTarget != null && !isDone ? _getForecastWarning(startTarget) : null;
    bool showWarning = forecastWarning != null && item['type'] == 'Ngoài trời';

    String bannerText = '';
    Color bannerColor = Colors.transparent;

    if (isDone) {
      bannerText = 'Hoàn thành';
      bannerColor = Colors.green.shade600;
    } else {
      if (endTarget != null) {
        final now = DateTime.now();
        if (endTarget.isBefore(now)) {
          bannerText = 'Trễ hạn'; 
          bannerColor = Colors.redAccent.shade700;
        } else if (endTarget.difference(now).inHours <= 24) {
          bannerText = 'Sắp đến hạn'; 
          bannerColor = Colors.orange.shade700; 
        } else {
          bannerText = 'Chưa hoàn thành';
          bannerColor = Colors.black87;
        }
      } else {
        bannerText = 'Chưa hoàn thành';
        bannerColor = Colors.black87;
      }
    }

    bool isOverdue = bannerText == 'Trễ hạn';
    String timeDisplay = endTarget != null ? DateFormat('dd/MM/yyyy - HH:mm').format(endTarget) : 'Không có hạn';
    
    Color iconColor = isTask 
      ? (item['priority'] == 1 ? Colors.red : (item['priority'] == 2 ? Colors.orange : Colors.green))
      : Colors.purple;
      
    IconData iconData = isTask ? Icons.assignment : Icons.self_improvement;

    return Dismissible(
      key: Key(docId), direction: DismissDirection.endToStart,
      background: Container(color: Colors.redAccent, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: const Icon(Icons.delete, color: Colors.white)),
      onDismissed: (direction) => FirebaseFirestore.instance.collection(item['collection']).doc(docId).delete(),
      child: Card(
        clipBehavior: Clip.hardEdge, 
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: isOverdue ? Colors.redAccent.withOpacity(0.5) : Colors.grey.shade200, width: 1)),
        color: isDone ? Colors.grey.shade50 : Colors.white,
        child: Stack(
          children: [
            ListTile(
              onTap: () => _showItemDetails(item), 
              leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Icon(iconData, color: iconColor)),
              title: Text(item['title'] ?? '', style: TextStyle(fontWeight: FontWeight.bold, decoration: isDone ? TextDecoration.lineThrough : TextDecoration.none, color: isDone ? Colors.grey : Colors.black87)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(isTask ? Icons.access_time_filled : Icons.play_circle_outline, size: 14, color: isOverdue ? Colors.red : Colors.grey), 
                        const SizedBox(width: 4), 
                        // DÙNG EXPANDED ĐỂ CHỐNG TRÀN VIỀN (FIX LỖI)
                        Expanded(
                          child: Text(isTask 
                            ? (isOverdue ? 'Trễ hạn ($timeDisplay)' : timeDisplay) 
                            : 'Bắt đầu: ${startTarget != null ? DateFormat('dd/MM - HH:mm').format(startTarget) : ''}', 
                            style: TextStyle(fontSize: 13, fontWeight: isOverdue ? FontWeight.bold : FontWeight.normal, color: isOverdue ? Colors.red : Colors.grey.shade700),
                            maxLines: 2, // Cho phép rớt xuống tối đa 2 dòng nếu quá dài
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      ]
                    ),
                  ),
                  if (showWarning) 
                    Padding(padding: const EdgeInsets.only(top: 4), child: Row(children: [const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 14), const SizedBox(width: 4), Expanded(child: Text('Thời tiết xấu, cân nhắc dời lịch!', style: TextStyle(color: Colors.redAccent.shade700, fontSize: 11, fontWeight: FontWeight.bold)))])),
                ],
              ),
              trailing: Checkbox(
                value: isDone, activeColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)), 
                onChanged: (val) {
                  FirebaseFirestore.instance.collection(item['collection']).doc(docId).update({'status': val == true ? 'Completed' : 'Pending', 'updatedAt': FieldValue.serverTimestamp()});
                }
              ),
            ),
            Positioned(
              top: 0, right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: bannerColor, borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(10))),
                child: Text(bannerText, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              )
            )
          ],
        ),
      ),
    );
  }
  void _showTaskForm([String? docId, Map<String, dynamic>? existingTask]) {
    final titleCtrl = TextEditingController(text: existingTask?['title'] ?? '');
    final descCtrl = TextEditingController(text: existingTask?['description'] ?? '');
    int priority = existingTask?['priority'] ?? 2; 
    String taskType = existingTask?['type'] ?? 'Trong nhà';
    
    DateTime? startDate; TimeOfDay? startTime;
    DateTime? dueDate; TimeOfDay? dueTime;

    if (existingTask != null) {
      if (existingTask['startDate'] != null) {
        final d = (existingTask['startDate'] as Timestamp).toDate();
        startDate = d; startTime = TimeOfDay.fromDateTime(d);
      }
      if (existingTask['dueDate'] != null) {
        final d = (existingTask['dueDate'] as Timestamp).toDate();
        dueDate = d; dueTime = TimeOfDay.fromDateTime(d);
      }
    }

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView( 
            padding: const EdgeInsets.only(left: 20, right: 20, top: 24, bottom: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(docId == null ? 'THÊM CÔNG VIỆC' : 'SỬA CÔNG VIỆC', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blueAccent)), const SizedBox(height: 16),
                
                TextField(controller: titleCtrl, decoration: InputDecoration(labelText: 'Tiêu đề công việc (*)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.title))), const SizedBox(height: 12),
                TextField(controller: descCtrl, maxLines: 2, decoration: InputDecoration(labelText: 'Mô tả chi tiết', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.description))), const SizedBox(height: 12),
                
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        isExpanded: true, value: priority, 
                        decoration: InputDecoration(labelText: 'Độ ưu tiên', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50), 
                        items: const [
                          DropdownMenuItem(value: 1, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Cao', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))), 
                          DropdownMenuItem(value: 2, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Trung bình', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)))), 
                          DropdownMenuItem(value: 3, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Thấp', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))))
                        ], 
                        onChanged: (val) => setModalState(() => priority = val!)
                      )
                    ), 
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true, value: taskType, 
                        decoration: InputDecoration(labelText: 'Hoạt động', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50), 
                        items: const [
                          DropdownMenuItem(value: 'Trong nhà', child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Trong nhà', style: TextStyle(fontWeight: FontWeight.bold)))), 
                          DropdownMenuItem(value: 'Ngoài trời', child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Ngoài trời', style: TextStyle(fontWeight: FontWeight.bold))))
                        ], 
                        onChanged: (val) => setModalState(() => taskType = val!)
                      )
                    ),
                  ],
                ), const SizedBox(height: 16),
                
                const Align(alignment: Alignment.centerLeft, child: Text('Thời gian bắt đầu:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))), const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null) setModalState(() => startDate = d); }, icon: const Icon(Icons.calendar_month, size: 18), label: Text(startDate == null ? 'Chọn Ngày' : DateFormat('dd/MM/yyyy').format(startDate!)))), const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final t = await showTimePicker(context: context, initialTime: startTime ?? TimeOfDay.now()); if (t != null) setModalState(() => startTime = t); }, icon: const Icon(Icons.access_time, size: 18), label: Text(startTime == null ? 'Chọn Giờ' : startTime!.format(context)))),
                  ],
                ), const SizedBox(height: 12),
                const Align(alignment: Alignment.centerLeft, child: Text('Hạn chót (Due Date):', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))), const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: dueDate ?? startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null) setModalState(() => dueDate = d); }, icon: const Icon(Icons.calendar_month, size: 18), label: Text(dueDate == null ? 'Chọn Ngày' : DateFormat('dd/MM/yyyy').format(dueDate!)))), const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final t = await showTimePicker(context: context, initialTime: dueTime ?? TimeOfDay.now()); if (t != null) setModalState(() => dueTime = t); }, icon: const Icon(Icons.access_time, size: 18), label: Text(dueTime == null ? 'Chọn Giờ' : dueTime!.format(context)))),
                  ],
                ), const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity, height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent.shade700, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty) { _showSnackBar('Tiêu đề không được để trống!', Colors.redAccent); return; }
                      if (startDate == null || startTime == null || dueDate == null || dueTime == null) { _showSnackBar('Vui lòng chọn đầy đủ thời gian!', Colors.redAccent); return; }
                      DateTime fullStart = _combineDateAndTime(startDate!, startTime!);
                      DateTime fullDue = _combineDateAndTime(dueDate!, dueTime!);
                      if (fullDue.isBefore(fullStart)) { _showSnackBar('Hạn chót phải sau Thời gian bắt đầu!', Colors.redAccent); return; }

                      final taskData = {
                        'title': titleCtrl.text.trim(), 'description': descCtrl.text.trim(), 'priority': priority, 'type': taskType,
                        'startDate': Timestamp.fromDate(fullStart), 'dueDate': Timestamp.fromDate(fullDue), 'dateStr': DateFormat('dd/MM/yyyy').format(dueDate!), 
                        'updatedAt': FieldValue.serverTimestamp(), 'userId': _user?.uid, 
                      };

                      if (docId == null) {
                        taskData['status'] = 'Pending'; taskData['createdAt'] = FieldValue.serverTimestamp();
                        await FirebaseFirestore.instance.collection('tasks').add(taskData);
                        _showSnackBar('Lưu Công việc thành công!', Colors.green);
                      } else {
                        await FirebaseFirestore.instance.collection('tasks').doc(docId).update(taskData);
                        _showSnackBar('Cập nhật Công việc thành công!', Colors.blueAccent);
                      }
                      if (mounted) Navigator.pop(context);
                    },
                    child: Text(docId == null ? 'LƯU CÔNG VIỆC' : 'CẬP NHẬT', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ), const SizedBox(height: 10), 
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPersonalTimeForm([String? docId, Map<String, dynamic>? existingData]) {
    final titleCtrl = TextEditingController(text: existingData?['title'] ?? '');
    final locationCtrl = TextEditingController(text: existingData?['location'] ?? '');
    final noteCtrl = TextEditingController(text: existingData?['note'] ?? '');
    String taskType = existingData?['type'] ?? 'Trong nhà';
    
    DateTime? startDate; TimeOfDay? startTime;
    DateTime? endDate; TimeOfDay? endTime;

    if (existingData != null) {
      if (existingData['startTime'] != null) {
        final d = (existingData['startTime'] as Timestamp).toDate();
        startDate = d; startTime = TimeOfDay.fromDateTime(d);
      }
      if (existingData['endTime'] != null) {
        final d = (existingData['endTime'] as Timestamp).toDate();
        endDate = d; endTime = TimeOfDay.fromDateTime(d);
      }
    }

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView( 
            padding: const EdgeInsets.only(left: 20, right: 20, top: 24, bottom: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(docId == null ? 'THỜI GIAN CÁ NHÂN' : 'SỬA CÁ NHÂN', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.purple)), const SizedBox(height: 16),
                
                TextField(controller: titleCtrl, decoration: InputDecoration(labelText: 'Tên hoạt động (*)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.purple.shade50, prefixIcon: const Icon(Icons.self_improvement, color: Colors.purple))), const SizedBox(height: 12),
                TextField(controller: locationCtrl, decoration: InputDecoration(labelText: 'Địa điểm', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.location_on_outlined))), const SizedBox(height: 12),
                
                DropdownButtonFormField<String>(
                  isExpanded: true, value: taskType, 
                  decoration: InputDecoration(labelText: 'Hoạt động', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.directions_run, color: Colors.grey)), 
                  items: const [
                    DropdownMenuItem(value: 'Trong nhà', child: Text('Trong nhà', style: TextStyle(fontWeight: FontWeight.bold))), 
                    DropdownMenuItem(value: 'Ngoài trời', child: Text('Ngoài trời', style: TextStyle(fontWeight: FontWeight.bold)))
                  ], 
                  onChanged: (val) => setModalState(() => taskType = val!)
                ), const SizedBox(height: 12),

                TextField(controller: noteCtrl, maxLines: 2, decoration: InputDecoration(labelText: 'Ghi chú', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: true, fillColor: Colors.grey.shade50, prefixIcon: const Icon(Icons.edit_note))), const SizedBox(height: 16),

                const Align(alignment: Alignment.centerLeft, child: Text('Bắt đầu:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))), const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null) setModalState(() => startDate = d); }, icon: const Icon(Icons.calendar_month, size: 18, color: Colors.purple), label: Text(startDate == null ? 'Chọn Ngày' : DateFormat('dd/MM/yyyy').format(startDate!), style: const TextStyle(color: Colors.purple)))), const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final t = await showTimePicker(context: context, initialTime: startTime ?? TimeOfDay.now()); if (t != null) setModalState(() => startTime = t); }, icon: const Icon(Icons.access_time, size: 18, color: Colors.purple), label: Text(startTime == null ? 'Chọn Giờ' : startTime!.format(context), style: const TextStyle(color: Colors.purple)))),
                  ],
                ), const SizedBox(height: 12),

                const Align(alignment: Alignment.centerLeft, child: Text('Kết thúc:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))), const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: endDate ?? startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null) setModalState(() => endDate = d); }, icon: const Icon(Icons.calendar_month, size: 18, color: Colors.purple), label: Text(endDate == null ? 'Chọn Ngày' : DateFormat('dd/MM/yyyy').format(endDate!), style: const TextStyle(color: Colors.purple)))), const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () async { final t = await showTimePicker(context: context, initialTime: endTime ?? TimeOfDay.now()); if (t != null) setModalState(() => endTime = t); }, icon: const Icon(Icons.access_time, size: 18, color: Colors.purple), label: Text(endTime == null ? 'Chọn Giờ' : endTime!.format(context), style: const TextStyle(color: Colors.purple)))),
                  ],
                ), const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity, height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent.shade700, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty) { _showSnackBar('Tiêu đề không được để trống!', Colors.redAccent); return; }
                      if (startDate == null || startTime == null || endDate == null || endTime == null) { _showSnackBar('Vui lòng chọn đầy đủ thời gian!', Colors.redAccent); return; }
                      DateTime fullStart = _combineDateAndTime(startDate!, startTime!);
                      DateTime fullEnd = _combineDateAndTime(endDate!, endTime!);
                      if (fullEnd.isBefore(fullStart)) { _showSnackBar('Thời gian kết thúc phải sau bắt đầu!', Colors.redAccent); return; }

                      final timeData = {
                        'taskId': null, 'title': titleCtrl.text.trim(), 'location': locationCtrl.text.trim(), 'note': noteCtrl.text.trim(), 'type': taskType,
                        'startTime': Timestamp.fromDate(fullStart), 'endTime': Timestamp.fromDate(fullEnd), 'userId': _user?.uid, 
                      };

                      if (docId == null) {
                        timeData['status'] = 'Pending';
                        timeData['createdAt'] = FieldValue.serverTimestamp();
                        await FirebaseFirestore.instance.collection('time_management').add(timeData);
                        _showSnackBar('Đã thêm Thời gian cá nhân!', Colors.green);
                      } else {
                        await FirebaseFirestore.instance.collection('time_management').doc(docId).update(timeData);
                        _showSnackBar('Cập nhật Thời gian cá nhân thành công!', Colors.blueAccent);
                      }
                      if (mounted) Navigator.pop(context);
                    },
                    child: Text(docId == null ? 'LƯU CÁ NHÂN' : 'CẬP NHẬT', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ), const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_currentIndex) {
      case 0: return _buildHomeTab();
      case 1: return CalendarTab(user: _user, onShowDetails: _showItemDetails); 
      case 2: return AnalyticsTab(user: _user); 
      case 3: return ProfileTab(user: _user);   
      default: return _buildHomeTab();
    }
  }

  Widget _buildHomeTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const WeatherDetailScreen())),
            child: WeatherBox(isLoaded: _isWeatherLoaded, temp: _currentTemp, desc: _currentDesc, condition: _currentCondition, locationName: _locationName, minTemp: _minTemp, maxTemp: _maxTemp, bgGradients: _getWeatherGradient(_currentCondition), iconAsset: _getWeatherIcon(_currentCondition)),
          ),
        ),

        SizedBox(
          height: 40,
          child: ListView.builder(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _filterOptions.length,
            itemBuilder: (context, index) {
              final filter = _filterOptions[index]; final isSelected = _currentFilter == filter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(filter, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? Colors.white : Colors.black87)),
                  selected: isSelected, selectedColor: Colors.blueAccent.shade700, backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? Colors.blueAccent : Colors.grey.shade300)),
                  onSelected: (selected) { if (selected) setState(() => _currentFilter = filter); },
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('tasks').snapshots(),
            builder: (context, taskSnapshot) {
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('time_management').snapshots(),
                builder: (context, timeSnapshot) {
                  if (taskSnapshot.hasError || timeSnapshot.hasError) return const Center(child: Text('Đã xảy ra lỗi!'));
                  if (taskSnapshot.connectionState == ConnectionState.waiting || timeSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                  final taskDocs = taskSnapshot.data!.docs;
                  final timeDocs = timeSnapshot.data!.docs;
                  final DateTime today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day); 

                  List<Map<String, dynamic>> combinedList = [];

                  for (var doc in taskDocs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['userId'] != _user?.uid) continue;
                    
                    data['docId'] = doc.id;
                    data['collection'] = 'tasks';
                    final bool isDone = data['status'] == 'Completed';
                    DateTime? dueDate = data['dueDate'] != null ? (data['dueDate'] as Timestamp).toDate() : null;

                    if (_currentFilter == 'Đã xong' && !isDone) continue;
                    if (_currentFilter != 'Đã xong' && _currentFilter != 'Tất cả' && _currentFilter != 'Trễ hạn' && isDone) continue; 

                    if (_currentFilter == 'Trễ hạn') {
                      if (isDone || dueDate == null || !dueDate.isBefore(DateTime.now())) continue;
                    } else if (dueDate != null) {
                      DateTime taskDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
                      if (_currentFilter == 'Hôm nay' && !taskDay.isAtSameMomentAs(today)) continue;
                      if (_currentFilter == 'Sắp tới' && !taskDay.isAfter(today)) continue;
                    } else if (_currentFilter == 'Hôm nay' || _currentFilter == 'Sắp tới') {
                      continue; 
                    }
                    combinedList.add(data);
                  }

                  for (var doc in timeDocs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['userId'] != _user?.uid) continue;
                    
                    data['docId'] = doc.id;
                    data['collection'] = 'time_management';
                    final bool isDone = data['status'] == 'Completed';
                    DateTime? startTime = data['startTime'] != null ? (data['startTime'] as Timestamp).toDate() : null;
                    DateTime? endTime = data['endTime'] != null ? (data['endTime'] as Timestamp).toDate() : null;

                    if (_currentFilter == 'Đã xong' && !isDone) continue;
                    if (_currentFilter != 'Đã xong' && _currentFilter != 'Tất cả' && _currentFilter != 'Trễ hạn' && isDone) continue; 

                    if (_currentFilter == 'Trễ hạn') {
                      if (isDone || endTime == null || !endTime.isBefore(DateTime.now())) continue;
                    } else if (startTime != null) {
                      DateTime eventDay = DateTime(startTime.year, startTime.month, startTime.day);
                      if (_currentFilter == 'Hôm nay' && !eventDay.isAtSameMomentAs(today)) continue;
                      if (_currentFilter == 'Sắp tới' && !eventDay.isAfter(today)) continue;
                    } else if (_currentFilter == 'Hôm nay' || _currentFilter == 'Sắp tới') {
                      continue;
                    }
                    combinedList.add(data);
                  }

                  combinedList.sort((a, b) {
                    DateTime? timeA = a['collection'] == 'tasks' ? (a['dueDate'] as Timestamp?)?.toDate() : (a['startTime'] as Timestamp?)?.toDate();
                    DateTime? timeB = b['collection'] == 'tasks' ? (b['dueDate'] as Timestamp?)?.toDate() : (b['startTime'] as Timestamp?)?.toDate();
                    if (timeA == null && timeB == null) return 0;
                    if (timeA == null) return 1;
                    if (timeB == null) return -1;
                    return timeA.compareTo(timeB);
                  });

                  if (combinedList.isEmpty) {
                    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.task_alt, size: 60, color: Colors.grey.shade300), const SizedBox(height: 16), Text('Không có dữ liệu ở mục "$_currentFilter".', style: const TextStyle(color: Colors.grey))]));
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80), itemCount: combinedList.length,
                    itemBuilder: (context, index) {
                      return _buildItemCard(combinedList[index]);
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

  Widget _buildMenuButton({required String label, required IconData icon, required Color color}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 36), 
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(title: const Text('SMART TASK', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)), backgroundColor: Colors.white, foregroundColor: Colors.black87, elevation: 0.5, centerTitle: true),
      
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: _buildBody(), 
            ),

            if (_currentIndex == 0 || _currentIndex == 1) 
              Positioned(
                bottom: 20, right: 16,
                child: FloatingActionButton(
                  heroTag: 'ai_btn',
                  backgroundColor: Colors.purpleAccent.shade700,
                  onPressed: _showAIAssistant,
                  elevation: 6,
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
                ),
              ),

            AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                if (_animationController.value == 0.0) return const SizedBox.shrink();

                double safeScale = _animationController.value;
                double overlayOpacity = (0.6 * _animationController.value).clamp(0.0, 1.0);

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: _toggleMenu,
                        child: Container(color: Colors.black.withOpacity(overlayOpacity)),
                      ),
                    ),
                    
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Center(
                        child: Transform(
                          alignment: Alignment.bottomCenter, 
                          transform: Matrix4.identity()
                            ..rotateZ((1.0 - _menuAnimation.value) * -math.pi) 
                            ..scale(safeScale), 
                          child: Container(
                            width: 280, height: 140, 
                            decoration: const BoxDecoration(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(140)), 
                              boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 15, offset: Offset(0, -2))],
                            ),
                            clipBehavior: Clip.hardEdge, 
                            child: Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    color: Colors.blue.shade50, 
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => _handleRadialTap(() => _showTaskForm()),
                                        child: Center(child: Padding(padding: const EdgeInsets.only(left: 10, top: 25), child: _buildMenuButton(label: 'Công việc', icon: Icons.assignment_outlined, color: Colors.blue.shade700))),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    color: Colors.purple.shade50, 
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => _handleRadialTap(() => _showPersonalTimeForm()),
                                        child: Center(child: Padding(padding: const EdgeInsets.only(right: 10, top: 25), child: _buildMenuButton(label: 'Cá nhân', icon: Icons.self_improvement, color: Colors.purple.shade700))),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }
            ),
          ],
        ),
      ),

      bottomNavigationBar: BottomAppBar(
        elevation: 8, color: Colors.white,
        child: SizedBox(
          height: 65,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [_buildNavItem(icon: Icons.home_filled, label: 'Trang chủ', index: 0), _buildNavItem(icon: Icons.calendar_month, label: 'Lịch', index: 1)]),
              
              InkWell(
                onTap: _toggleMenu,
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 46, width: 46,
                  decoration: BoxDecoration(
                    color: _isMenuOpen ? Colors.redAccent : Colors.blueAccent.shade700,
                    borderRadius: BorderRadius.circular(_isMenuOpen ? 23 : 12),
                    boxShadow: [BoxShadow(color: (_isMenuOpen ? Colors.redAccent : Colors.blueAccent).withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                  ),
                  child: RotationTransition(
                    turns: _rotateAnimation, 
                    child: const Icon(Icons.add, color: Colors.white, size: 28),
                  ),
                ),
              ),

              Row(children: [_buildNavItem(icon: Icons.bar_chart, label: 'Thống kê', index: 2), _buildNavItem(icon: Icons.person_outline, label: 'Cá nhân', index: 3)]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({required IconData icon, required String label, required int index}) {
    final isSelected = _currentIndex == index; final color = isSelected ? Colors.blueAccent.shade700 : Colors.grey.shade500;
    return MaterialButton(minWidth: 60, padding: EdgeInsets.zero, onPressed: () => setState(() => _currentIndex = index), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: color, size: 26), const SizedBox(height: 4), Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal))]));
  }
}