import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/weather_service.dart';

class WeatherDetailScreen extends StatefulWidget {
  const WeatherDetailScreen({super.key});

  @override
  State<WeatherDetailScreen> createState() => _WeatherDetailScreenState();
}

class _WeatherDetailScreenState extends State<WeatherDetailScreen> {
  bool _isLoading = true;
  Map<String, List<dynamic>> _groupedForecast = {};
  String _selectedDate = '';

  @override
  void initState() {
    super.initState();
    _fetchForecast();
  }

  Future<void> _fetchForecast() async {
    setState(() => _isLoading = true);
    final data = await WeatherService.getForecast();
    
    if (data != null && mounted) {
      final list = data['list'] as List<dynamic>;
      final Map<String, List<dynamic>> tempGroup = {};
      final now = DateTime.now();

      for (var item in list) {
        // =================================================================
        // SỬA LỖI MÚI GIỜ: Dùng timestamp (dt) để chuyển đổi sang Local Time
        // =================================================================
        int timestamp = item['dt'] as int;
        DateTime localTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toLocal();
        
        // Lọc bỏ những khung giờ thuộc về ngày hôm qua (Quá khứ)
        if (localTime.isBefore(DateTime(now.year, now.month, now.day))) {
          continue;
        }

        // Lấy ngày chuẩn theo giờ địa phương
        final dateStr = DateFormat('yyyy-MM-dd').format(localTime);
        
        if (!tempGroup.containsKey(dateStr)) {
          tempGroup[dateStr] = [];
        }
        tempGroup[dateStr]!.add(item);
      }

      setState(() {
        _groupedForecast = tempGroup;
        if (tempGroup.isNotEmpty) {
          _selectedDate = tempGroup.keys.first; // Mặc định chọn ngày đầu tiên (Hôm nay)
        }
        _isLoading = false;
      });
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Hàm chuyển đổi icon
  IconData _getWeatherIcon(String condition) {
    if (condition == 'Rain' || condition == 'Drizzle') return Icons.water_drop;
    if (condition == 'Clear') return Icons.wb_sunny;
    if (condition == 'Thunderstorm') return Icons.flash_on;
    return Icons.cloud;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dự báo thời tiết 5 ngày', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
        actions: [
          // Nút bấm làm mới thủ công
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchForecast,
          )
        ],
      ),
      // Bọc toàn bộ bằng RefreshIndicator để tạo tính năng Vuốt xuống làm mới
      body: RefreshIndicator(
        onRefresh: _fetchForecast,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _groupedForecast.isEmpty
                ? ListView( // Phải dùng ListView thì RefreshIndicator mới hoạt động được
                    children: const [
                      SizedBox(height: 300),
                      Center(child: Text('Không thể tải dữ liệu. Hãy vuốt xuống để thử lại!'))
                    ],
                  )
                : Column(
                    children: [
                      // --- THANH CHỌN NGÀY (NẰM NGANG) ---
                      Container(
                        height: 70,
                        color: Colors.blueAccent.shade100,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _groupedForecast.keys.length,
                          itemBuilder: (context, index) {
                            final date = _groupedForecast.keys.elementAt(index);
                            final isSelected = date == _selectedDate;
                            final displayDate = DateFormat('dd/MM').format(DateTime.parse(date));
                            
                            // Nếu là ngày hiện tại thì ghi chữ "Hôm nay"
                            final isToday = date == DateFormat('yyyy-MM-dd').format(DateTime.now());

                            return GestureDetector(
                              onTap: () => setState(() => _selectedDate = date),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                decoration: BoxDecoration(
                                  color: isSelected ? Colors.white : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white, width: 1),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  isToday ? 'Hôm nay' : displayDate,
                                  style: TextStyle(
                                    color: isSelected ? Colors.blueAccent : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // --- DANH SÁCH GIỜ CỦA NGÀY ĐÃ CHỌN (NẰM DỌC) ---
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _groupedForecast[_selectedDate]!.length,
                          itemBuilder: (context, index) {
                            final item = _groupedForecast[_selectedDate]![index];
                            
                            // Lấy giờ dựa trên Local Time (Giờ Việt Nam)
                            final timestamp = item['dt'] as int;
                            final localTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toLocal();
                            final timeStr = DateFormat('HH:mm').format(localTime);
                            
                            final temp = item['main']['temp'].round();
                            final desc = item['weather'][0]['description'] as String;
                            final condition = item['weather'][0]['main'];

                            // Chống crash lỗi chuỗi rỗng
                            String displayDesc = '';
                            if (desc.isNotEmpty) {
                              displayDesc = desc[0].toUpperCase() + desc.substring(1);
                            }

                            return Card(
                              elevation: 2,
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                leading: Text(
                                  timeStr,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blueAccent),
                                ),
                                title: Row(
                                  children: [
                                    Icon(_getWeatherIcon(condition), color: condition == 'Clear' ? Colors.orange : Colors.blue),
                                    const SizedBox(width: 8),
                                    Text('$temp°C', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                subtitle: Text(displayDesc),
                                // Cảnh báo thời tiết xấu ngay trong từng khung giờ
                                trailing: (condition == 'Rain' || condition == 'Thunderstorm')
                                    ? const Icon(Icons.warning_amber_rounded, color: Colors.redAccent)
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}