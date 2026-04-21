import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:intl/intl.dart';

class AIService {
  // 🛑 DÁN API KEY CỦA BẠN VÀO ĐÂY 🛑
  static const String _apiKey = 'AIzaSyCeDiD-r1zhEqXlSUVYsUosufAvVgrKwIM';

  // Hàm trả về cả Message (để chat) và trạng thái có tạo lịch hay không
  static Future<Map<String, dynamic>> processCommand({
    required String input, 
    required String? userId,
    required String weatherContext,
    required String scheduleContext,
    required String currentTimeContext,
  }) async {
    if (_apiKey == 'YOUR_API_KEY_HERE') {
      throw Exception('Bạn chưa điền API Key của Gemini vào code!');
    }

    try {
      final model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: _apiKey);

      // KỸ THUẬT PROMPT ENGINEERING ĐƯỢC TỐI ƯU HÓA:
      // - Huấn luyện rõ "đạp xe", "thể thao" thuộc về Cá nhân
      // - Nhấn mạnh "Ngoài trời"
      final prompt = '''
      Bạn là "Trợ lý Smart Task" thân thiện, vui vẻ.
      Thông tin hiện tại của người dùng:
      - Thời gian lúc này: $currentTimeContext
      - Thời tiết khu vực: $weatherContext
      - Lịch trình đang chờ: 
      $scheduleContext

      Người dùng vừa nói: "$input"

      Nhiệm vụ: Phân tích câu nói và TRẢ VỀ DUY NHẤT 1 ĐOẠN JSON chuẩn (Không dùng markdown, không có text dư thừa).
      - Nếu người dùng HỎI THÔNG TIN (thời tiết, lịch trình, chào hỏi), hãy gán "action": "chat" và trả lời tự nhiên.
      - Nếu người dùng YÊU CẦU LÊN LỊCH/TẠO CÔNG VIỆC, hãy gán "action": "create" và điền các trường còn lại.

      Cấu trúc JSON bắt buộc:
      {
        "action": "chat" hoặc "create",
        "message": "Câu trả lời của bạn gửi cho người dùng (Ví dụ: 'Hôm nay bạn có 2 việc...', hoặc 'Mình đã lên lịch đạp xe cho bạn nhé!')",
        "category": "task" hoặc "personal" (QUAN TRỌNG: Học tập, làm việc, đồ án, deadline = "task". Còn Giải trí, sinh hoạt, thể thao, ĐẠP XE, chạy bộ, đi dạo, cà phê = "personal"),
        "title": "Tên công việc ngắn gọn (Nếu action='chat', để rỗng '')",
        "location": "Địa điểm (nếu có nhắc đến)",
        "date_offset": Số ngày cộng thêm (Hôm nay=0, Ngày mai=1, Ngày mốt=2),
        "hour": Giờ bắt đầu (0-23),
        "minute": Phút bắt đầu (0-59),
        "duration_minutes": Thời lượng tính bằng phút (Mặc định 60 phút nếu không nhắc đến),
        "priority": Độ ưu tiên (1=Cao, 2=Trung bình, 3=Thấp),
        "type": "Ngoài trời" hoặc "Trong nhà" (QUAN TRỌNG: Đạp xe, chạy bộ, đi dạo, bơi lội, bóng đá luôn luôn là "Ngoài trời")
      }
      Nếu không có thời gian bắt đầu cụ thể, mặc định là 8 giờ 0 phút.
      ''';

      final response = await model.generateContent([Content.text(prompt)]);
      
      String responseText = response.text ?? '{}';
      responseText = responseText.replaceAll('```json', '').replaceAll('```', '').trim();
      final data = jsonDecode(responseText);

      String action = data['action'] ?? 'chat';
      String aiMessage = data['message'] ?? 'Mình không hiểu rõ ý bạn lắm!';

      if (action == 'create') {
        String category = data['category'] ?? 'task';
        String title = data['title'] ?? 'Hoạt động AI';
        String location = data['location'] ?? '';
        int dateOffset = data['date_offset'] ?? 0;
        int hour = data['hour'] ?? 8;
        int minute = data['minute'] ?? 0;
        int durationMinutes = data['duration_minutes'] ?? 60; 
        int priority = data['priority'] ?? 2;
        String taskType = data['type'] ?? 'Trong nhà';

        DateTime now = DateTime.now();
        DateTime targetDate = now.add(Duration(days: dateOffset));
        DateTime fullStart = DateTime(targetDate.year, targetDate.month, targetDate.day, hour, minute);
        DateTime fullEnd = fullStart.add(Duration(minutes: durationMinutes));

        String displayTitle = title[0].toUpperCase() + title.substring(1);

        if (category == 'personal') {
          final timeData = {
            'taskId': null, 
            'title': displayTitle, 
            'location': location,
            'note': input, // <-- LƯU TOÀN BỘ CÂU NHẬP CỦA NGƯỜI DÙNG VÀO GHI CHÚ
            'type': taskType,
            'startTime': Timestamp.fromDate(fullStart), 
            'endTime': Timestamp.fromDate(fullEnd), 
            'status': 'Pending', 
            'createdAt': FieldValue.serverTimestamp(), 
            'userId': userId, 
          };
          await FirebaseFirestore.instance.collection('time_management').add(timeData);
        } else {
          final taskData = {
            'title': displayTitle, 
            'description': input, // <-- LƯU TOÀN BỘ CÂU NHẬP CỦA NGƯỜI DÙNG VÀO MÔ TẢ
            'priority': priority,
            'type': taskType, 
            'startDate': Timestamp.fromDate(fullStart),
            'dueDate': Timestamp.fromDate(fullEnd), 
            'dateStr': DateFormat('dd/MM/yyyy').format(fullEnd), 
            'status': 'Pending', 
            'createdAt': FieldValue.serverTimestamp(), 
            'updatedAt': FieldValue.serverTimestamp(),
            'userId': userId, 
          };
          await FirebaseFirestore.instance.collection('tasks').add(taskData);
        }
      }

      // Trả về dữ liệu để hiển thị lên khung chat
      return {
        'action': action,
        'message': aiMessage,
      };

    } catch (e) {
      throw Exception('Lỗi kết nối Gemini API: $e');
    }
  }
}