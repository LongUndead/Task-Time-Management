import 'package:flutter/material.dart';

class WeatherBox extends StatelessWidget {
  final bool isLoaded; 
  final int temp; 
  final String desc; 
  final String condition; 
  final String locationName; 
  final int minTemp; 
  final int maxTemp; 
  final List<Color> bgGradients; 
  final String iconAsset;

  const WeatherBox({
    super.key, 
    required this.isLoaded, 
    required this.temp, 
    required this.desc, 
    required this.condition, 
    required this.locationName, 
    required this.minTemp, 
    required this.maxTemp, 
    required this.bgGradients, 
    required this.iconAsset
  });

  @override
  Widget build(BuildContext context) {
    if (!isLoaded) {
      return Container(
        padding: const EdgeInsets.all(16.0), 
        decoration: BoxDecoration(
          color: Colors.grey.shade300, 
          borderRadius: BorderRadius.circular(20)
        ), 
        child: const Center(child: CircularProgressIndicator())
      );
    }

    // ==========================================================
    // CHỐT CHẶN BẪY LỖI: Kiểm tra chuỗi rỗng trước khi viết hoa
    // ==========================================================
    String displayDesc = '';
    if (desc.isNotEmpty) {
      displayDesc = desc[0].toUpperCase() + desc.substring(1);
    }

    return Container(
      padding: const EdgeInsets.all(20.0), 
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20), 
        // Bẫy lỗi an toàn cho Gradient (Tránh mảng màu bị rỗng)
        gradient: LinearGradient(
          begin: Alignment.topLeft, 
          end: Alignment.bottomRight, 
          colors: bgGradients.isNotEmpty ? bgGradients : [Colors.blue, Colors.lightBlue]
        ), 
        boxShadow: [
          BoxShadow(
            color: (bgGradients.isNotEmpty ? bgGradients.last : Colors.blue).withOpacity(0.3), 
            blurRadius: 10, 
            offset: const Offset(0, 5)
          )
        ]
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start, 
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, 
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown, 
                      alignment: Alignment.centerLeft, 
                      child: Text(
                        locationName, 
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 0.5)
                      )
                    ), 
                    const SizedBox(height: 4), 
                    Text(
                      'Vị trí của tôi', 
                      style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14)
                    )
                  ]
                )
              ),
              const SizedBox(width: 12), 
              Text(
                '$temp°', 
                style: const TextStyle(color: Colors.white, fontSize: 50, fontWeight: FontWeight.w300, height: 1.0)
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end, 
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset(iconAsset, width: 28, height: 28, fit: BoxFit.contain), 
                  const SizedBox(width: 8), 
                  Text(
                    displayDesc, // Đã bọc an toàn tuyệt đối
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)
                  )
                ]
              ),
              Text(
                '$minTemp°/$maxTemp°', 
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)
              ),
            ],
          ),
        ],
      ),
    );
  }
}