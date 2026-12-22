import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatSettingsStorage {
  const ChatSettingsStorage();

  static const _key = 'kosta_daily_settings_v1';

  Future<Map<String, Object?>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (e) {
      debugPrint('Chat settings load failed: $e');
    }
    return const {};
  }

  Future<void> save(Map<String, Object?> values) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(values));
    } catch (e) {
      debugPrint('Chat settings save failed: $e');
    }
  }
}
