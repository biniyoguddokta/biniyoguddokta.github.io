import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firestore service for Online Business. All module data is isolated from
/// Dealership; only actual cash movements are mirrored to the app ledger.
class OnlineBusinessService {
  OnlineBusinessService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const products = 'online_business_products';
  static const customers = 'online_business_customers';
  static const suppliers = 'online_business_suppliers';
  static const orders = 'online_business_orders';
  static const payments = 'online_business_payments';
  static const expenses = 'online_business_expenses';
  static const returns = 'online_business_returns';
  static const coupons = 'online_business_coupons';
  static const deliveries = 'online_business_deliveries';
  static const invoices = 'online_business_invoices';
  static const _mainLedger = 'transactions';

  static String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  static String newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_uid.hashCode.abs()}';

  static double number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse((value ?? '0').toString().replaceAll(',', '').trim()) ?? 0;
  static String text(dynamic value) => (value ?? '').toString();

  static Future<List<Map<String, dynamic>>> _list(String collection) async {
    final snapshot = await _db.collection(collection).limit(1500).get();
    return snapshot.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  static Future<Map<String, List<Map<String, dynamic>>>> loadAll() async {
    _requireLogin();
    final result = await Future.wait([
      _list(products), _list(customers), _list(suppliers), _list(orders),
      _list(payments), _list(expenses), _list(returns), _list(coupons),
      _list(deliveries), _list(invoices),
    ]);
    return {
      'products': result[0], 'customers': result[1], 'suppliers': result[2],
      'orders': result[3], 'payments': result[4], 'expenses': result[5],
      'returns': result[6], 'coupons': result[7], 'deliveries': result[8],
      'invoices': result[9],
    };
  }

  static void _requireLogin() {
    if (_uid.isEmpty) throw StateError('Firebase login session পাওয়া যায়নি।');
  }

  static Future<void> _save(String collection, Map<String, dynamic> data,
      {String? id}) async {
    _requireLogin();
    final key = (id ?? text(data['id'])).trim().isEmpty
        ? newId('ob') : (id ?? text(data['id']));
    await _db.collection(collection).doc(key).set({
      ...data,
      'id': key,
      'updatedBy': _uid,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': data['createdAt'] ?? FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> saveProduct(Map<String, dynamic> data) =>
      _save(products, data);
  static Future<void> saveCustomer(Map<String, dynamic> data) =>
      _save(customers, data);
  static Future<void> saveSupplier(Map<String, dynamic> data) =>
      _save(suppliers, data);
  static Future<void> saveCoupon(Map<String, dynamic> data) =>
      _save(coupons, data);
  static Future<void> saveInvoice(Map<String, dynamic> data) =>
      _save(invoices, data);
  static Future<void> saveDelivery(Map<String, dynamic> data) =>
      _save(deliveries, data);

  static Future<void> deleteRecord(String collection, String id) async {
    _requireLogin();
    const allowed = {products, customers, suppliers, coupons, invoices, deliveries};
    if (!allowed.contains(collection)) {
      throw StateError('এই রেকর্ড সরাসরি মুছে ফেলা যাবে না।');
    }
    await _db.collection(collection).doc(id).delete();
  }

  static String? _ledgerType(String orderType) {
    switch (orderType) {
      case 'ক্রয়': return 'খরচ';
      case 'বিক্রয়': return 'আয়';
      case 'ক্রয় ফেরত': return 'আয়';
      case 'বিক্রয় ফেরত': return 'খরচ';
      default: return null;
    }
  }

  static Map<String, dynamic> _ledgerData({
    required String id,
    required String type,
    required double amount,
    required String note,
    required String party,
    required DateTime date,
    required String sourceId,
  }) {
    final dateText = date.toIso8601String();
    final description = 'অনলাইন ব্যবসা: $note';
    return {
      'id': id, 'rowIndex': id, 'RowIndex': id,
      'type': type, 'Type': type,
      'amount': amount, 'Amount': amount,
      'note': description, 'Note': description,
      'memberName': party.isEmpty ? 'অনলাইন ব্যবসা' : party,
      'MemberName': party.isEmpty ? 'অনলাইন ব্যবসা' : party,
      'status': 'Paid', 'Status': 'Paid',
      'date': dateText, 'Date': dateText,
      'source': 'online_business', 'sourceId': sourceId,
      'createdBy': _uid, 'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Creates a purchase/sale order. Stock and central cash ledger update
  /// atomically. Only paidAmount affects total assets; credit is excluded.
  static Future<String> createTrade({
    required String type,
    required String partyId,
    required String partyName,
    required List<Map<String, dynamic>> lines,
    required double paidAmount,
    required String paymentMethod,
    String note = '',
    DateTime? date,
  }) async {
    _requireLogin();
    const valid = {'ক্রয়', 'বিক্রয়', 'ক্রয় ফেরত', 'বিক্রয় ফেরত'};
    if (!valid.contains(type)) throw ArgumentError('লেনদেনের ধরন সঠিক নয়।');
    if (lines.isEmpty) throw ArgumentError('কমপক্ষে একটি পণ্য যোগ করুন।');

    final id = newId('ob_order');
    final orderRef = _db.collection(orders).doc(id);
    final productRefs = <String, DocumentReference<Map<String, dynamic>>>{};
    final quantities = <String, double>{};
    double total = 0;
    for (final line in lines) {
      final productId = text(line['productId']);
      final qty = number(line['quantity']);
      final price = number(line['unitPrice']);
      if (productId.isEmpty || qty <= 0 || price < 0) {
        throw ArgumentError('পণ্য, পরিমাণ বা মূল্য সঠিক নয়।');
      }
      productRefs[productId] = _db.collection(products).doc(productId);
      quantities[productId] = (quantities[productId] ?? 0) + qty;
      total += qty * price;
    }
    if (paidAmount < 0 || paidAmount > total) {
      throw ArgumentError('পরিশোধ/আদায়ের পরিমাণ মোট টাকার মধ্যে হতে হবে।');
    }

    final now = date ?? DateTime.now();
    final normalized = lines.map((line) => {
      ...line,
      'lineTotal': number(line['quantity']) * number(line['unitPrice']),
      'unitCost': number(line['unitCost'] ?? line['costPrice']),
    }).toList();
    final paymentId = newId('ob_payment');
    final paymentRef = _db.collection(payments).doc(paymentId);
    final ledgerId = 'online_business_$id';
    final ledgerRef = _db.collection(_mainLedger).doc(ledgerId);

    await _db.runTransaction((tx) async {
      final productSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in productRefs.entries) {
        productSnapshots[entry.key] = await tx.get(entry.value);
      }
      final stockIncrease = type == 'ক্রয়' || type == 'বিক্রয় ফেরত';
      for (final entry in productRefs.entries) {
        final snap = productSnapshots[entry.key]!;
        if (!snap.exists) throw StateError('পণ্য পাওয়া যায়নি: ${entry.key}');
        final current = number(snap.data()?['stockQty']);
        final next = current + (stockIncrease ? 1 : -1) * quantities[entry.key]!;
        if (next < 0) throw StateError('পর্যাপ্ত স্টক নেই: ${text(snap.data()?['name'])}');
        tx.update(entry.value, {
          'stockQty': next, 'updatedAt': FieldValue.serverTimestamp(), 'updatedBy': _uid,
        });
      }
      tx.set(orderRef, {
        'id': id, 'type': type, 'partyId': partyId, 'partyName': partyName,
        'lines': normalized, 'totalAmount': total, 'paidAmount': paidAmount,
        'dueAmount': total - paidAmount,
        'paymentStatus': paidAmount >= total ? 'পরিশোধিত' : paidAmount > 0 ? 'আংশিক' : 'বাকি',
        'status': type == 'বিক্রয়' ? 'নতুন' : 'সম্পন্ন',
        'paymentMethod': paymentMethod, 'note': note,
        'date': Timestamp.fromDate(now), 'createdBy': _uid,
        'createdAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp(),
      });
      if (paidAmount > 0) {
        tx.set(paymentRef, {
          'id': paymentId, 'orderId': id, 'amount': paidAmount,
          'direction': type, 'method': paymentMethod, 'note': note,
          'date': Timestamp.fromDate(now), 'createdBy': _uid,
        });
        final kind = _ledgerType(type);
        if (kind != null) tx.set(ledgerRef, _ledgerData(
          id: ledgerId, type: kind, amount: paidAmount,
          note: '$type • $partyName • $note', party: partyName,
          date: now, sourceId: id,
        ));
      }
    });
    return id;
  }

  /// Records later payment/collection against an order and mirrors the cash
  /// movement to the main ledger in the same Firestore transaction.
  static Future<void> recordPayment({
    required String orderId,
    required double amount,
    required String method,
    String note = '',
  }) async {
    _requireLogin();
    if (amount <= 0) throw ArgumentError('টাকার পরিমাণ শূন্যের বেশি হতে হবে।');
    final orderRef = _db.collection(orders).doc(orderId);
    final paymentId = newId('ob_payment');
    final paymentRef = _db.collection(payments).doc(paymentId);
    final ledgerId = 'online_business_$paymentId';
    final ledgerRef = _db.collection(_mainLedger).doc(ledgerId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) throw StateError('অর্ডার পাওয়া যায়নি।');
      final data = snap.data()!;
      final due = number(data['dueAmount']);
      if (amount > due) throw StateError('পরিশোধ/আদায়ের পরিমাণ বকেয়ার চেয়ে বেশি।');
      final type = text(data['type']);
      final ledgerType = _ledgerType(type);
      if (ledgerType == null) throw StateError('লেনদেনের ধরন সঠিক নয়।');
      final paid = number(data['paidAmount']) + amount;
      final nextDue = (number(data['totalAmount']) - paid).clamp(0, double.infinity).toDouble();
      final now = DateTime.now();
      tx.update(orderRef, {
        'paidAmount': paid, 'dueAmount': nextDue,
        'paymentStatus': nextDue == 0 ? 'পরিশোধিত' : 'আংশিক',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(paymentRef, {
        'id': paymentId, 'orderId': orderId, 'amount': amount,
        'direction': type, 'method': method, 'note': note,
        'date': Timestamp.fromDate(now), 'createdBy': _uid,
      });
      tx.set(ledgerRef, _ledgerData(
        id: ledgerId, type: ledgerType, amount: amount,
        note: '${type == 'বিক্রয়' ? 'বিক্রয় আদায়' : 'ক্রয় পরিশোধ'} • ${text(data['partyName'])} • $note',
        party: text(data['partyName']), date: now, sourceId: orderId,
      ));
    });
  }

  static Future<void> saveExpense({
    required String title,
    required double amount,
    String category = 'অন্যান্য',
    String method = 'Cash',
    String note = '',
    DateTime? date,
  }) async {
    _requireLogin();
    if (amount <= 0) throw ArgumentError('ব্যয়ের পরিমাণ শূন্যের বেশি হতে হবে।');
    final id = newId('ob_expense');
    final now = date ?? DateTime.now();
    final expenseRef = _db.collection(expenses).doc(id);
    final ledgerId = 'online_business_$id';
    final ledgerRef = _db.collection(_mainLedger).doc(ledgerId);
    await _db.runTransaction((tx) async {
      tx.set(expenseRef, {
        'id': id, 'title': title, 'amount': amount, 'category': category,
        'method': method, 'note': note, 'date': Timestamp.fromDate(now),
        'createdBy': _uid, 'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(ledgerRef, _ledgerData(
        id: ledgerId, type: 'খরচ', amount: amount,
        note: 'ব্যয় • $title • $note', party: 'অনলাইন ব্যবসা',
        date: now, sourceId: id,
      ));
    });
  }

  static Future<void> updateOrderStatus(String id, String status) async {
    _requireLogin();
    await _db.collection(orders).doc(id).update({
      'status': status, 'updatedBy': _uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
