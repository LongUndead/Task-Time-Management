import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  
  bool _isLogin = true; 
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // --- HÀM BẪY LỖI (VALIDATION) ---
  String? _validateInputs() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (!_isLogin && name.isEmpty) return 'Vui lòng nhập Họ và Tên';
    
    if (email.isEmpty) return 'Vui lòng nhập Email';
    
    // Check định dạng email bằng Regex
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(email)) return 'Email không đúng định dạng';

    if (password.isEmpty) return 'Vui lòng nhập Mật khẩu';
    if (password.length < 6) return 'Mật khẩu phải có ít nhất 6 ký tự';

    if (!_isLogin && password != confirmPassword) {
      return 'Mật khẩu xác nhận không khớp';
    }

    return null; // Trả về null nếu mọi thứ OK
  }

  Future<void> _submitAuth() async {
    final error = _validateInputs();
    if (error != null) {
      _showSnackBar(error, Colors.orangeAccent);
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(), 
          password: _passwordController.text.trim()
        );
      } else {
        // ĐĂNG KÝ
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(), 
          password: _passwordController.text.trim()
        );
        // Cập nhật Tên hiển thị vào Firebase ngay sau khi tạo tài khoản
        await userCredential.user!.updateDisplayName(_nameController.text.trim());
      }
      
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const HomeScreen()));
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Đã xảy ra lỗi hệ thống';
      if (e.code == 'invalid-credential') message = 'Email hoặc Mật khẩu không chính xác';
      else if (e.code == 'email-already-in-use') message = 'Email này đã được sử dụng';
      _showSnackBar(message, Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================================
  // HÀM HIỂN THỊ HỘP THOẠI QUÊN MẬT KHẨU
  // ==========================================================
  void _showForgotPasswordDialog() {
    // Tự động lấy email đang nhập dở (nếu có) bỏ vào ô khôi phục cho tiện
    final resetEmailCtrl = TextEditingController(text: _emailController.text.trim());
    bool isSending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: const Text('Khôi phục mật khẩu', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueAccent)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Vui lòng nhập Email tài khoản của bạn. Chúng tôi sẽ gửi một liên kết để đặt lại mật khẩu.', style: TextStyle(fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 16),
                TextField(
                  controller: resetEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email của bạn',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx), 
                child: const Text('Hủy', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
                ),
                onPressed: isSending ? null : () async {
                  final email = resetEmailCtrl.text.trim();
                  if (email.isEmpty || !email.contains('@')) {
                    _showSnackBar('Vui lòng nhập Email hợp lệ!', Colors.orangeAccent);
                    return;
                  }

                  setDialogState(() => isSending = true);
                  try {
                    // Gửi email khôi phục qua Firebase
                    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
                    if (mounted) Navigator.pop(ctx);
                    _showSnackBar('Đã gửi liên kết khôi phục! Vui lòng kiểm tra hộp thư (hoặc mục Spam).', Colors.green);
                  } on FirebaseAuthException catch (e) {
                    if (e.code == 'user-not-found') {
                      _showSnackBar('Lỗi: Email này chưa được đăng ký.', Colors.redAccent);
                    } else {
                      _showSnackBar('Đã xảy ra lỗi. Vui lòng thử lại sau!', Colors.redAccent);
                    }
                  } finally {
                    setDialogState(() => isSending = false);
                  }
                },
                child: isSending 
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Gửi liên kết', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          );
        }
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message), 
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1e3c72), Color(0xFF2a5298)], // Màu xanh đậm chuyên nghiệp
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Column(
                children: [
                  const Icon(Icons.shield_outlined, size: 70, color: Colors.white),
                  const SizedBox(height: 10),
                  const Text(
                    'SMART TASK',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2),
                  ),
                  const SizedBox(height: 40),

                  // --- FORM BOX ---
                  Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4), // BO GÓC NHẸ NHẤT (4px)
                    ),
                    child: Column(
                      children: [
                        Text(
                          _isLogin ? 'ĐĂNG NHẬP' : 'TẠO TÀI KHOẢN',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        const SizedBox(height: 25),

                        // Ô Nhập Tên (Chỉ hiện khi Đăng ký)
                        if (!_isLogin) 
                          _buildInput(
                            controller: _nameController,
                            icon: Icons.person_outline,
                            hint: 'Họ và Tên',
                          ),
                        if (!_isLogin) const SizedBox(height: 15),

                        _buildInput(
                          controller: _emailController,
                          icon: Icons.email_outlined,
                          hint: 'Email',
                          type: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 15),

                        _buildInput(
                          controller: _passwordController,
                          icon: Icons.lock_outline,
                          hint: 'Mật khẩu',
                          isPass: true,
                        ),
                        
                        // Nút Quên Mật Khẩu (Chỉ hiện khi Đăng nhập)
                        if (_isLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotPasswordDialog,
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 30), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                              child: const Text('Quên mật khẩu?', style: TextStyle(color: Colors.blueAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                            ),
                          )
                        else 
                          const SizedBox(height: 15),

                        // Ô Nhập lại Mật khẩu (Chỉ hiện khi Đăng ký)
                        if (!_isLogin)
                          _buildInput(
                            controller: _confirmPasswordController,
                            icon: Icons.lock_reset_outlined,
                            hint: 'Xác nhận mật khẩu',
                            isPass: true,
                          ),
                        
                        const SizedBox(height: 20),

                        // Nút xác nhận
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black87,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)), // BO GÓC NHẸ 4px
                            ),
                            onPressed: _isLoading ? null : _submitAuth,
                            child: _isLoading 
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : Text(_isLogin ? 'Đăng Nhập' : 'Đăng Ký Tài Khoản', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Nút chuyển chế độ
                  TextButton(
                    onPressed: () => setState(() => _isLogin = !_isLogin),
                    child: Text(
                      _isLogin ? 'Bạn chưa có tài khoản? Đăng ký' : 'Đã có tài khoản? Đăng nhập',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Widget xây dựng ô nhập liệu tối giản, bo góc nhẹ
  Widget _buildInput({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool isPass = false,
    TextInputType type = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPass,
      keyboardType: type,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 20),
        hintText: hint,
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        // Bo góc nhẹ nhất (4px) và đường viền mảnh
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: const BorderSide(color: Colors.blueAccent, width: 1)),
      ),
    );
  }
}