
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'api_service.dart';
import 'stock_service.dart';

class FirebaseMigrationService {
  FirebaseMigrationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Set<String> _adminUids = {
    'somiti_1400875900',
  };

  // Firestore-এ ব্যবহৃত অনুমোদিত Collection
  static const List<String> legacyCollections = [
    'legacy_members',
    'legacy_transactions',
    'legacy_investments',
    'legacy_meetings',
    'legacy_constitution',
    'legacy_late_fees',
    'legacy_installment_data',
    'legacy_installment_data_contracts',
    'legacy_installment_data_payments',
    'legacy_installment_data_products',
    'legacy_installment_data_expenses',
    'legacy_installment_data_linkedMembers',
    'legacy_installment_data_members',
    'legacy_stock_items', 'legacy_stock_transactions', 'legacy_stock_payments',
    'legacy_stock_expenses', 'legacy_stock_locations', 'legacy_stock_parties',
    'legacy_stock_movements', 'legacy_stock_adjustments',
    'legacy_stock_auditLogs', 'legacy_stock_reservations',
  ];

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
        'অনুমতি নেই: শুধুমাত্র অনুমোদিত Admin এই কাজ করতে পারবেন।',
      );
    }

    await user.getIdToken(true);
  }

  void _validateCollection(String collection) {
    if (!legacyCollections.contains(collection)) {
      throw ArgumentError(
        'এই Collection ব্যবহারের অনুমতি নেই।',
      );
    }
  }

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
      final collectionName = 'legacy_${entry.key}';

      _validateCollection(collectionName);

      final collection =
          _firestore.collection(collectionName);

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
          '_migrationImportedAt':
              FieldValue.serverTimestamp(),
        };

        batch.set(
          collection.doc(docId),
          data,
          SetOptions(merge: true),
        );
        pending++;
        // A sanitized public member copy is used by the app. PIN remains only
        // in the protected legacy snapshot / existing authentication source.
        if (entry.key == 'members') {
          final publicMember = Map<String, dynamic>.from(row)
            ..remove('pin')..remove('PIN')..remove('Pin');
          batch.set(_firestore.collection('members').doc(docId), {
            ...publicMember,
            '_migrationSource': 'google_sheets',
            '_migrationImportedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          pending++;
        }
        written++;

        if (pending >= 400) {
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

  // ---------------- ADMIN: LIST RECORDS ----------------

  Future<List<Map<String, dynamic>>> getLegacyRecords(
    String collectionName,
  ) async {
    await _requireAdmin();
    _validateCollection(collectionName);

    final snapshot = await _firestore
        .collection(collectionName)
        .limit(500)
        .get();

    return snapshot.docs.map((doc) {
      return <String, dynamic>{
        'id': doc.id,
        'data': doc.data(),
      };
    }).toList();
  }

  // ---------------- ADMIN: UPDATE RECORD ----------------

  Future<void> updateLegacyRecord(
    String collectionName,
    String documentId,
    String jsonText,
  ) async {
    await _requireAdmin();
    _validateCollection(collectionName);

    dynamic decoded;

    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      throw const FormatException(
        'সঠিক JSON দিন।',
      );
    }

    if (decoded is! Map) {
      throw const FormatException(
        'রেকর্ডের তথ্য JSON Object হতে হবে।',
      );
    }

    final data = _restoreFirestoreValues(
      Map<String, dynamic>.from(decoded),
    ) as Map<String, dynamic>;

    final reference = _firestore
        .collection(collectionName)
        .doc(documentId);

    final existing = await reference.get();

    if (!existing.exists) {
      throw StateError(
        'রেকর্ডটি Firestore-এ পাওয়া যায়নি।',
      );
    }

    await reference.set(data);
  }

  // ---------------- ADMIN: DELETE RECORD ----------------

  Future<void> deleteLegacyRecord(
    String collectionName,
    String documentId,
  ) async {
    await _requireAdmin();
    _validateCollection(collectionName);

    final reference = _firestore
        .collection(collectionName)
        .doc(documentId);

    final existing = await reference.get();

    if (!existing.exists) {
      throw StateError(
        'রেকর্ডটি Firestore-এ পাওয়া যায়নি।',
      );
    }

    await reference.delete();
  }

  // ---------------- RESTORE JSON VALUES ----------------

  dynamic _restoreFirestoreValues(dynamic value) {
    if (value is List) {
      return value
          .map(_restoreFirestoreValues)
          .toList();
    }

    if (value is Map) {
      final map = Map<String, dynamic>.from(value);

      final type = map['__firestore_type'];

      if (type == 'timestamp') {
        return Timestamp.fromMillisecondsSinceEpoch(
          (map['millisecondsSinceEpoch'] as num).toInt(),
        );
      }

      if (type == 'geopoint') {
        return GeoPoint(
          (map['latitude'] as num).toDouble(),
          (map['longitude'] as num).toDouble(),
        );
      }

      if (type == 'documentReference') {
        final path = map['path']?.toString();

        if (path == null || path.isEmpty) {
          throw const FormatException(
            'Document Reference path পাওয়া যায়নি।',
          );
        }

        return _firestore.doc(path);
      }

      if (type == 'dateTime') {
        return DateTime.parse(
          map['value'].toString(),
        );
      }

      return map.map(
        (key, item) => MapEntry(
          key,
          _restoreFirestoreValues(item),
        ),
      );
    }

    return value;
  }

  // ---------------- LOAD GOOGLE SHEETS DATA ----------------

  Future<Map<String, List<Map<String, dynamic>>>>
      _loadLegacySources() async {
    return ApiService.withLegacyBackend(() async {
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

    final stock = await StockService.loadLegacyForMigration();
    result['stock_items'] = stock.items.map((e) => e.toJson()).toList();
    result['stock_transactions'] = stock.transactions.map((e) => e.toJson()).toList();
    result['stock_payments'] = stock.payments.map((e) => e.toJson()).toList();
    result['stock_expenses'] = stock.expenses.map((e) => e.toJson()).toList();
    result['stock_locations'] = stock.locations.map((e) => e.toJson()).toList();
    result['stock_parties'] = stock.parties.map((e) => e.toJson()).toList();
    result['stock_movements'] = stock.movements.map((e) => e.toJson()).toList();
    result['stock_adjustments'] = stock.adjustments.map((e) => e.toJson()).toList();
    result['stock_auditLogs'] = stock.auditLogs.map((e) => e.toJson()).toList();
    result['stock_reservations'] = stock.reservations.map((e) => e.toJson()).toList();
    return result;
  
    });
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
          .toList();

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
              .toList();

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

  String _canonicalRow(Map<String, dynamic> row) {
    final normalized = <String, dynamic>{};

    final keys = row.keys.where((key) {
      final lower = key.toLowerCase();

      return lower != 'rowindex' &&
          lower != 'rownumber' &&
          lower != 'sheetrow';
    }).toList()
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
        row['RowIndex'] ?? row['id'] ?? row['productId'] ?? row['transactionId'];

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
