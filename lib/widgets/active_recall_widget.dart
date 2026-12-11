import 'dart:async';
import 'package:flutter/material.dart';
import '../core/progress_service.dart';

Future<void> showActiveRecallDialog(
  BuildContext context, {
  required String title,
  required String referenceText,
}) async {
  int secondsLeft = 60;
  bool running = false;
  bool revealed = false;
  Timer? timer;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        void startTimer() {
          if (running) return;
          setModalState(() => running = true);
          timer = Timer.periodic(const Duration(seconds: 1), (t) {
            if (secondsLeft <= 1) {
              t.cancel();
              setModalState(() {
                secondsLeft = 0;
                running = false;
                revealed = true;
              });
            } else {
              setModalState(() => secondsLeft--);
            }
          });
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.amber.withOpacity(0.6)),
          ),
          title: const Row(
            children: [
              Icon(Icons.record_voice_over_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "حالت توضیح با صدای بلند (بازگویی فعال)",
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "موضوع: $title",
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.amber),
                ),
                const SizedBox(height: 8),
                const Text(
                  "بدون نگاه کردن به پاسخ، نکات کلیدی این مبحث را با صدای بلند برای خودتان توضیح دهید تا در حافظه بلندمدت تثبیت شود.",
                  style: TextStyle(fontSize: 12.5, color: Colors.grey, height: 1.6),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.amber.withOpacity(0.5)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "$secondsLeft ثانیه",
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.amber),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                            onPressed: running ? null : startTimer,
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text("شروع تایمر ۶۰ ثانیه‌ای", style: TextStyle(fontSize: 12)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              timer?.cancel();
                              setModalState(() {
                                running = false;
                                revealed = !revealed;
                              });
                            },
                            icon: Icon(revealed ? Icons.visibility_off : Icons.visibility, size: 17, color: Colors.lightBlueAccent),
                            label: Text(
                              revealed ? "مخفی کردن متن" : "مقایسه با متن اصلی",
                              style: const TextStyle(fontSize: 12, color: Colors.lightBlueAccent),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (revealed) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: const Border(right: BorderSide(color: Colors.greenAccent, width: 3.5)),
                    ),
                    child: Text(
                      referenceText,
                      style: const TextStyle(fontSize: 13, height: 1.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                timer?.cancel();
                Navigator.pop(ctx);
              },
              child: const Text("بستن"),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
              onPressed: () async {
                timer?.cancel();
                await ProgressService.recordDailyActivity(weight: 1);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("تمرین بازگویی فعال ثبت شد (+۱ امتیاز استمرار)."),
                      backgroundColor: Color(0xFF059669),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.check_circle_rounded, size: 17),
              label: const Text("بازگویی کامل شد", style: TextStyle(fontSize: 12)),
            ),
          ],
        );
      },
    ),
  );
  timer?.cancel();
}
