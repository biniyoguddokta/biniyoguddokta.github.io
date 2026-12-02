import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LossProjectService {
  static const String _key = 'loss_project_records_v1';
  static DocumentReference<Map<String, dynamic>>? get _remoteRef {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return FirebaseFirestore.instance.collection('loss_projects').doc(user.uid);
    } catch (_) { return null; }
  }

  static Future<List<Map<String, dynamic>>> load() async {
    try {
      final ref = _remoteRef;
      if (ref != null) {
        final snapshot = await ref.get();
        final rows = snapshot.data()?['records'];
        if (rows is List) return rows.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
      }
    } catch (_) { /* Local copy remains available if remote access is denied/offline. */ }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) { return []; }
  }

  static Future<void> save(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(rows));
    final ref = _remoteRef;
    if (ref != null) {
      try { await ref.set({'records': rows, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)); }
      catch (_) { /* Local save remains valid when remote permissions/network are unavailable. */ }
    }
  }

  static double number(dynamic value) => double.tryParse((value ?? '0').toString().replaceAll(',', '')) ?? 0;
  static double netLoss(List<Map<String, dynamic>> rows) => rows.fold<double>(
    0, (sum, row) => sum + (number(row['totalLoss']) - number(row['recoveredAmount'])).clamp(0, double.infinity).toDouble());
}
