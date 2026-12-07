import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firestore data layer for the dealership module.
/// Financial cash movements are also written to the app-wide `transactions`
/// collection so the main dashboard's totalAssets calculation stays in sync.
class DealershipService {
  DealershipService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const products = 'dealership_products';
  static const parties = 'dealership_parties';
  static const transactions = 'dealership_transactions';
  static const payments = 'dealership_payments';
  static const expenses = 'dealership_expenses';
  static const orders = 'dealership_orders';
  static const _mainTransactions = 'transactions';

  static String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  static String newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_uid.hashCode.abs()}';

  static double number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(
              (value ?? '0').toString().replaceAll(',', '').trim()) ??
          0;

  static String text(dynamic value) => (value ?? '').toString();

  static Map<String, dynamic> _doc(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) =>
      {...document.data(), 'id': document.id};

  static Future<List<Map<String, dynamic>>> _list(String collection) async {
    try {
      final snapshot = await _db
          .collection(collection)
          .orderBy('updatedAt', descending: true)
          .limit(1000)
          .get();
      return snapshot.docs.map(_doc).toList();
    } catch (_) {
      final snapshot = await _db.collection(collection).limit(1000).get();
      return snapshot.docs.map(_doc).toList();
    }
  }

  static Future<Map<String, List<Map<String, dynamic>>>> loadAll() async {
    if (_uid.isEmpty) throw StateError('Firebase login session পাওয়া যায়নি।');
    final results = await Future.wait([
      _list(products),
      _list(parties),
      _list(transactions),
      _list(payments),
      _list(expenses),
      _list(orders),
    ]);
    return {
      'products': results[0],
      'parties': results[1],
      'transactions': results[2],
      'payments': results[3],
      'expenses': results[4],
      'orders': results[5],
    };
  }

  static Future<void> _save(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    if (_uid.isEmpty) throw StateError('Firebase login session পাওয়া যায়নি।');
    if (id.trim().isEmpty) throw ArgumentError('রেকর্ড ID খালি।');
    await _db.collection(collection).doc(id).set({
      ...data,
      'id': id,
      'updatedBy': _uid,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': data['createdAt'] ?? FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> saveProduct(Map<String, dynamic> data) => _save(
        products,
        text(data['id']).isEmpty ? newId('prd') : text(data['id']),
        data,
      );

  static Future<void> saveParty(Map<String, dynamic> data) => _save(
        parties,
        text(data['id']).isEmpty ? newId('pty') : text(data['id']),
        data,
      );

  static Future<void> saveExpense(Map<String, dynamic> data) => _save(
        expenses,
        text(data['id']).isEmpty ? newId('exp') : text(data['id']),
        data,
      );

  static Future<void> saveOrder(Map<String, dynamic> data) => _save(
        orders,
        text(data['id']).isEmpty ? newId('ord') : text(data['id']),
        data,
      );

  static Future<void> delete(String collection, String id) async {
    const allowed = {products, parties, expenses, orders};
    if (!allowed.contains(collection)) {
      throw StateError('এই রেকর্ড সরাসরি মুছে ফেলা যাবে না।');
    }
    await _db.collection(collection).doc(id).delete();
  }

  /// Writes only real cash movements to the central ledger:
  /// purchase = expense (decreases total assets), sale = income (increases).
  /// Credit portions are posted only when the customer/supplier pays later.
  static void _writeMainLedger(
    Transaction firestoreTransaction,
    String tradeId,
    String tradeType,
    String partyName,
    double amount,
    DateTime date,
    String note,
  ) {
    if (amount <= 0) return;

    final ledgerType = _ledgerType(tradeType);
    if (ledgerType == null) return;

    final ledgerId = 'dealership_${tradeId}_initial';
    final ledgerRef = _db.collection(_mainTransactions).doc(ledgerId);
    firestoreTransaction.set(ledgerRef, _ledgerRecord(
      id: ledgerId,
      type: ledgerType,
      amount: amount,
      date: date,
      note: note,
      partyName: partyName,
      sourceId: tradeId,
    ));
  }

  static String? _ledgerType(String tradeType) {
    switch (tradeType) {
      case 'ক্রয়':
        return 'খরচ';
      case 'বিক্রয়':
        return 'আয়';
      case 'ক্রয় ফেরত':
        return 'আয়';
      case 'বিক্রয় ফেরত':
        return 'খরচ';
      default:
        return null;
    }
  }

  static Map<String, dynamic> _ledgerRecord({
    required String id,
    required String type,
    required double amount,
    required DateTime date,
    required String note,
    required String partyName,
    required String sourceId,
  }) {
    final dateText = date.toIso8601String();
    final description = 'ডিলারশিপ: $note';
    return {
      'id': id,
      'rowIndex': id,
      'RowIndex': id,
      'type': type,
      'Type': type,
      'amount': amount,
      'Amount': amount,
      'note': description,
      'Note': description,
      'memberName': partyName.isEmpty ? 'ডিলারশিপ' : partyName,
      'MemberName': partyName.isEmpty ? 'ডিলারশিপ' : partyName,
      'status': 'Paid',
      'Status': 'Paid',
      'date': dateText,
      'Date': dateText,
      'source': 'dealership',
      'sourceId': sourceId,
      'createdBy': _uid,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Purchase increases stock; sale decreases stock. Initial paid cash is
  /// reflected in the main app's totalAssets in the same Firestore transaction.
  static Future<void> createTrade({
    required String type,
    required String partyId,
    required String partyName,
    required List<Map<String, dynamic>> lines,
    required double paidAmount,
    required String note,
    DateTime? at,
  }) async {
    if (_uid.isEmpty) throw StateError('Firebase login session পাওয়া যায়নি।');
    const validTypes = {'ক্রয়', 'বিক্রয়', 'ক্রয় ফেরত', 'বিক্রয় ফেরত'};
    if (!validTypes.contains(type)) throw ArgumentError('লেনদেনের ধরন সঠিক নয়।');
    if (lines.isEmpty) throw ArgumentError('কমপক্ষে একটি পণ্য যোগ করুন।');

    final id = newId('trade');
    final productRefs = <String, DocumentReference<Map<String, dynamic>>>{};
    final quantities = <String, double>{};
    double total = 0;

    for (final line in lines) {
      final productId = text(line['productId']);
      final quantity = number(line['quantity']);
      final unitPrice = number(line['unitPrice']);
      if (productId.isEmpty || quantity <= 0 || unitPrice < 0) {
        throw ArgumentError('পণ্যের পরিমাণ বা মূল্য সঠিক নয়।');
      }
      productRefs[productId] = _db.collection(products).doc(productId);
      quantities[productId] = (quantities[productId] ?? 0) + quantity;
      total += quantity * unitPrice;
    }

    if (paidAmount < 0 || paidAmount > total) {
      throw ArgumentError('জমা/পরিশোধের পরিমাণ মোট টাকার মধ্যে হতে হবে।');
    }

    final now = at ?? DateTime.now();
    final normalizedLines = lines
        .map((line) => {
              ...line,
              'lineTotal': number(line['quantity']) * number(line['unitPrice']),
              'unitCost': number(line['unitCost'] ?? line['costPrice']),
            })
        .toList();
    final tradeRef = _db.collection(transactions).doc(id);

    await _db.runTransaction((transaction) async {
      final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in productRefs.entries) {
        snapshots[entry.key] = await transaction.get(entry.value);
      }

      final stockIncreases = type == 'ক্রয়' || type == 'বিক্রয় ফেরত';
      for (final entry in productRefs.entries) {
        final snapshot = snapshots[entry.key]!;
        if (!snapshot.exists) throw StateError('পণ্য পাওয়া যায়নি: ${entry.key}');
        final currentStock = number(snapshot.data()?['stockQty']);
        final nextStock = currentStock +
            (stockIncreases ? quantities[entry.key]! : -quantities[entry.key]!);
        if (nextStock < 0) {
          throw StateError('পর্যাপ্ত স্টক নেই: ${text(snapshot.data()?['name'])}');
        }
        transaction.update(entry.value, {
          'stockQty': nextStock,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': _uid,
        });
      }

      final tradeData = {
        'id': id,
        'type': type,
        'partyId': partyId,
        'partyName': partyName,
        'lines': normalizedLines,
        'totalAmount': total,
        'paidAmount': paidAmount,
        'dueAmount': total - paidAmount,
        'paymentStatus': paidAmount >= total
            ? 'পরিশোধিত'
            : paidAmount > 0
                ? 'আংশিক'
                : 'বাকি',
        'note': note,
        'date': Timestamp.fromDate(now),
        'createdBy': _uid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      transaction.set(tradeRef, tradeData);
      _writeMainLedger(
        transaction,
        id,
        type,
        partyName,
        paidAmount,
        now,
        '$type • $partyName • $note',
      );
    });
  }

  /// A later collection/payment changes the central totalAssets exactly once.
  static Future<void> recordPayment({
    required String transactionId,
    required double amount,
    required String method,
    String note = '',
  }) async {
    if (_uid.isEmpty) throw StateError('Firebase login session পাওয়া যায়নি।');
    if (amount <= 0) throw ArgumentError('পরিশোধের পরিমাণ শূন্যের বেশি হতে হবে।');

    final tradeRef = _db.collection(transactions).doc(transactionId);
    final paymentId = newId('pay');
    final paymentRef = _db.collection(payments).doc(paymentId);
    final ledgerRef = _db.collection(_mainTransactions).doc('dealership_$paymentId');

    await _db.runTransaction((transaction) async {
      final tradeSnapshot = await transaction.get(tradeRef);
      if (!tradeSnapshot.exists) throw StateError('লেনদেন পাওয়া যায়নি।');

      final trade = tradeSnapshot.data()!;
      final due = number(trade['dueAmount']);
      if (amount > due) throw StateError('পরিশোধের পরিমাণ বকেয়ার চেয়ে বেশি।');

      final tradeType = text(trade['type']);
      final ledgerType = _ledgerType(tradeType);
      if (ledgerType == null) throw StateError('লেনদেনের ধরন সঠিক নয়।');

      final paid = number(trade['paidAmount']) + amount;
      final nextDue = (number(trade['totalAmount']) - paid)
          .clamp(0, double.infinity)
          .toDouble();
      final now = DateTime.now();

      transaction.update(tradeRef, {
        'paidAmount': paid,
        'dueAmount': nextDue,
        'paymentStatus': nextDue == 0 ? 'পরিশোধিত' : 'আংশিক',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(paymentRef, {
        'id': paymentId,
        'transactionId': transactionId,
        'amount': amount,
        'method': method,
        'note': note,
        'date': FieldValue.serverTimestamp(),
        'createdBy': _uid,
      });
      transaction.set(ledgerRef, _ledgerRecord(
        id: 'dealership_$paymentId',
        type: ledgerType,
        amount: amount,
        date: now,
        note: '${tradeType == 'বিক্রয়' ? 'বিক্রয় আদায়' : tradeType == 'ক্রয়' ? 'ক্রয় পরিশোধ' : tradeType} • ${text(trade['partyName'])} • $note',
        partyName: text(trade['partyName']),
        sourceId: transactionId,
      ));
    });
  }

  static Future<void> updateOrderStatus(String id, String status) async =>
      _db.collection(orders).doc(id).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': _uid,
      });
}
