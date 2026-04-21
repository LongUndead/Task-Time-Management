import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

// Import đúng đường dẫn các màn hình của bạn
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart'; 

// --- BIẾN TOÀN CỤC ĐỂ ĐIỀU KHIỂN CHẾ ĐỘ SÁNG/TỐI ---
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ValueListenableBuilder giúp toàn bộ App lắng nghe khi công tắc Dark Mode bật/tắt
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Smart Task Manager',
          
          // Giao diện Sáng
          theme: ThemeData(
            primarySwatch: Colors.blue,
            scaffoldBackgroundColor: Colors.grey.shade100,
            useMaterial3: true,
          ),
          
          // Giao diện Tối
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            primarySwatch: Colors.blue,
            scaffoldBackgroundColor: const Color(0xFF121212),
            cardColor: const Color(0xFF1E1E1E),
            useMaterial3: true,
          ),
          
          // Chế độ hiện tại (Bị điều khiển bởi tab Cá Nhân)
          themeMode: currentMode, 
          
          // Tự động kiểm tra: Nếu đã đăng nhập -> Vào Home, chưa -> Vào Đăng nhập
          home: FirebaseAuth.instance.currentUser == null 
              ? const AuthScreen() 
              : const HomeScreen(),
        );
      }
    );
  }
}