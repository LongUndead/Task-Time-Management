import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AnalyticsTab extends StatelessWidget {
  final User? user;
  const AnalyticsTab({super.key, required this.user});

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))], border: Border.all(color: Colors.grey.shade200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color, size: 28), const SizedBox(height: 16), Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.0, color: color == Colors.redAccent ? Colors.redAccent : Colors.black87)), const SizedBox(height: 4), Text(title, style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w500))]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('tasks').snapshots(),
      builder: (context, taskSnapshot) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('time_management').snapshots(),
          builder: (context, timeSnapshot) {
            if (taskSnapshot.hasError || timeSnapshot.hasError) return const Center(child: Text('Lỗi tải dữ liệu.'));
            if (taskSnapshot.connectionState == ConnectionState.waiting || timeSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

            List<Map<String, dynamic>> allItems = [];

            for (var doc in taskSnapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              if (data['userId'] == user?.uid) {
                data['collection'] = 'tasks';
                allItems.add(data);
              }
            }

            for (var doc in timeSnapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              if (data['userId'] == user?.uid) {
                data['collection'] = 'time_management';
                allItems.add(data);
              }
            }

            // TÍNH TOÁN DỮ LIỆU
            int totalTasks = allItems.length; 
            int completedTasks = allItems.where((item) => item['status'] == 'Completed').length; 
            
            // Tìm các việc TRỄ HẠN (Chưa xong & Đã qua hạn chót)
            int overdueTasks = allItems.where((item) {
              if (item['status'] == 'Completed') return false;
              Timestamp? endTs = item['collection'] == 'tasks' ? item['dueDate'] : item['endTime'];
              if (endTs == null) return false;
              return endTs.toDate().isBefore(DateTime.now());
            }).length;

            int pendingTasks = totalTasks - completedTasks - overdueTasks; // Đang chờ (Chưa xong & Chưa trễ)
            
            int indoorTasks = allItems.where((item) => item['type'] == 'Trong nhà').length; 
            int outdoorTasks = allItems.where((item) => item['type'] == 'Ngoài trời').length;
            
            double progressPercent = totalTasks == 0 ? 0.0 : (completedTasks / totalTasks); 
            int percentText = (progressPercent * 100).toInt();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tiến độ của bạn', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.black87)), const SizedBox(height: 8), Text('Theo dõi năng suất làm việc thực tế.', style: TextStyle(fontSize: 14, color: Colors.grey.shade600)), const SizedBox(height: 40),
                  
                  // Vòng tròn Tiến độ
                  Center(
                    child: SizedBox(
                      width: 220, height: 220,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(value: 1.0, strokeWidth: 18, backgroundColor: Colors.transparent, valueColor: AlwaysStoppedAnimation(Colors.grey.shade200)),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.0, end: progressPercent), duration: const Duration(milliseconds: 1500),
                            builder: (context, value, _) => CircularProgressIndicator(value: value, strokeWidth: 18, backgroundColor: Colors.transparent, valueColor: AlwaysStoppedAnimation(progressPercent == 1.0 ? Colors.green : Colors.blueAccent.shade700), strokeCap: StrokeCap.round),
                          ),
                          Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$percentText%', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: progressPercent == 1.0 ? Colors.green : Colors.black87, height: 1.0)), const SizedBox(height: 4), Text('Hoàn thành', style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.bold))])),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  
                  // 4 Khối Thống kê (Thêm ô Trễ Hạn)
                  Row(children: [_buildStatCard('Tổng số', totalTasks.toString(), Icons.list_alt, Colors.blueGrey), const SizedBox(width: 16), _buildStatCard('Đã xong', completedTasks.toString(), Icons.check_circle_outline, Colors.green)]), const SizedBox(height: 16),
                  Row(children: [_buildStatCard('Đang chờ', pendingTasks.toString(), Icons.pending_actions, Colors.orange), const SizedBox(width: 16), _buildStatCard('Trễ hạn', overdueTasks.toString(), Icons.warning_amber_rounded, Colors.redAccent)]), const SizedBox(height: 16),
                  
                  // Khối Phân loại Dài
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))], border: Border.all(color: Colors.grey.shade200)), 
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, 
                      children: [
                        Text('Phân loại hoạt động', style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.bold)), const SizedBox(height: 16), 
                        Row(
                          children: [
                            Expanded(child: Row(children: [Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.home, color: Colors.orange, size: 20)), const SizedBox(width: 12), Text('$indoorTasks\nTrong nhà', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87))])),
                            Expanded(child: Row(children: [Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.directions_run, color: Colors.green, size: 20)), const SizedBox(width: 12), Text('$outdoorTasks\nNgoài trời', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87))])),
                          ]
                        ),
                      ]
                    )
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            );
          }
        );
      },
    );
  }
}