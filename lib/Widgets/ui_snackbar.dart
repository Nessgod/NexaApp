import 'package:flutter/material.dart';

class AppSnackBar {
  static void _show(BuildContext context, String message, Color color) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static void success(BuildContext context, String message) {
    _show(context, message, Colors.green);
  }

  static void alert(BuildContext context, String message) {
    _show(context, message, Colors.orange);
  }

  static void error(BuildContext context, String message) {
    _show(context, message, Colors.red);
  }
}
