import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firestore service for Qard Hasan.
/// Collections: qard_hasan_loans, qard_hasan_payments, transactions.
class QardHasanService {
  QardHasanService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _loans = 'qard_hasan_loans';
  static const String _payments = 'qard_hasan_payments';
  static const String _transactions = 'transactions';

  static String _currentUid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Firebase লগইন পাওয়া যায়নি।');
    return uid;
  }

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(
          (value ?? '0').toString().replaceAll(',', '').trim(),
        ) ??
        0;
  }

  static String _clean(dynamic value) => (value ?? '').toString().trim();

  /// Admin privilege is verified from Firebase custom claims, not UI role alone.
  static Future<bool> isCurrentUserAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final token = await user.getIdTokenResult(true);
    final role = _clean(token.claims?['role']).toLowerCase();
    return role == 'admin' || role == 'administrator' ||
        token.claims?['isAdmin'] == true;
  }

  static Future<void> _requireAdmin() async {
    _currentUid();
    if (!await isCurrentUserAdmin()) {
      throw StateError('এই কাজটি শুধু অ্যাডমিন করতে পারবেন।');
    }
  }

  /// Returns only real, active members from the app's Firestore members data.
  static Future<List<Map<String, dynamic>>> getMembers() async {
    _currentUid();
    final snapshot = await _db.collection('members').limit(2000).get();
    final members = <Map<String, dynamic>>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final name = _clean(data['Name'] ?? data['name']);
      final phone = _clean(data['Phone'] ?? data['phone']);
      final status = _clean(data['Status'] ?? data['status'] ?? 'Active')
          .toLowerCase();
      final inactive = <String>{
        'inactive', 'নিষ্ক্রিয়', 'নিষ্ক্রিয়', 'deleted', 'বাতিল', 'দ্বিতীয়ক'
      }.contains(status);
      if (name.isEmpty || phone.isEmpty || inactive) continue;
      members.add({
        ...data,
        'id': doc.id,
        'name': name,
        'phone': phone,
        'memberStatus': status,
      });
    }

    members.sort((a, b) =>
        _clean(a['name']).toLowerCase().compareTo(_clean(b['name']).toLowerCase()));
    return members;
  }

  static Future<Map<String, dynamic>> getDashboard() async {
    _currentUid();
    final results = await Future.wait([
      _db.collection(_loans).limit(2000).get(),
      _db.collection(_payments).limit(5000).get(),
    ]);

    final loans = results[0].docs
        .map((doc) => <String, dynamic>{...doc.data(), 'id': doc.id})
        .toList();
    final payments = results[1].docs
        .map((doc) => <String, dynamic>{...doc.data(), 'id': doc.id})
        .toList();

    final pending = loans.where((e) => e['status'] == 'pending').toList();
    final active = loans.where((e) => e['status'] == 'active').toList();
    final completed = loans.where((e) => e['status'] == 'completed').toList();
    final disbursed = loans
        .where((e) => e['status'] == 'active' || e['status'] == 'completed')
        .fold<double>(0, (sum, e) => sum + _number(e['amount']));
    final recovered = payments.fold<double>(
      0,
      (sum, e) => sum + _number(e['amount']),
    );
    final outstanding = active.fold<double>(
      0,
      (sum, e) => sum + _number(e['outstandingAmount'] ??
          (_number(e['amount']) - _number(e['paidAmount']))),
    );

    loans.sort((a, b) => _dateSort(b).compareTo(_dateSort(a)));
    payments.sort((a, b) => _dateSort(b).compareTo(_dateSort(a)));

    return {
      'loans': loans,
      'payments': payments,
      'pendingLoans': pending,
      'activeLoans': active,
      'completedLoans': completed,
      'pendingCount': pending.length,
      'activeCount': active.length,
      'completedCount': completed.length,
      'disbursed': disbursed,
      'recovered': recovered,
      'outstanding': outstanding,
    };
  }

  static String _dateSort(Map<String, dynamic> data) {
    final text = _clean(data['createdAtText']);
    if (text.isNotEmpty) return text;
    final timestamp = data['createdAt'];
    if (timestamp is Timestamp) return timestamp.toDate().toIso8601String();
    return '';
  }

  /// Applications are submitted by an administrator on behalf of a real member.
  static Future<void> submitApplication({
    required Map<String, dynamic> member,
    required double amount,
    required String purpose,
    required int months,
  }) async {
    await _requireAdmin();
    final memberId = _clean(member['id']);
    if (memberId.isEmpty || amount <= 0 || months < 1 || purpose.trim().isEmpty) {
      throw ArgumentError('আবেদনের তথ্য সঠিক নয়।');
    }

    // Re-check the member against Firestore; do not trust a client-supplied map.
    final memberSnapshot = await _db.collection('members').doc(memberId).get();
    if (!memberSnapshot.exists) throw StateError('নির্বাচিত সদস্য পাওয়া যায়নি।');
    final memberData = memberSnapshot.data()!;
    final name = _clean(memberData['Name'] ?? memberData['name']);
    final phone = _clean(memberData['Phone'] ?? memberData['phone']);
    if (name.isEmpty || phone.isEmpty) {
      throw StateError('সদস্যের নাম বা ফোন নম্বর পাওয়া যায়নি।');
    }

    final uid = _currentUid();
    final ref = _db.collection(_loans).doc();
    final now = DateTime.now();
    await ref.set({
      'id': ref.id,
      'memberId': memberId,
      'memberName': name,
      'memberPhone': phone,
      'amount': amount,
      'paidAmount': 0.0,
      'outstandingAmount': amount,
      'purpose': purpose.trim(),
      'months': months,
      'status': 'pending',
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'createdAtText': now.toIso8601String(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Approving and disbursing is one atomic operation. The expense transaction
  /// is written once with a deterministic ID so dashboard assets decrease once.
  static Future<void> approveAndDisburse(Map<String, dynamic> loan) async {
    await _requireAdmin();
    final uid = _currentUid();
    final id = _clean(loan['id']);
    if (id.isEmpty) throw StateError('ঋণের ID পাওয়া যায়নি।');

    final loanRef = _db.collection(_loans).doc(id);
    final financeRef = _db.collection(_transactions).doc('qard_disburse_$id');

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(loanRef);
      if (!snapshot.exists) throw StateError('আবেদনটি পাওয়া যায়নি।');
      final data = snapshot.data()!;
      if (data['status'] != 'pending') {
        throw StateError('শুধু অপেক্ষমাণ আবেদন বিতরণ করা যাবে।');
      }
      final amount = _number(data['amount']);
      if (amount <= 0) throw StateError('ঋণের পরিমাণ সঠিক নয়।');
      final now = DateTime.now().toIso8601String();

      transaction.update(loanRef, {
        'status': 'active',
        'approvedBy': uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'disbursedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(financeRef, {
        'id': financeRef.id,
        'rowIndex': financeRef.id,
        'RowIndex': financeRef.id,
        'type': 'খরচ',
        'Type': 'খরচ',
        'amount': amount,
        'Amount': amount,
        'note': 'কর্জে হাসানা বিতরণ • ${_clean(data['memberName'])}',
        'Note': 'কর্জে হাসানা বিতরণ • ${_clean(data['memberName'])}',
        'memberName': data['memberName'],
        'MemberName': data['memberName'],
        'memberPhone': data['memberPhone'],
        'MemberPhone': data['memberPhone'],
        'status': 'Paid',
        'Status': 'Paid',
        'date': now,
        'Date': now,
        'category': 'qard_hasan_disbursement',
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static Future<void> rejectApplication({
    required String loanId,
    String reason = '',
  }) async {
    await _requireAdmin();
    final id = loanId.trim();
    if (id.isEmpty) throw ArgumentError('আবেদনের ID পাওয়া যায়নি।');
    final ref = _db.collection(_loans).doc(id);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StateError('আবেদনটি পাওয়া যায়নি।');
      if (snapshot.data()?['status'] != 'pending') {
        throw StateError('শুধু অপেক্ষমাণ আবেদন বাতিল করা যাবে।');
      }
      transaction.update(ref, {
        'status': 'rejected',
        'rejectionReason': reason.trim(),
        'rejectedBy': _currentUid(),
        'rejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Collects principal only. Each collection creates an income transaction,
  /// increasing the app's total-assets calculation once.
  static Future<void> collectPayment({
    required Map<String, dynamic> loan,
    required double amount,
    String note = '',
  }) async {
    await _requireAdmin();
    final uid = _currentUid();
    final id = _clean(loan['id']);
    if (id.isEmpty || amount <= 0) {
      throw ArgumentError('পরিশোধের তথ্য সঠিক নয়।');
    }

    final loanRef = _db.collection(_loans).doc(id);
    final paymentRef = _db.collection(_payments).doc();
    final financeRef = _db
        .collection(_transactions)
        .doc('qard_payment_${paymentRef.id}');

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(loanRef);
      if (!snapshot.exists) throw StateError('ঋণের তথ্য পাওয়া যায়নি।');
      final data = snapshot.data()!;
      if (data['status'] != 'active') {
        throw StateError('শুধু চলমান ঋণের কিস্তি নেওয়া যাবে।');
      }
      final principal = _number(data['amount']);
      final paid = _number(data['paidAmount']);
      final due = principal - paid;
      if (amount > due + 0.000001) {
        throw StateError('পরিশোধের পরিমাণ বকেয়ার চেয়ে বেশি।');
      }
      final newPaid = paid + amount;
      final completed = newPaid >= principal - 0.000001;
      final now = DateTime.now().toIso8601String();

      transaction.update(loanRef, {
        'paidAmount': newPaid,
        'outstandingAmount': (principal - newPaid).clamp(0, double.infinity),
        'status': completed ? 'completed' : 'active',
        'completedAt': completed ? FieldValue.serverTimestamp() : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(paymentRef, {
        'id': paymentRef.id,
        'loanId': id,
        'memberId': data['memberId'],
        'memberName': data['memberName'],
        'memberPhone': data['memberPhone'],
        'amount': amount,
        'note': note.trim(),
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'createdAtText': now,
      });
      transaction.set(financeRef, {
        'id': financeRef.id,
        'rowIndex': financeRef.id,
        'RowIndex': financeRef.id,
        'type': 'আয়',
        'Type': 'আয়',
        'amount': amount,
        'Amount': amount,
        'note': 'কর্জে হাসানা কিস্তি আদায় • ${_clean(data['memberName'])}',
        'Note': 'কর্জে হাসানা কিস্তি আদায় • ${_clean(data['memberName'])}',
        'memberName': data['memberName'],
        'MemberName': data['memberName'],
        'memberPhone': data['memberPhone'],
        'MemberPhone': data['memberPhone'],
        'status': 'Paid',
        'Status': 'Paid',
        'date': now,
        'Date': now,
        'category': 'qard_hasan_repayment',
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
