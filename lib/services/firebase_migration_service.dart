
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'api_service.dart';

class FirebaseMigrationService {
  FirebaseMigrationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  // Firebase Authentication-এ যাচাইকৃত Admin UID
  static const Set<String> _adminUids = {
    'somiti_1400875900',
  };

  // ---------------- PREVIEW ----------------

  Future<Map<String, int>> previewLegacyData() async {
    await _requireAdmin();

    final sources = await _loadLegacySources();

    return sources.map(
      (key, value) => MapEntry(key, value.length),
    );
  }

  // ---------------- IMPORT ----------------

  Future<Map<String, int>> importLegacyData() async {
    await _requireAdmin();

    final sources = await _loadLegacySources();
    final counts = <String, int>{};

    for (final entry in sources.entries) {
      final collection = _firestore.collection('legacy_${entry.key}');

      var batch = _firestore.batch();
      var pending = 0;
      var written = 0;

      for (var i = 0; i < entry.value.length; i++) {
        final row = entry.value[i];
        final docId = _stableId(entry.key, row, i);

        final data = <String, dynamic>{
          ...row,
          '_migrationSource': 'google_sheets',
          '_migrationCollection': entry.key,
          '_migrationImportedAt': FieldValue.serverTimestamp(),
        };

        batch.set(
          collection.doc(docId),
          data,
          SetOptions(merge: true),
        );

        pending++;
        written++;

        if (pending == 400) {
          await batch.commit();
          batch = _firestore.batch();
          pending = 0;
        }
      }

      if (pending > 0) {
        await batch.commit();
      }

      counts[entry.key] = written;
    }

    return counts;
  }

  // ---------------- ADMIN CHECK ----------------

  Future<void> _requireAdmin() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError(
        'প্রথমে Firebase account দিয়ে লগইন করুন।',
      );
    }

    if (!_adminUids.contains(user.uid)) {
      throw StateError(
        'অনুমতি নেই: শুধুমাত্র অনুমোদিত Admin Migration করতে পারবেন।',
      );
    }

    await user.getIdToken(true);
  }

  // ---------------- LOAD GOOGLE SHEETS DATA ----------------

  Future<Map<String, List<Map<String, dynamic>>>>
      _loadLegacySources() async {
    final result = <String, List<Map<String, dynamic>>>{};

    await _add(
      result,
      'members',
      ApiService.getAllMembers(),
    );

    await _add(
      result,
      'transactions',
      ApiService.getTransactions(),
    );

    await _add(
      result,
      'investments',
      ApiService.getInvestments(),
    );

    await _add(
      result,
      'meetings',
      ApiService.getMeetings(),
    );

    await _add(
      result,
      'constitution',
      ApiService.getConstitution(),
    );

    await _add(
      result,
      'late_fees',
      ApiService.getLateFees(),
    );

    await _add(
      result,
      'installment_data',
      ApiService.getInstallmentData(),
    );

    return result;
  }

  // ---------------- NORMALIZE SOURCE DATA ----------------

  Future<void> _add(
    Map<String, List<Map<String, dynamic>>> target,
    String name,
    Future<dynamic> request,
  ) async {
    final value = await request;

    if (value is Map && value.containsKey('error')) {
      throw StateError(
        'Google Sheets থেকে $name ডেটা পড়া যায়নি: '
        '${value['error']}',
      );
    }

    if (value is List) {
      var rows = value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false);

      if (_isProductCollection(name)) {
        rows = _deduplicateProducts(rows);
      }

      target[name] = rows;
      return;
    }

    if (value is Map) {
      for (final entry in value.entries) {
        if (entry.value is List) {
          var rows = (entry.value as List)
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList(growable: false);

          final collectionName = '${name}_${entry.key}';

          if (_isProductCollection(collectionName)) {
            rows = _deduplicateProducts(rows);
          }

          target[collectionName] = rows;
        }
      }

      target.putIfAbsent(
        name,
        () => <Map<String, dynamic>>[],
      );

      return;
    }

    target[name] = <Map<String, dynamic>>[];
  }

  // ---------------- PRODUCT DUPLICATE CHECK ----------------

  bool _isProductCollection(String name) {
    return name.toLowerCase().contains('product') ||
        name.contains('পণ্য');
  }

  List<Map<String, dynamic>> _deduplicateProducts(
    List<Map<String, dynamic>> rows,
  ) {
    final uniqueRows = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final row in rows) {
      final productId = _getProductId(row);

      // ID থাকলে ID দিয়ে duplicate পরীক্ষা।
      // ID না থাকলে row-এর সম্পূর্ণ content দিয়ে পরীক্ষা।
      final identity = productId != null
          ? 'product_id:$productId'
          : 'product_data:${_canonicalRow(row)}';

      if (seen.add(identity)) {
        uniqueRows.add(row);
      }
    }

    return uniqueRows;
  }

  String? _getProductId(Map<String, dynamic> row) {
    const possibleKeys = [
      'ProductID',
      'ProductId',
      'productId',
      'product_id',
      'PRODUCT_ID',
    ];

    for (final key in possibleKeys) {
      final value = row[key]?.toString().trim();

      if (value != null && value.isNotEmpty) {
        return value;
      }
    }

    return null;
  }

  // Map-এর key সাজিয়ে একই রেকর্ডের তুলনা করা।
  // Spreadsheet-এর RowIndex/RowNumber পার্থক্য উপেক্ষা করা হয়।
  String _canonicalRow(Map<String, dynamic> row) {
    final normalized = <String, dynamic>{};

    final keys = row.keys
        .where((key) {
          final lower = key.toLowerCase();

          return lower != 'rowindex' &&
              lower != 'rownumber' &&
              lower != 'sheetrow';
        })
        .toList()
      ..sort();

    for (final key in keys) {
      normalized[key] = row[key];
    }

    return jsonEncode(normalized);
  }

  // ---------------- FIRESTORE DOCUMENT ID ----------------

  String _stableId(
    String collection,
    Map<String, dynamic> row,
    int index,
  ) {
    final preferred = row['MemberID'] ??
        row['ContractID'] ??
        row['PaymentID'] ??
        row['ProductID'] ??
        row['ProductId'] ??
        row['ExpenseID'] ??
        row['RowIndex'];

    final raw = preferred?.toString().trim();

    final safe = (raw == null || raw.isEmpty)
        ? 'row_$index'
        : raw;

    return '${collection}_$safe'.replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '_',
    );
  }
}
