import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const String kSupportPhone = '09150100935';

void showSupportDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.amber.withOpacity(0.55)),
      ),
      title: const Row(
        children: [
          Icon(Icons.support_agent_rounded, color: Colors.amber, size: 26),
          SizedBox(width: 8),
          Text("ارتباط با پشتیبانی", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "در صورت داشتن هرگونه سوال، انتقاد، پیشنهاد یا درخواست فعال‌سازی بسته‌ها با ما در ارتباط باشید:",
            style: TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.withOpacity(0.5)),
            ),
            child: const SelectableText(
              kSupportPhone,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2, color: Colors.greenAccent),
            ),
          ),
        ],
      ),
      actions: [
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
          onPressed: () {
            Clipboard.setData(const ClipboardData(text: kSupportPhone));
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("شماره پشتیبانی ($kSupportPhone) کپی شد.")),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text("کپی شماره"),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text("بستن"),
        ),
      ],
    ),
  );
}
