import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherService {
  // TODO: Dán API Key OpenWeatherMap của bạn vào đây
  static const String _apiKey = 'b6d579f2f8569821053b30159385c92f';
  
  // Mặc định lấy thời tiết TP.HCM, bạn có thể đổi thành tên tỉnh thành khác
  static const String _city = 'Ho Chi Minh'; 

  static Future<Map<String, dynamic>?> getWeather() async {
    // Gọi API: Đổi sang độ C (units=metric) và tiếng Việt (lang=vi)
    final url = 'https://api.openweathermap.org/data/2.5/weather?q=$_city&appid=$_apiKey&units=metric&lang=vi';
    
    try {
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body); // Thành công thì trả về chuỗi JSON
      } else {
        print('Lỗi gọi API Thời tiết: Mã ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Lỗi mạng khi gọi thời tiết: $e');
      return null;
    }
  }
  // Hàm mới: Lấy dự báo 5 ngày tới (mỗi 3 tiếng có 1 mốc dữ liệu)
  static Future<Map<String, dynamic>?> getForecast() async {
    final url = 'https://api.openweathermap.org/data/2.5/forecast?q=$_city&appid=$_apiKey&units=metric&lang=vi';
    
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print('Lỗi gọi API Dự báo: Mã ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Lỗi mạng khi gọi dự báo: $e');
      return null;
    }
  }
}