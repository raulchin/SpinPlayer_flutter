import 'package:flutter/material.dart';

SnackBar spinSnackBar({
  required String message,
  bool isError = false,
  Duration? duration,
}) {
  final accent = isError ? const Color(0xFFFF1124) : const Color(0xFFFF1124);
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    duration: duration ?? Duration(seconds: isError ? 6 : 3),
    elevation: 14,
    backgroundColor: Colors.transparent,
    margin: const EdgeInsets.fromLTRB(14, 0, 14, 18),
    padding: EdgeInsets.zero,
    content: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isError ? const Color(0xFF3A1016) : const Color(0xFF181B1E),
        border: Border.all(color: accent.withValues(alpha: 0.82), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            color: accent,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
