import 'package:flutter/material.dart';

class VideoTutorialScreen extends StatelessWidget {
  const VideoTutorialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('ভিডিও টিউটোরিয়াল'),
        backgroundColor: const Color(0xFF142F52),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: const Color(0xFF142F52).withOpacity(.08),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.play_circle_outline_rounded,
                  color: Color(0xFF142F52),
                  size: 48,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'ভিডিও টিউটোরিয়াল',
                style: TextStyle(
                  color: Color(0xFF142F52),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'বর্তমানে কোনো ভিডিও লিংক যুক্ত নেই।',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
