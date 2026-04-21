import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'auth_screen.dart'; 
// Đảm bảo đường dẫn import main.dart chính xác để lấy themeNotifier
import '../main.dart'; 

class ProfileTab extends StatefulWidget {
  final User? user;
  const ProfileTab({super.key, required this.user});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _isNotiEnabled = true; 
  String? _recoveryEmail; 
  bool _isEmailMasked = true; 
  bool _isLoadingAvatar = false;
  bool _isSendingResetEmail = false;

  @override
  void initState() {
    super.initState();
    _fetchRecoveryEmail();
  }

  // --- LẤY EMAIL KHÔI PHỤC TỪ CƠ SỞ DỮ LIỆU THẬT ---
  Future<void> _fetchRecoveryEmail() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.user!.uid).get();
    if (doc.exists && doc.data()!.containsKey('recoveryEmail')) {
      setState(() => _recoveryEmail = doc.data()!['recoveryEmail']);
    }
  }

  // --- HÀM CHE GIẤU EMAIL ĐỂ BẢO MẬT ---
  String _maskEmail(String email) {
    final parts = email.split('@');
    if (parts.length != 2) return email;
    final name = parts[0];
    final domain = parts[1];
    if (name.length <= 3) return '***@$domain';
    return '${name.substring(0, 3)}***@$domain';
  }

  // --- CẬP NHẬT ẢNH ĐẠI DIỆN TỪ THƯ VIỆN ---
  Future<void> _updateAvatar() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;

      setState(() => _isLoadingAvatar = true);
      
      final file = File(pickedFile.path);
      final ref = FirebaseStorage.instance.ref().child('avatars/${widget.user!.uid}.jpg');
      await ref.putFile(file);
      final url = await ref.getDownloadURL();
      
      await FirebaseAuth.instance.currentUser!.updatePhotoURL(url);
      setState(() {}); 
      _showSnackBar('Cập nhật ảnh đại diện thành công!', Colors.green);
    } catch (e) {
      _showSnackBar('Lỗi: Không thể truy cập thư viện ảnh.', Colors.red);
    } finally {
      setState(() => _isLoadingAvatar = false);
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const AuthScreen()));
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), backgroundColor: color, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    );
  }

  // ==========================================================
  // 1. FORM THÔNG TIN CÁ NHÂN (HỌ TÊN, SDT, NGÀY SINH)
  // ==========================================================
  void _showEditProfileDialog() {
    final currentUser = FirebaseAuth.instance.currentUser;
    final nameCtrl = TextEditingController(text: currentUser?.displayName ?? '');
    final phoneCtrl = TextEditingController(text: currentUser?.phoneNumber ?? '');
    DateTime? selectedDOB;

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('THÔNG TIN CÁ NHÂN', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
                  const SizedBox(height: 24),
                  
                  TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'Họ và Tên', prefixIcon: const Icon(Icons.person_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),
                  TextField(readOnly: true, controller: TextEditingController(text: currentUser?.email ?? ''), decoration: InputDecoration(labelText: 'Email tài khoản', prefixIcon: const Icon(Icons.email_outlined), filled: true, fillColor: Colors.grey.shade100, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Số điện thoại', prefixIcon: const Icon(Icons.phone_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),

                  InkWell(
                    onTap: () async {
                      final d = await showDatePicker(context: context, initialDate: DateTime(2000), firstDate: DateTime(1950), lastDate: DateTime.now());
                      if (d != null) setModalState(() => selectedDOB = d);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade400), borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [const Icon(Icons.calendar_today, color: Colors.grey), const SizedBox(width: 12), Text(selectedDOB == null ? 'Chọn ngày sinh' : DateFormat('dd/MM/yyyy').format(selectedDOB!), style: TextStyle(fontSize: 16, color: selectedDOB == null ? Colors.grey.shade600 : Colors.black87))]),
                    ),
                  ), const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity, height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent.shade700, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        try {
                          await currentUser?.updateDisplayName(nameCtrl.text.trim());
                          setState(() {}); 
                          if (mounted) Navigator.pop(ctx);
                          _showSnackBar('Cập nhật thông tin thành công!', Colors.green);
                        } catch (e) { _showSnackBar('Lỗi hệ thống khi cập nhật.', Colors.red); }
                      },
                      child: const Text('LƯU THÔNG TIN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    )
                  ),
                ],
              ),
            ),
          );
        }
      ),
    );
  }

  // ==========================================================
  // 2. FORM BẢO MẬT: ĐỔI MẬT KHẨU & KHÔI PHỤC QUA EMAIL THẬT
  // ==========================================================
  void _showChangePasswordDialog() {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    final setupRecoveryEmailCtrl = TextEditingController();
    
    bool isForgotPasswordMode = false;

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Text(isForgotPasswordMode ? 'KHÔI PHỤC MẬT KHẨU' : 'BẢO MẬT TÀI KHOẢN', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isForgotPasswordMode ? Colors.orange : Colors.green))),
                  const SizedBox(height: 24),

                  if (!isForgotPasswordMode) ...[
                    // --- CHẾ ĐỘ ĐỔI MẬT KHẨU ---
                    const Text('Mật khẩu hiện tại', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
                    TextField(controller: oldPassCtrl, obscureText: true, decoration: InputDecoration(hintText: 'Nhập mật khẩu cũ...', prefixIcon: const Icon(Icons.lock_clock), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),
                    const Text('Mật khẩu mới', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
                    TextField(controller: newPassCtrl, obscureText: true, decoration: InputDecoration(hintText: 'Nhập mật khẩu mới...', prefixIcon: const Icon(Icons.lock_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),
                    const Text('Xác nhận mật khẩu mới', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
                    TextField(controller: confirmPassCtrl, obscureText: true, decoration: InputDecoration(hintText: 'Nhập lại mật khẩu mới...', prefixIcon: const Icon(Icons.lock_reset), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),

                    Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setModalState(() => isForgotPasswordMode = true), child: const Text('Quên mật khẩu?', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)))), const SizedBox(height: 16),
                    
                    SizedBox(
                      width: double.infinity, height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        onPressed: () async {
                          if (oldPassCtrl.text.isEmpty || newPassCtrl.text.isEmpty) { _showSnackBar('Vui lòng điền đủ thông tin', Colors.redAccent); return; }
                          if (newPassCtrl.text != confirmPassCtrl.text) { _showSnackBar('Mật khẩu mới không khớp', Colors.redAccent); return; }
                          
                          try {
                            final user = FirebaseAuth.instance.currentUser!;
                            final cred = EmailAuthProvider.credential(email: user.email!, password: oldPassCtrl.text);
                            await user.reauthenticateWithCredential(cred);
                            await user.updatePassword(newPassCtrl.text);
                            _showSnackBar('Đổi mật khẩu thành công!', Colors.green);
                            _handleLogout(context); 
                          } catch (e) { _showSnackBar('Mật khẩu cũ không đúng!', Colors.redAccent); }
                        },
                        child: const Text('CẬP NHẬT MẬT KHẨU', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      )
                    )
                  ] else ...[
                    // --- CHẾ ĐỘ QUÊN MẬT KHẨU (SỬ DỤNG FIREBASE RESET EMAIL) ---
                    const Text('Gửi link khôi phục qua Email', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
                    
                    if (_recoveryEmail == null) ...[
                      const Text('Vui lòng cài đặt Email khôi phục trước:', style: TextStyle(color: Colors.redAccent, fontSize: 13)), const SizedBox(height: 8),
                      TextField(controller: setupRecoveryEmailCtrl, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(hintText: 'Nhập email khôi phục...', prefixIcon: const Icon(Icons.mark_email_read_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))), const SizedBox(height: 16),
                      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        onPressed: () async {
                          if (!setupRecoveryEmailCtrl.text.contains('@')) { _showSnackBar('Email không hợp lệ!', Colors.red); return; }
                          await FirebaseFirestore.instance.collection('users').doc(widget.user!.uid).set({'recoveryEmail': setupRecoveryEmailCtrl.text.trim()}, SetOptions(merge: true));
                          setState(() => _recoveryEmail = setupRecoveryEmailCtrl.text.trim());
                          setModalState((){});
                          _showSnackBar('Đã lưu Email khôi phục thành công!', Colors.green);
                        },
                        child: const Text('LƯU EMAIL KHÔI PHỤC', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ))
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
                        child: Row(
                          children: [
                            const Icon(Icons.email, color: Colors.grey), const SizedBox(width: 12),
                            Expanded(child: Text(_isEmailMasked ? _maskEmail(_recoveryEmail!) : _recoveryEmail!, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
                            IconButton(icon: Icon(_isEmailMasked ? Icons.visibility_off : Icons.visibility, color: Colors.blueAccent), onPressed: () => setModalState(() => _isEmailMasked = !_isEmailMasked))
                          ],
                        ),
                      ), const SizedBox(height: 24),

                      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        onPressed: _isSendingResetEmail ? null : () async {
                          setModalState(() => _isSendingResetEmail = true);
                          try {
                            // GỌI HỆ THỐNG GỬI EMAIL THẬT CỦA FIREBASE
                            await FirebaseAuth.instance.sendPasswordResetEmail(email: _recoveryEmail!);
                            _showSnackBar('Link đặt lại mật khẩu đã được gửi vào Gmail của bạn!', Colors.green);
                            Navigator.pop(ctx);
                          } catch (e) {
                            _showSnackBar('Lỗi: Email khôi phục không tồn tại trong hệ thống.', Colors.redAccent);
                          } finally {
                            setModalState(() => _isSendingResetEmail = false);
                          }
                        },
                        child: _isSendingResetEmail 
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('GỬI EMAIL ĐẶT LẠI MẬT KHẨU', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ))
                    ],
                    const SizedBox(height: 16),
                    Center(child: TextButton(onPressed: () => setModalState(() => isForgotPasswordMode = false), child: const Text('Quay lại', style: TextStyle(color: Colors.grey))))
                  ]
                ],
              ),
            ),
          );
        }
      ),
    );
  }

  void _showAboutAppDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle), child: const Icon(Icons.task_alt, size: 60, color: Colors.blueAccent)), const SizedBox(height: 16),
              const Text('SMART TASK', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.black87)), const SizedBox(height: 4),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(20)), child: const Text('Phiên bản 1.0.0', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54))), const SizedBox(height: 20),
              const Text('Ứng dụng quản lý công việc thông minh tích hợp dự báo thời tiết.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 14, height: 1.5)),
              const SizedBox(height: 24), const Divider(), const SizedBox(height: 12),
              Row(children: [const Icon(Icons.developer_mode, color: Colors.blueGrey, size: 20), const SizedBox(width: 12), Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [Text('Nhà phát triển', style: TextStyle(fontSize: 12, color: Colors.grey)), Text('Dương Thanh Long', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))])]), const SizedBox(height: 16),
              Row(children: [const Icon(Icons.calendar_month, color: Colors.blueGrey, size: 20), const SizedBox(width: 12), Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [Text('Ngày phát hành', style: TextStyle(fontSize: 12, color: Colors.grey)), Text('Tháng 04/2026', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))])]),
              const SizedBox(height: 24),
              SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: () => Navigator.pop(ctx), child: const Text('ĐÓNG', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))))
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    bool isDarkMode = themeNotifier.value == ThemeMode.dark; 

    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.only(top: 50, bottom: 30),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.blueAccent.shade700,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
              boxShadow: [BoxShadow(color: Colors.blueAccent.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 54, backgroundColor: Colors.white, 
                      child: _isLoadingAvatar 
                        ? const CircularProgressIndicator()
                        : CircleAvatar(
                            radius: 50, backgroundColor: Colors.blue.shade100,
                            backgroundImage: currentUser?.photoURL != null ? NetworkImage(currentUser!.photoURL!) : null,
                            child: currentUser?.photoURL == null ? const Icon(Icons.person, size: 50, color: Colors.white) : null,
                          ),
                    ),
                    GestureDetector(
                      onTap: _updateAvatar, 
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2))]),
                        child: const Icon(Icons.camera_alt, size: 20, color: Colors.blueAccent),
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 16),
                Text(currentUser?.displayName ?? 'Người dùng', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 4),
                Text(currentUser?.email ?? '', style: TextStyle(fontSize: 15, color: Colors.white.withOpacity(0.8))),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Cài đặt chung', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5)),
                const SizedBox(height: 12),
                _buildProfileOption(icon: Icons.person_outline, title: 'Thông tin cá nhân', color: Colors.blue.shade600, onTap: _showEditProfileDialog),
                _buildToggleOption(icon: Icons.notifications_outlined, title: 'Thông báo ứng dụng', color: Colors.orange.shade600, value: _isNotiEnabled, onChanged: (val) => setState(() => _isNotiEnabled = val)),
                _buildProfileOption(icon: Icons.security, title: 'Bảo mật & Mật khẩu', color: Colors.green.shade600, onTap: _showChangePasswordDialog),
                _buildToggleOption(icon: Icons.dark_mode_outlined, title: 'Chế độ tối (Dark Mode)', color: Colors.indigo.shade600, value: isDarkMode, onChanged: (val) {
                  themeNotifier.value = val ? ThemeMode.dark : ThemeMode.light;
                }),
                const SizedBox(height: 24),
                const Text('Khác', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5)),
                const SizedBox(height: 12),
                _buildProfileOption(icon: Icons.info_outline, title: 'Về ứng dụng', color: Colors.teal.shade600, onTap: _showAboutAppDialog),
                _buildProfileOption(icon: Icons.help_outline, title: 'Trợ giúp & Hỗ trợ', color: Colors.purple.shade600, onTap: () => _showSnackBar('Vui lòng liên hệ Admin!', Colors.purple)),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity, height: 55,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent, side: const BorderSide(color: Colors.redAccent, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () => _handleLogout(context),
                    icon: const Icon(Icons.logout, size: 22),
                    label: const Text('ĐĂNG XUẤT', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
                  ),
                ),
                const SizedBox(height: 40), 
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileOption({required IconData icon, required String title, required Color color, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: const EdgeInsets.only(bottom: 12), elevation: 0, 
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 24)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _buildToggleOption({required IconData icon, required String title, required Color color, required bool value, required Function(bool) onChanged}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: const EdgeInsets.only(bottom: 12), elevation: 0, 
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 24)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        trailing: Switch(value: value, onChanged: onChanged, activeColor: color),
      ),
    );
  }
}