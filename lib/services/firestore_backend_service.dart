import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Firestore data gateway. Imported legacy_* collections are read-only source
/// snapshots; all new writes go to canonical collections.
///
/// NOTE: addMember এখন legacy_members কালেকশনে রাইট করে (ব্যবহারকারীর
/// অনুরোধে)। বাকি সব রিড/ডুপ্লিকেট-চেক/ডিলিট/আপডেট লজিক আগের মতোই
/// দুই কালেকশন (members + legacy_members) হ্যান্ডেল করে।
class FirestoreBackendService {
  FirestoreBackendService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Map<String, String> _getCollections = {
    'getAllMembers': 'members',
    'getTransactions': 'transactions',
    'getInvestments': 'investments',
    'getMeetings': 'meetings',
    'getConstitution': 'constitution',
    'getLateFees': 'late_fees',
    'getSmsCharges': 'sms_charges',
  };

  static const Map<String, String> _writeCollections = {
    'addMember': 'legacy_members', // ← পরিবর্তিত: আগে ছিল 'members'
    'addTransaction': 'transactions',
    'addInvestment': 'investments',
    'addMeeting': 'meetings',
    'addConstitution': 'constitution',
    'addLateFee': 'late_fees',
  };

  static bool get isReady {
    try {
      return Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _isCurrentUserAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final prefs = await SharedPreferences.getInstance();
    final rawPhone = (prefs.getString('userPhone') ?? '').toString();

    final normalizedPhone = rawPhone
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^0+'), '');

    if (normalizedPhone.isEmpty) return false;

    final roleDoc = await _db
        .collection('admin_roles')
        .doc('somiti_$normalizedPhone')
        .get();

    final registryRole =
        (roleDoc.data()?['role'] ?? '').toString().trim().toLowerCase();

    if (registryRole == 'admin') return true;

    if (roleDoc.exists) {
      return false;
    }

    final memberRef = await _findRecord(
      'members',
      ['phone', 'Phone'],
      rawPhone.trim(),
    );

    if (memberRef == null) return false;

    final memberData = (await memberRef.get()).data();

    final memberRole =
        (memberData?['role'] ?? memberData?['Role'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

    return memberRole == 'admin' || memberRole == 'administrator';
  }

  static Future<List<DocumentReference<Map<String, dynamic>>>>
      _findMemberRefsByPhone(String phone) async {
    final normalized = phone.trim();

    final refs = <DocumentReference<Map<String, dynamic>>>[];

    for (final collectionName in ['members', 'legacy_members']) {
      final snapshot =
          await _db.collection(collectionName).limit(2000).get();

      for (final doc in snapshot.docs) {
        final data = doc.data();

        final storedPhone =
            (data['phone'] ?? data['Phone'] ?? '').toString().trim();

        if (storedPhone == normalized) {
          refs.add(doc.reference);
        }
      }
    }

    return refs;
  }

  static String _id(Map<String, dynamic> data) {
    for (final key in [
      'id',
      'ID',
      'MemberID',
      'ContractID',
      'PaymentID',
      'ProductID',
      'ExpenseID',
      'RowIndex',
      'rowIndex',
      'contractId',
      'paymentId',
      'productId',
      'expenseId',
      'transactionId'
    ]) {
      final value = data[key]?.toString().trim() ?? '';

      if (value.isNotEmpty) {
        return value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      }
    }

    return _db.collection('_ids').doc().id;
  }

  static Map<String, dynamic> _withId(
    QueryDocumentSnapshot<Map<String, dynamic>> d,
  ) {
    final data = d.data();

    final photo = data['profilePic'] ??
        data['ProfilePicUrl'] ??
        data['profilePicUrl'] ??
        data['ProfilePic'] ??
        data['photoUrl'] ??
        data['photoURL'];

    return {
      ...data,
      if (photo != null && photo.toString().isNotEmpty)
        'ProfilePicUrl': photo,
      '_docId': d.id,
      'id': data['id'] ?? d.id,
    };
  }

  // Updated data reading and merging.
  static Future<List<Map<String, dynamic>>> _read(
    String name, {
    String? legacyName,
  }) async {
    final live = await _db.collection(name).limit(2000).get();

    final legacy = await _db
        .collection('legacy_${legacyName ?? name}')
        .limit(2000)
        .get();

    final rows = <String, Map<String, dynamic>>{};

    String getMemberPhone(Map<String, dynamic> data) {
      return (data['phone'] ??
              data['Phone'] ??
              data['mobile'] ??
              data['Mobile'] ??
              '')
          .toString()
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^0+'), '');
    }

    // First load legacy records.
    for (final doc in legacy.docs) {
      final data = _withId(doc);

      if (name == 'members') {
        final phone = getMemberPhone(data);

        final key = phone.isNotEmpty
            ? 'phone_$phone'
            : 'legacy_${doc.id}';

        rows[key] = data;
      } else {
        rows[doc.id] = data;
      }
    }

    // Canonical records take priority over legacy records.
    for (final doc in live.docs) {
      final data = _withId(doc);

      if (name == 'members') {
        final phone = getMemberPhone(data);

        final key = phone.isNotEmpty
            ? 'phone_$phone'
            : 'live_${doc.id}';

        rows[key] = data;
      } else {
        rows[doc.id] = data;
      }
    }

    return rows.values.toList();
  }

  static String _digitsOnly(String value) {
    return value.replaceAll(RegExp(r'\D'), '');
  }

  static Set<String> _phoneVariants(String raw) {
    final out = <String>{};
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) out.add(trimmed);

    var digits = _digitsOnly(trimmed);
    if (digits.isEmpty) return out;

    out.add(digits);
    if (digits.startsWith('0')) {
      out.add(digits.substring(1));
    }
    if (digits.startsWith('880')) {
      out.add(digits.substring(3));
      out.add('0${digits.substring(3)}');
    } else if (digits.length == 10) {
      out.add('0$digits');
      out.add('880$digits');
    } else if (digits.length == 11 && digits.startsWith('0')) {
      out.add('88$digits');
      out.add(digits.substring(1));
    }
    return out;
  }

  /// সদস্য খোঁজা: ফোন ফরম্যাট আলাদা হলেও মিলবে (017… / 17… / +88017…)
  static Future<DocumentReference<Map<String, dynamic>>?>
      _findMemberByPhoneFlexible(String phone) async {
    final variants = _phoneVariants(phone);
    if (variants.isEmpty) return null;

    for (final name in ['members', 'legacy_members']) {
      final snapshot = await _db.collection(name).limit(2000).get();
      for (final doc in snapshot.docs) {
        final data = doc.data();
        for (final field in ['phone', 'Phone', 'mobile', 'Mobile']) {
          final stored = (data[field] ?? '').toString().trim();
          if (stored.isEmpty) continue;
          if (variants.contains(stored)) return doc.reference;
          final storedDigits = _digitsOnly(stored);
          if (storedDigits.isNotEmpty &&
              variants.any((v) => _digitsOnly(v) == storedDigits ||
                  _digitsOnly(v).endsWith(storedDigits) ||
                  storedDigits.endsWith(_digitsOnly(v)))) {
            return doc.reference;
          }
        }
        // doc id কখনো ফোন হয়
        if (variants.contains(doc.id) ||
            variants.contains(_digitsOnly(doc.id))) {
          return doc.reference;
        }
      }
    }
    return null;
  }

  static Future<DocumentReference<Map<String, dynamic>>?> _findRecord(
    String collection,
    List<String> fields,
    String value, {
    String? legacyCollection,
  }) async {
    for (final name in [
      collection,
      legacyCollection ?? 'legacy_$collection'
    ]) {
      final snapshot = await _db.collection(name).limit(2000).get();

      for (final doc in snapshot.docs) {
        if (doc.id == value) return doc.reference;

        for (final field in fields) {
          if ((doc.data()[field] ?? '').toString() == value) {
            return doc.reference;
          }
        }
      }
    }

    return null;
  }

  static Future<List<DocumentReference<Map<String, dynamic>>>> _findRecords(
    String collection,
    List<String> fields,
    String value, {
    String? legacyCollection,
  }) async {
    final matches =
        <String, DocumentReference<Map<String, dynamic>>>{};

    for (final name in [
      collection,
      legacyCollection ?? 'legacy_$collection'
    ]) {
      final snapshot = await _db.collection(name).limit(2000).get();

      for (final doc in snapshot.docs) {
        final data = doc.data();

        final matchesId = doc.id == value ||
            fields.any(
              (field) => (data[field] ?? '').toString() == value,
            );

        if (matchesId) {
          matches['${doc.reference.parent.path}/${doc.id}'] =
              doc.reference;
        }
      }
    }

    return matches.values.toList();
  }

  static Future<dynamic> get(String action) async {
    if (action == 'getInstallmentData') {
      const names = {
        'contracts': 'installment_contracts',
        'payments': 'installment_payments',
        'products': 'installment_products',
        'expenses': 'installment_expenses',
        'linkedMembers': 'installment_linked_members',
        'members': 'installment_members',
      };

      final result = <String, dynamic>{};

      const legacyNames = {
        'contracts': 'installment_data_contracts',
        'payments': 'installment_data_payments',
        'products': 'installment_data_products',
        'expenses': 'installment_data_expenses',
        'linkedMembers': 'installment_data_linkedMembers',
        'members': 'installment_data_members',
      };

      for (final e in names.entries) {
        result[e.key] = await _read(
          e.value,
          legacyName: legacyNames[e.key],
        );
      }

      final legacyRoot =
          await _db.collection('legacy_installment_data').limit(2000).get();

      result['legacy'] = legacyRoot.docs.map(_withId).toList();

      return result;
    }

    final collection = _getCollections[action];

    if (collection == null) {
      throw StateError('Unsupported Firestore GET action: $action');
    }

    return _read(collection);
  }

  static Future<Map<String, dynamic>> stockGetData() async {
    const collections = [
      'items',
      'transactions',
      'payments',
      'expenses',
      'locations',
      'parties',
      'movements',
      'adjustments',
      'auditLogs',
      'reservations'
    ];

    final result = <String, dynamic>{};

    for (final key in collections) {
      final live =
          await _db.collection('stock_$key').limit(2000).get();

      final legacy =
          await _db.collection('legacy_stock_$key').limit(2000).get();

      final docs = <String, Map<String, dynamic>>{};

      for (final d in legacy.docs) {
        docs[d.id] = _withId(d);
      }

      for (final d in live.docs) {
        docs[d.id] = _withId(d);
      }

      result[key] = docs.values.toList();
    }

    return {
      'status': 'success',
      'data': result,
    };
  }

  static Future<Map<String, dynamic>> stockPost(
    String action,
    Map<String, dynamic> payload,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      throw StateError('Firebase login session পাওয়া যায়নি।');
    }

    const saveRoutes = {
      'stockSaveItem': 'items',
      'stockSaveTransaction': 'transactions',
      'stockSavePayment': 'payments',
      'stockSaveExpense': 'expenses',
      'stockSaveLocation': 'locations',
      'stockSaveParty': 'parties',
      'stockSaveMovement': 'movements',
      'stockSaveAdjustment': 'adjustments',
      'stockSaveReservation': 'reservations',
    };

    if (saveRoutes.containsKey(action)) {
      final type = saveRoutes[action]!;

      final record = Map<String, dynamic>.from(
        payload['record'] as Map? ?? {},
      );

      final id = (payload['id'] ?? record['id'] ?? '').toString();

      if (id.isEmpty) {
        throw StateError('Stock record ID নেই।');
      }

      record['id'] = id;
      record['updatedBy'] = uid;

      final existing = await _findRecord(
        'stock_$type',
        ['id', 'ID'],
        id,
      );

      await (existing ?? _db.collection('stock_$type').doc(id))
          .set(record, SetOptions(merge: true));

      return {'status': 'success'};
    }

    if (action == 'stockDeleteRecord') {
      final type = (payload['entityType'] ?? '').toString();
      final id = (payload['id'] ?? '').toString();

      const allowed = [
        'items',
        'transactions',
        'payments',
        'expenses',
        'locations',
        'parties',
        'movements',
        'adjustments',
        'reservations'
      ];

      if (!allowed.contains(type) || id.isEmpty) {
        throw StateError('Stock delete request সঠিক নয়।');
      }

      final existing = await _findRecord(
        'stock_$type',
        ['id', 'ID'],
        id,
      );

      if (existing != null) {
        await existing.delete();
      }

      return {'status': 'success'};
    }

    if (action == 'stockApproveAdjustment') {
      final id = (payload['id'] ?? '').toString();

      final ref = await _findRecord(
        'stock_adjustments',
        ['id', 'ID'],
        id,
      );

      await (ref ?? _db.collection('stock_adjustments').doc(id)).set({
        'approvalStatus': payload['approvalStatus'],
        'approvalReason': payload['reason'],
        'approvedBy': uid,
        'approvedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return {'status': 'success'};
    }

    if (action == 'stockRecordPayment') {
      final payment = Map<String, dynamic>.from(
        payload['payment'] as Map? ?? {},
      );

      final id = (payment['id'] ?? '').toString();

      if (id.isEmpty) {
        throw StateError('Payment ID নেই।');
      }

      final paymentRef = await _findRecord(
            'stock_payments',
            ['id', 'ID'],
            id,
          ) ??
          _db.collection('stock_payments').doc(id);

      final transactionId =
          (payment['referenceId'] ?? '').toString();

      final transactionRef = await _findRecord(
        'stock_transactions',
        ['id', 'ID'],
        transactionId,
      );

      await _db.runTransaction((t) async {
        final paymentSnapshot = await t.get(paymentRef);

        DocumentSnapshot<Map<String, dynamic>>? snapshot;

        if (transactionRef != null) {
          snapshot = await t.get(transactionRef);
        }

        t.set(paymentRef, payment, SetOptions(merge: true));

        if (!paymentSnapshot.exists &&
            transactionRef != null &&
            snapshot != null &&
            snapshot.exists) {
          final record = snapshot.data()!;

          final paid =
              ((record['paidAmount'] as num? ?? 0).toDouble()) +
                  ((payment['amount'] as num? ?? 0).toDouble());

          final total =
              (record['totalAmount'] as num? ?? 0).toDouble();

          t.update(transactionRef, {
            'paidAmount': paid,
            'dueAmount':
                (total - paid).clamp(0, double.infinity).toDouble(),
            'paymentStatus': paid >= total ? 'Paid' : 'Partial',
          });
        }
      });

      return {'status': 'success'};
    }

    if (action == 'stockTransfer') {
      final movement = Map<String, dynamic>.from(
        payload['movement'] as Map? ?? {},
      );

      final id = (movement['id'] ?? '').toString();

      if (id.isEmpty) {
        throw StateError('Movement ID নেই।');
      }

      final ref = await _findRecord(
        'stock_movements',
        ['id', 'ID'],
        id,
      );

      await (ref ?? _db.collection('stock_movements').doc(id))
          .set(movement, SetOptions(merge: true));

      return {'status': 'success'};
    }

    if (action == 'stockCreatePurchase' ||
        action == 'stockCreateSale' ||
        action == 'stockReturnTransaction') {
      final tx = Map<String, dynamic>.from(
        payload['transaction'] as Map? ?? {},
      );

      final id = (tx['id'] ?? '').toString();

      if (id.isEmpty) {
        throw StateError('Transaction ID নেই।');
      }

      final lines = (tx['lines'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final quantities = <String, double>{};

      for (final line in lines) {
        final productId = (line['productId'] ?? '').toString();

        if (productId.isEmpty) {
          throw StateError('Transaction line-এ productId নেই।');
        }

        quantities[productId] =
            (quantities[productId] ?? 0) +
                ((line['quantity'] as num? ?? 0).toDouble());
      }

      final productRefs =
          <String, DocumentReference<Map<String, dynamic>>>{};

      for (final productId in quantities.keys) {
        productRefs[productId] = await _findRecord(
              'stock_items',
              ['id', 'ID', 'ProductID'],
              productId,
            ) ??
            _db.collection('stock_items').doc(productId);
      }

      await _db.runTransaction((t) async {
        final snapshots =
            <String, DocumentSnapshot<Map<String, dynamic>>>{};

        for (final entry in productRefs.entries) {
          snapshots[entry.key] = await t.get(entry.value);
        }

        for (final entry in productRefs.entries) {
          final snap = snapshots[entry.key]!;

          if (!snap.exists) {
            throw StateError('স্টক পণ্য পাওয়া যায়নি: ${entry.key}');
          }

          final current = Map<String, dynamic>.from(snap.data()!);

          final qty =
              (current['quantity'] as num? ?? 0).toDouble();

          final amount = quantities[entry.key]!;

          final delta =
              action == 'stockCreateSale' ? -amount : amount;

          final available = qty -
              (current['reservedQuantity'] as num? ?? 0).toDouble() -
              (current['damagedQuantity'] as num? ?? 0).toDouble();

          if (action == 'stockCreateSale' && amount > available) {
            throw StateError(
              'পর্যাপ্ত ব্যবহারযোগ্য স্টক নেই: ${current['name'] ?? entry.key}',
            );
          }

          if (qty + delta < 0) {
            throw StateError(
              'পর্যাপ্ত স্টক নেই: ${current['name'] ?? entry.key}',
            );
          }

          t.update(entry.value, {
            'quantity': qty + delta,
            'updatedBy': uid,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        t.set(
          _db.collection('stock_transactions').doc(id),
          {
            ...tx,
            'createdBy': uid,
            'createdAt': FieldValue.serverTimestamp(),
          },
        );
      });

      return {'status': 'success'};
    }

    if (action == 'stockReconcile') {
      final id = (payload['productId'] ?? '').toString();

      final qty =
          (payload['countedQuantity'] as num?)?.toDouble();

      if (id.isEmpty || qty == null || qty < 0) {
        throw StateError('Reconciliation data সঠিক নয়।');
      }

      final itemRef = await _findRecord(
        'stock_items',
        ['id', 'ID', 'ProductID'],
        id,
      );

      if (itemRef == null) {
        throw StateError('স্টক পণ্য পাওয়া যায়নি।');
      }

      await itemRef.update({
        'quantity': qty,
        'updatedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final auditId = _db.collection('stock_adjustments').doc().id;

      await _db.collection('stock_adjustments').doc(auditId).set({
        'id': auditId,
        'productId': id,
        'type': 'reconcile',
        'countedQuantity': qty,
        'reason': payload['reason'],
        'locationId': payload['locationId'],
        'batchNumber': payload['batchNumber'],
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return {'status': 'success'};
    }

    throw StateError('Unsupported Firestore stock action: $action');
  }

  static Future<Map<String, dynamic>> post(
    String action,
    Map<String, dynamic> data,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      throw StateError('Firebase login session পাওয়া যায়নি।');
    }

    if (action == 'addLateFee' || action == 'updateLateFee' || action == 'deleteLateFee' ||
        action == 'saveSmsCharge' || action == 'deleteSmsCharge') {
      if (!await _isCurrentUserAdmin()) {
        throw StateError('শুধু অ্যাডমিন এই তথ্য পরিবর্তন করতে পারবেন।');
      }
      final isSms = action == 'saveSmsCharge' || action == 'deleteSmsCharge';
      final collection = isSms ? 'sms_charges' : 'late_fees';
      final id = (data['id'] ?? '').toString().trim();
      if (action == 'deleteLateFee' || action == 'deleteSmsCharge') {
        if (id.isEmpty) throw StateError('রেকর্ড ID পাওয়া যায়নি।');
        await _db.collection(collection).doc(id).delete();
        return {'status': 'success'};
      }
      final record = Map<String, dynamic>.from(data)..remove('token');
      final recordId = id.isEmpty ? _db.collection(collection).doc().id : id;
      record['id'] = recordId;
      record['updatedBy'] = uid;
      record['updatedAt'] = FieldValue.serverTimestamp();
      if (action == 'addLateFee') {
        record['createdBy'] = uid;
        record['createdAt'] = FieldValue.serverTimestamp();
      }
      await _db.collection(collection).doc(recordId).set(record, SetOptions(merge: true));
      return {'status': 'success', 'id': recordId};
    }

    if (action == 'deleteMember') {
      if (!await _isCurrentUserAdmin()) {
        throw StateError('শুধু অ্যাডমিন সদস্য মুছতে পারবেন।');
      }

      final phone = (data['phone'] ?? '').toString();

      final memberRef = await _findRecord(
        'members',
        ['phone', 'Phone'],
        phone,
      );

      if (memberRef == null) {
        throw StateError('সদস্য পাওয়া যায়নি।');
      }

      await memberRef.delete();

      return {
        'status': 'success',
        'message': 'সদস্যের Firestore প্রোফাইল মুছে ফেলা হয়েছে।'
      };
    }

    if (action == 'updateRole' ||
        action == 'updateDesignation' ||
        action == 'updateOrder' ||
        action == 'updatePin' ||
        action == 'updateProfilePic' ||
        action == 'updateMemberProfile') {
      if (action == 'updateRole' && !await _isCurrentUserAdmin()) {
        throw StateError(
          'শুধু অ্যাডমিন অন্য সদস্যের Role পরিবর্তন করতে পারবেন।',
        );
      }

      final phone = (data['phone'] ?? '').toString();

      // আগে exact string match-এ ফোন ফরম্যাট মিল না হলে সদস্য পাওয়া যেত না
      // → সোশ্যাল লিংক Firestore-এ সেভ হতো না। এখন নরমালাইজড ম্যাচ।
      final memberRef = await _findMemberByPhoneFlexible(phone) ??
          await _findRecord(
            'members',
            ['phone', 'Phone'],
            phone,
          );

      if (memberRef == null) {
        throw StateError(
          'সদস্য পাওয়া যায়নি। ফোন নম্বর চেক করুন ($phone)।',
        );
      }

      final patch = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp()
      };

      if (action == 'updateRole') {
        patch['role'] = data['newRole'];
        patch['Role'] = data['newRole'];
      }

      if (action == 'updateDesignation') {
        patch['designation'] = data['designation'];
        patch['Designation'] = data['designation'];
      }

      // কমিটির সদস্যদের ক্রম (১, ২, ৩...) সেভ
      if (action == 'updateOrder') {
        final orderVal =
            int.tryParse((data['order'] ?? '0').toString().trim()) ?? 0;
        patch['order'] = orderVal;
        patch['Order'] = orderVal;
        patch['serial'] = orderVal;
        patch['Serial'] = orderVal;
      }

      if (action == 'updateProfilePic' ||
          action == 'updateMemberProfile') {
        final image = (data['base64'] ?? '').toString();

        if (image.isNotEmpty) {
          if (image.length > 700000) {
            throw StateError('ছবিটি বড়। ছোট ছবি নির্বাচন করুন।');
          }

          patch['profilePic'] = image;

          for (final oldKey in [
            'ProfilePicUrl',
            'profilePicUrl',
            'ProfilePic',
            'photoUrl',
            'photoURL'
          ]) {
            patch[oldKey] = FieldValue.delete();
          }
        }

        if (action == 'updateMemberProfile') {
          final wa = (data['whatsappLink'] ?? '').toString().trim();
          final fb = (data['facebookLink'] ?? '').toString().trim();
          final ms = (data['messengerLink'] ?? '').toString().trim();
          // Telegram UI — googleLink-এও রাখা হয় পুরনো ডেটার সাথে সামঞ্জস্যের জন্য
          final telegram = (data['telegramLink'] ?? data['googleLink'] ?? '')
              .toString()
              .trim();

          // ক্যাননিক্যাল + লিগ্যাসি কী — রিড পাথ যেকোনো কী পড়লেও পাবে
          patch['whatsappLink'] = wa;
          patch['WhatsApp'] = wa;
          patch['Whatsapp'] = wa;
          patch['whatsapp'] = wa;
          patch['WhatsAppUrl'] = wa;
          patch['whatsappUrl'] = wa;

          patch['facebookLink'] = fb;
          patch['Facebook'] = fb;
          patch['facebook'] = fb;
          patch['FacebookUrl'] = fb;
          patch['facebookUrl'] = fb;

          patch['messengerLink'] = ms;
          patch['Messenger'] = ms;
          patch['messenger'] = ms;
          patch['MessengerUrl'] = ms;
          patch['messengerUrl'] = ms;

          patch['telegramLink'] = telegram;
          patch['Telegram'] = telegram;
          patch['telegram'] = telegram;
          patch['TelegramUrl'] = telegram;
          patch['telegramUrl'] = telegram;
          patch['googleLink'] = telegram;
          patch['Google'] = telegram;
          patch['google'] = telegram;
          patch['GoogleUrl'] = telegram;
          patch['googleUrl'] = telegram;

          final fields = data['profileFields'];

          if (fields is Map &&
              FirebaseAuth.instance.currentUser != null) {
            final role =
                (data['actorRole'] ?? '').toString().toLowerCase();

            if (role == 'admin') {
              for (final entry in fields.entries) {
                final key = entry.key.toString();

                if (const [
                  'Name',
                  'Phone',
                  'Email',
                  'Designation',
                  'Address',
                  'Role',
                  'Status',
                  'JoinDate',
                  'MemberID'
                ].contains(key)) {
                  patch[key] = entry.value;
                }
              }

              if (patch.containsKey('Name')) {
                patch['name'] = patch['Name'];
              }

              if (patch.containsKey('Phone')) {
                patch['phone'] = patch['Phone'];
              }

              if (patch.containsKey('Email')) {
                patch['email'] = patch['Email'];
              }

              if (patch.containsKey('Designation')) {
                patch['designation'] = patch['Designation'];
              }

              if (patch.containsKey('Address')) {
                patch['address'] = patch['Address'];
              }

              if (patch.containsKey('Role')) {
                patch['role'] = patch['Role'];
              }

              if (patch.containsKey('Status')) {
                patch['status'] = patch['Status'];
              }

              if (patch.containsKey('MemberID')) {
                patch['memberId'] = patch['MemberID'];
              }
            }
          }
        }
      }

      if (action == 'updateRole') {
        final refs = await _findMemberRefsByPhone(phone);

        if (refs.isEmpty) {
          throw StateError('সদস্যের রেকর্ড পাওয়া যায়নি।');
        }

        final normalizedPhone = phone
            .replaceAll(RegExp(r'\D'), '')
            .replaceFirst(RegExp(r'^0+'), '');

        if (normalizedPhone.isEmpty) {
          throw StateError('সদস্যের বৈধ মোবাইল নম্বর পাওয়া যায়নি।');
        }

        final requestedRole =
            (data['newRole'] ?? 'Member').toString().trim().toLowerCase();

        final normalizedRole =
            requestedRole == 'admin' || requestedRole == 'administrator'
                ? 'admin'
                : 'member';

        final batch = _db.batch();

        for (final ref in refs) {
          batch.set(ref, patch, SetOptions(merge: true));
        }

        batch.set(
          _db.collection('admin_roles').doc('somiti_$normalizedPhone'),
          {
            'uid': 'somiti_$normalizedPhone',
            'role': normalizedRole,
            'isAdmin': normalizedRole == 'admin',
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        await batch.commit();
      } else {
        await memberRef.set(patch, SetOptions(merge: true));
      }

      return {
        'status': 'success',
        'message': 'তথ্য আপডেট হয়েছে।'
      };
    }

    if (action == 'updateTransactionStatus') {
      if (!await _isCurrentUserAdmin()) {
        throw StateError(
          'শুধু অ্যাডমিন লেনদেনের অবস্থা পরিবর্তন করতে পারবেন।',
        );
      }

      final row = data['rowIndex']?.toString() ?? '';

      final ref = await _findRecord(
        'transactions',
        ['rowIndex', 'RowIndex', 'id', 'ID'],
        row,
      );

      if (ref == null) {
        throw StateError('লেনদেন পাওয়া যায়নি।');
      }

      await ref.update({
        'status': data['status'],
        'Status': data['status'],
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return {'status': 'success'};
    }

    if (action == 'updateTransaction' ||
        action == 'deleteTransaction') {
      if (!await _isCurrentUserAdmin()) {
        throw StateError(
          'শুধু অ্যাডমিন লেনদেন পরিবর্তন বা মুছতে পারবেন।',
        );
      }

      final row = (data['rowIndex'] ?? '').toString().trim();

      if (row.isEmpty) {
        throw StateError('লেনদেনের ID পাওয়া যায়নি।');
      }

      final refs = await _findRecords(
        'transactions',
        ['rowIndex', 'RowIndex', 'id', 'ID'],
        row,
      );

      if (refs.isEmpty) {
        throw StateError(
          'লেনদেন পাওয়া যায়নি। তালিকা রিফ্রেশ করুন।',
        );
      }

      Map<String, dynamic>? current;

      for (final ref in refs) {
        final record = (await ref.get()).data();

        if (record != null) {
          current = record;

          if (ref.parent.id == 'transactions') {
            break;
          }
        }
      }

      final currentType =
          (current?['Type'] ?? current?['type'] ?? '').toString().trim();

      if (currentType != 'জমা' &&
          currentType != 'খরচ' &&
          currentType != 'ব্যয়') {
        throw StateError(
          'শুধু জমা ও খরচের তথ্য পরিবর্তন করা যাবে।',
        );
      }

      if (action == 'deleteTransaction') {
        final batch = _db.batch();

        for (final ref in refs) {
          batch.delete(ref);
        }

        await batch.commit();

        return {
          'status': 'success',
          'message': 'লেনদেন মুছে ফেলা হয়েছে।'
        };
      }

      final amount = (data['amount'] ?? '').toString().trim();

      final parsedAmount =
          double.tryParse(amount.replaceAll(',', ''));

      if (parsedAmount == null || parsedAmount <= 0) {
        throw StateError('সঠিক টাকার পরিমাণ লিখুন।');
      }

      final patch = <String, dynamic>{
        'amount': amount,
        'Amount': amount,
        'note': (data['note'] ?? '').toString(),
        'Note': (data['note'] ?? '').toString(),
        'memberName': (data['memberName'] ?? '').toString(),
        'MemberName': (data['memberName'] ?? '').toString(),
        'date': (data['date'] ?? '').toString(),
        'Date': (data['date'] ?? '').toString(),
        'updatedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final batch = _db.batch();

      for (final ref in refs) {
        batch.update(ref, patch);
      }

      await batch.commit();

      return {
        'status': 'success',
        'message': 'লেনদেনের তথ্য আপডেট হয়েছে।'
      };
    }

    if (action.startsWith('installment')) {
      return _installment(action, data, uid);
    }

    final collection = _writeCollections[action];

    if (collection != null) {
      if (action == 'addTransaction' &&
          !await _isCurrentUserAdmin()) {
        throw StateError(
          'শুধু অ্যাডমিন নতুন আর্থিক লেনদেন যোগ করতে পারবেন।',
        );
      }

      final record = Map<String, dynamic>.from(data)
        ..remove('token');

      if (action == 'addMember') {
        record.remove('pin');
        record.remove('PIN');
        record.remove('Pin');

        record.addAll({
          'Name': record['name'],
          'Phone': record['phone'],
          'Email': record['email'],
          'Role': record['role'],
          'Designation': record['designation'],
          'Status': 'Active'
        });
      }

      if (action == 'addTransaction') {
        record.addAll({
          'Type': record['type'],
          'Amount': record['amount'],
          'Note': record['note'],
          'MemberName': record['memberName'],
          'Status': record['status'],
          'Date': record['date'],
          'PaymentMethod': record['paymentMethod']
        });
      }

      if (action == 'addInvestment') {
        record.addAll({
          'Sector': record['sector'],
          'ProjectName': record['projectName'],
          'InvestAmount': record['investAmount'],
          'StartDate': record['startDate'],
          'EndDate': record['endDate'],
          'ProfitAmount': record['profitAmount'],
          'Status': record['status'] ?? 'চলমান'
        });
      }

      if (action == 'addMeeting') {
        record.addAll({
          'Date': record['date'],
          'Title': record['title'],
          'Description': record['description']
        });
      }

      if (action == 'addConstitution') {
        record.addAll({
          'Title': record['title'],
          'Content': record['content']
        });
      }

      record['createdBy'] = uid;
      record['createdAt'] = FieldValue.serverTimestamp();

      if (action == 'addMember') {
        final phone = (record['phone'] ?? '').toString();

        final existingMember = await _findRecord(
          'members',
          ['phone', 'Phone'],
          phone,
        );

        if (existingMember != null) {
          throw StateError(
            'এই ফোন নম্বরে সদস্য আগে থেকেই আছে।',
          );
        }
      }

      final id = _id(record);

      record['id'] = id;

      if (action == 'addInvestment' ||
          action == 'addTransaction') {
        record['rowIndex'] = id;
        record['RowIndex'] = id;
      }

      await _db.collection(collection).doc(id).set(
            record,
            SetOptions(merge: true),
          );

      return {
        'status': 'success',
        'message': 'Firestore-এ সংরক্ষণ হয়েছে।'
      };
    }

    if (action == 'generateAutoDue') {
      final now = DateTime.now();

      final month =
          '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final members = await _read('members');
      final transactions = await _read('transactions');

      final batch = _db.batch();
      var created = 0;

      for (final member in members) {
        final name =
            (member['name'] ?? member['Name'] ?? '').toString();

        final phone =
            (member['phone'] ?? member['Phone'] ?? '').toString();

        if (name.isEmpty || phone.isEmpty) continue;

        final exists = transactions.any((tx) {
          final txName =
              (tx['memberName'] ?? tx['MemberName'] ?? '').toString();

          final date =
              (tx['date'] ?? tx['Date'] ?? '').toString();

          final type =
              (tx['type'] ?? tx['Type'] ?? '').toString();

          return txName == name &&
              date.startsWith(month) &&
              (type.contains('বকেয়া') || type.contains('জমা'));
        });

        if (exists) continue;

        final dueId =
            'auto_due_${month}_${phone.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}';

        final fineId =
            'auto_fine_${month}_${phone.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}';

        batch.set(
          _db.collection('transactions').doc(dueId),
          {
            'id': dueId,
            'rowIndex': dueId,
            'RowIndex': dueId,
            'type': 'বকেয়া',
            'Type': 'বকেয়া',
            'amount': '2000',
            'Amount': '2000',
            'note': 'মাসিক বকেয়া',
            'Note': 'মাসিক বকেয়া',
            'memberName': name,
            'MemberName': name,
            'memberPhone': phone,
            'MemberPhone': phone,
            'status': 'বকেয়া',
            'Status': 'বকেয়া',
            'date': now.toIso8601String(),
            'Date': now.toIso8601String(),
            'createdBy': uid,
            'createdAt': FieldValue.serverTimestamp()
          },
        );

        batch.set(
          _db.collection('transactions').doc(fineId),
          {
            'id': fineId,
            'rowIndex': fineId,
            'RowIndex': fineId,
            'type': 'জরিমানা',
            'Type': 'জরিমানা',
            'amount': '50',
            'Amount': '50',
            'note': 'মাসিক জরিমানা',
            'Note': 'মাসিক জরিমানা',
            'memberName': name,
            'MemberName': name,
            'memberPhone': phone,
            'MemberPhone': phone,
            'status': 'বকেয়া',
            'Status': 'বকেয়া',
            'date': now.toIso8601String(),
            'Date': now.toIso8601String(),
            'createdBy': uid,
            'createdAt': FieldValue.serverTimestamp()
          },
        );

        created++;
      }

      if (created > 0) {
        await batch.commit();
      }

      return {
        'status': 'success',
        'createdMembers': created
      };
    }

    if (action == 'completeInvestment' ||
        action == 'deleteInvestment') {
      final row = data['rowIndex']?.toString() ?? '';

      final ref = await _findRecord(
        'investments',
        ['rowIndex', 'RowIndex', 'id', 'ID'],
        row,
      );

      if (ref == null) {
        throw StateError('বিনিয়োগ রেকর্ড পাওয়া যায়নি।');
      }

      if (action == 'deleteInvestment') {
        await ref.delete();
      } else {
        final profit =
            (data['profitAmount'] ?? '0').toString();

        final profitId =
            'investment_profit_${row}_${(data['completionDate'] ?? DateTime.now().toIso8601String()).toString().replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}';

        final batch = _db.batch();

        batch.update(ref, {
          'status': 'সম্পন্ন',
          'Status': 'সম্পন্ন',
          'profitAmount': profit,
          'ProfitAmount': profit,
          'completionDate': data['completionDate'],
          'CompletionDate': data['completionDate'],
          'note': data['note'],
          'Note': data['note'],
          'updatedAt': FieldValue.serverTimestamp()
        });

        batch.set(
          _db.collection('transactions').doc(profitId),
          {
            'id': profitId,
            'rowIndex': profitId,
            'RowIndex': profitId,
            'type': 'আয়',
            'Type': 'আয়',
            'amount': profit,
            'Amount': profit,
            'note': 'কমিশন আয়: ${data['note'] ?? ''}',
            'Note': 'কমিশন আয়: ${data['note'] ?? ''}',
            'memberName': 'সমিতি',
            'MemberName': 'সমিতি',
            'status': 'সম্পন্ন',
            'Status': 'সম্পন্ন',
            'date': data['completionDate'],
            'Date': data['completionDate'],
            'createdBy': uid,
            'createdAt': FieldValue.serverTimestamp()
          },
        );

        await batch.commit();
      }

      return {'status': 'success'};
    }

    throw StateError('Unsupported Firestore POST action: $action');
  }

  static Future<Map<String, dynamic>> _installment(
    String action,
    Map<String, dynamic> data,
    String uid,
  ) async {
    const routes = {
      'installmentSaveContract': [
        'installment_contracts',
        'contractId'
      ],
      'installmentAddPayment': [
        'installment_payments',
        'paymentId'
      ],
      'installmentSaveExpense': [
        'installment_expenses',
        'expenseId'
      ],
      'installmentSaveProduct': [
        'installment_products',
        'productId'
      ],
    };

    const deletes = {
      'installmentDeleteContract': [
        'installment_contracts',
        'contractId'
      ],
      'installmentDeletePayment': [
        'installment_payments',
        'paymentId'
      ],
      'installmentDeleteExpense': [
        'installment_expenses',
        'expenseId'
      ],
      'installmentDeleteProduct': [
        'installment_products',
        'productId'
      ],
    };

    if (routes.containsKey(action)) {
      final route = routes[action]!;

      final record = Map<String, dynamic>.from(data)
        ..remove('token');

      record['updatedBy'] = uid;
      record['updatedAt'] = FieldValue.serverTimestamp();

      // কিস্তি চুক্তি: camelCase + PascalCase দুটোই রাখা — হোম/বিনিয়োগ একইভাবে পড়বে
      if (action == 'installmentSaveContract') {
        void both(String camel, String pascal, dynamic value) {
          if (value == null) return;
          final s = value is String ? value.trim() : value;
          if (s is String && s.isEmpty) return;
          record[camel] = s;
          record[pascal] = s;
        }

        both('memberName', 'MemberName', record['memberName'] ?? record['MemberName']);
        both('memberPhone', 'MemberPhone', record['memberPhone'] ?? record['MemberPhone']);
        both('productName', 'ProductName', record['productName'] ?? record['ProductName']);
        both('costPrice', 'CostPrice', record['costPrice'] ?? record['CostPrice']);
        both('salePrice', 'SalePrice', record['salePrice'] ?? record['SalePrice']);
        both('downPayment', 'DownPayment', record['downPayment'] ?? record['DownPayment']);
        both('startDate', 'StartDate', record['startDate'] ?? record['StartDate']);
        both('months', 'Months', record['months'] ?? record['Months']);
        both('address', 'Address', record['address'] ?? record['Address']);
        both('guarantorName', 'GuarantorName', record['guarantorName'] ?? record['GuarantorName']);
        both('guarantorPhone', 'GuarantorPhone', record['guarantorPhone'] ?? record['GuarantorPhone']);
        both('note', 'Note', record['note'] ?? record['Note']);
        both('memberType', 'MemberType', record['memberType'] ?? record['MemberType']);

        final st = (record['status'] ?? record['Status'] ?? '').toString().trim();
        if (st.isEmpty) {
          record['status'] = 'সক্রিয়';
          record['Status'] = 'সক্রিয়';
        } else {
          record['status'] = st;
          record['Status'] = st;
        }
      }

      if (action == 'installmentAddPayment') {
        void both(String camel, String pascal, dynamic value) {
          if (value == null) return;
          final s = value is String ? value.trim() : value;
          if (s is String && s.isEmpty) return;
          record[camel] = s;
          record[pascal] = s;
        }
        both('contractId', 'ContractID', record['contractId'] ?? record['ContractID']);
        both('amount', 'Amount', record['amount'] ?? record['Amount']);
        both('date', 'Date', record['date'] ?? record['Date']);
        both('note', 'Note', record['note'] ?? record['Note']);
      }

      final id = _id(record);
      if (id.isNotEmpty) {
        record['id'] = id;
        record['ID'] = id;
        if (action == 'installmentSaveContract') {
          record['contractId'] = id;
          record['ContractID'] = id;
        }
        if (action == 'installmentAddPayment') {
          record['paymentId'] = id;
          record['PaymentID'] = id;
        }
      }

      const legacyRoutes = {
        'installment_contracts':
            'legacy_installment_data_contracts',
        'installment_payments':
            'legacy_installment_data_payments',
        'installment_expenses':
            'legacy_installment_data_expenses',
        'installment_products':
            'legacy_installment_data_products'
      };

      final idFields = <String>[
        route[1],
        'ContractID',
        'PaymentID',
        'ProductID',
        'ExpenseID',
        'id',
        'ID'
      ];

      final existing = await _findRecord(
        route[0],
        idFields,
        id,
        legacyCollection: legacyRoutes[route[0]],
      );

      await (existing ?? _db.collection(route[0]).doc(id))
          .set(record, SetOptions(merge: true));

      return {'status': 'success'};
    }

    if (deletes.containsKey(action)) {
      final route = deletes[action]!;

      final id = (data[route[1]] ?? '').toString();

      if (id.isEmpty) {
        throw StateError('রেকর্ড ID পাওয়া যায়নি।');
      }

      const legacyRoutes = {
        'installment_contracts':
            'legacy_installment_data_contracts',
        'installment_payments':
            'legacy_installment_data_payments',
        'installment_expenses':
            'legacy_installment_data_expenses',
        'installment_products':
            'legacy_installment_data_products'
      };

      final idFields = <String>[
        route[1],
        'ContractID',
        'PaymentID',
        'ProductID',
        'ExpenseID',
        'id',
        'ID'
      ];

      var deleted = false;

      for (final collectionName in [
        route[0],
        legacyRoutes[route[0]]!
      ]) {
        final snapshot =
            await _db.collection(collectionName).limit(2000).get();

        for (final doc in snapshot.docs) {
          final matches = doc.id == id ||
              idFields.any(
                (field) => (doc.data()[field] ?? '').toString() == id,
              );

          if (matches) {
            await doc.reference.delete();
            deleted = true;
          }
        }
      }

      if (!deleted) {
        throw StateError(
          'এই কিস্তির রেকর্ড পাওয়া যায়নি। তালিকা রিফ্রেশ করে আবার চেষ্টা করুন।',
        );
      }

      return {'status': 'success'};
    }

    throw StateError('Unsupported Firestore action: $action');
  }
}