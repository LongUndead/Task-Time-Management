import 'package:googleapis/calendar/v3.dart';
import 'package:google_sign_in/google_sign_in.dart';
// Cần thêm logic xác thực OAuth2 tại đây
class CalendarService {
  static Future<void> addToGoogleCalendar(String title, DateTime startTime) async {
    // Logic: 1. Sign In -> 2. Get Auth Client -> 3. Create Event -> 4. Insert
    print('Đang đồng bộ "$title" lên Google Calendar...');
  }
}