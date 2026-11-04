import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class ScheduleBadge extends StatelessWidget {
  final String category; // OTC, Schedule H, Schedule H1, Schedule X

  const ScheduleBadge({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color border;
    Color text;
    String label;

    switch (category.toUpperCase()) {
      case 'SCHEDULE H':
        bg = const Color(0xFFFEE2E2); // Red 100
        border = const Color(0xFFFCA5A5); // Red 300
        text = AppColors.scheduleH;
        label = 'SCHEDULE H';
        break;
      case 'SCHEDULE H1':
        bg = const Color(0xFFFEF3C7); // Amber 100
        border = const Color(0xFFFCD34D); // Amber 300
        text = AppColors.scheduleH1;
        label = 'SCHEDULE H1';
        break;
      case 'SCHEDULE X':
        bg = const Color(0xFFF3E8FF); // Purple 100
        border = const Color(0xFFD8B4FE);
        text = const Color(0xFF7E22CE);
        label = 'SCHEDULE X';
        break;
      default:
        bg = const Color(0xFFE0F2FE); // Sky 100
        border = const Color(0xFFBAE6FD);
        text = AppColors.scheduleOTC;
        label = 'OTC';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.75),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: text,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
