import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firestore_backend_service.dart';
import 'audit_log_service.dart';

class ApiService {
  static final Map<String, dynamic> _getCache = {};
  static final Map<String, Future<dynamic>> _pendingGets = {};
  static int _cacheGeneration = 0;
  static bool _forceLegacyBackend = false;

  static const String baseUrl =
      'https://script.google.com/macros/s/AKfycby8WDNL-Mvy34P04vw_zbkexLjE8OjqDIXVlP7HYS6Bq6R_v8SEqhLPx3sL0Q89YdvetQ/exec';

  static const String firebaseWorkerUrl =
      'https://biniyoguddokta-firebase-auth.realmirazx2.workers.dev/';

  static const Map<String, String> _postHeaders = {
    'Content-Type': 'text/plain;charset=utf-8',
  };

  static void clearCache() {
    _cacheGeneration++;
    _getCache.clear();
    _pendingGets.clear();
  }

  static Future<T> withLegacyBackend<T>(
    Future<T> Function() task,
  ) async {
    clearCache();
    _forceLegacyBackend = true;

    try {
      return await task();
    } finally {
      _forceLegacyBackend = false;
      clearCache();
    }
  }

  static Future<http.Response> _postAppsScript(
    Uri uri,
    Map<String, String> headers,
    String body,
  ) {
    return http.post(uri, headers: headers, body: body);
  }

  // ---------------- Authentication ----------------

  static String _normalizeRole(dynamic role, {dynamic isAdmin}) {
    final normalized = role?.toString().trim().toLowerCase() ?? '';

    if (normalized == 'admin' ||
        normalized == 'administrator' ||
        isAdmin == true ||
        isAdmin?.toString().toLowerCase() == 'true') {
      return 'Admin';
    }

    return 'Member';
  }

  static Future<Map<String, dynamic>> login({
    required String phone,
    required String pin,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(firebaseWorkerUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'action': 'login',
              'phone': phone.trim(),
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));

      Map<String, dynamic> decoded = {};

      try {
        final result = jsonDecode(response.body);
        if (result is Map) {
          decoded = Map<String, dynamic>.from(result);
        }
      } catch (_) {
        return {
          'status': 'error',
          'message': 'Authentication সার্ভারের উত্তর সঠিক নয়।',
        };
      }

      if (response.statusCode != 200 || decoded['success'] != true) {
        return {
          'status': 'error',
          'message': decoded['message']?.toString() ??
              'Authentication Server Error: ${response.statusCode}',
        };
      }

      final customToken = (
        decoded['customToken'] ??
        decoded['firebaseCustomToken'] ??
        decoded['token'] ??
        ''
      ).toString();

      if (customToken.isEmpty) {
        return {
          'status': 'error',
          'message': 'Firebase Authentication Token পাওয়া যায়নি।',
        };
      }

      final credential =
          await FirebaseAuth.instance.signInWithCustomToken(customToken);

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        return {
          'status': 'error',
          'message': 'Firebase Authentication সম্পন্ন হয়নি।',
        };
      }

      final userData = decoded['user'] is Map
          ? Map<String, dynamic>.from(decoded['user'] as Map)
          : <String, dynamic>{
              'uid': decoded['uid'] ?? firebaseUser.uid,
              'phone': decoded['phone'] ?? phone.trim(),
              'name': decoded['name'] ?? 'User',
              'role': decoded['role'] ?? 'member',
              'isAdmin': decoded['isAdmin'] ?? false,
            };

      final normalizedRole = _normalizeRole(
        userData['role'] ?? decoded['role'],
        isAdmin: userData['isAdmin'] ?? decoded['isAdmin'],
      );

      userData['role'] = normalizedRole;

      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool('isLoggedIn', true);

      await prefs.setString(
        'userPhone',
        (userData['phone'] ?? phone).toString().trim(),
      );

      await prefs.setString('userRole', normalizedRole);

      await prefs.setString(
        'userName',
        (userData['name'] ?? 'User').toString(),
      );

      await prefs.setString('firebaseUid', firebaseUser.uid);
      await prefs.remove('authToken');

      clearCache();

      return {
        ...decoded,
        'status': 'success',
        'success': true,
        'user': userData,
      };
    } on FirebaseAuthException catch (e) {
      return {
        'status': 'error',
        'message':
            'Firebase Authentication Error: ${e.message ?? e.code}',
      };
    } catch (e) {
      return {
        'status': 'error',
        'message': 'লগইন করা যায়নি: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> updatePin({
    required String phone,
    required String oldPin,
    required String newPin,
  }) async {
    try {
      if (!RegExp(r'^\d{4,12}$').hasMatch(oldPin.trim())) {
        return {
          'status': 'error',
          'message': 'পুরোনো PIN সঠিকভাবে লিখুন।',
        };
      }

      if (!RegExp(r'^\d{4,12}$').hasMatch(newPin.trim())) {
        return {
          'status': 'error',
          'message': 'নতুন PIN অবশ্যই ৪ থেকে ১২ সংখ্যার হতে হবে।',
        };
      }

      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        return {
          'status': 'error',
          'message': 'PIN পরিবর্তনের আগে লগইন করুন।',
        };
      }

      final idToken = await user.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        return {
          'status': 'error',
          'message': 'Firebase নিরাপত্তা Token পাওয়া যায়নি।',
        };
      }

      final response = await http
          .post(
            Uri.parse(firebaseWorkerUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'action': 'updatePin',
              'phone': phone.trim(),
              'oldPin': oldPin.trim(),
              'newPin': newPin.trim(),
              'idToken': idToken,
            }),
          )
          .timeout(const Duration(seconds: 30));

      Map<String, dynamic> decoded = {};

      try {
        final result = jsonDecode(response.body);
        if (result is Map) {
          decoded = Map<String, dynamic>.from(result);
        }
      } catch (_) {
        return {
          'status': 'error',
          'message': 'PIN সার্ভারের উত্তর সঠিক নয়।',
        };
      }

      if (response.statusCode != 200 || decoded['success'] != true) {
        return {
          'status': 'error',
          'message':
              decoded['message']?.toString() ?? 'PIN পরিবর্তন ব্যর্থ হয়েছে।',
        };
      }

      clearCache();

      await AuditLogService.record(
        action: 'updatePin',
        details: 'User PIN changed successfully',
      );

      return {
        ...decoded,
        'status': 'success',
      };
    } on FirebaseAuthException catch (e) {
      return {
        'status': 'error',
        'message':
            'Firebase Authentication Error: ${e.message ?? e.code}',
      };
    } catch (e) {
      return {
        'status': 'error',
        'message': 'PIN পরিবর্তন করা যায়নি: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> adminResetPin({
    required String phone,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        return {
          'status': 'error',
          'message': 'অ্যাডমিন সেশন পাওয়া যায়নি। আবার লগইন করুন।',
        };
      }

      final idToken = await user.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        return {
          'status': 'error',
          'message': 'Firebase নিরাপত্তা Token পাওয়া যায়নি।',
        };
      }

      final response = await http
          .post(
            Uri.parse(firebaseWorkerUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'action': 'adminResetPin',
              'targetPhone': phone.trim(),
              'idToken': idToken,
            }),
          )
          .timeout(const Duration(seconds: 30));

      Map<String, dynamic> decoded = {};

      try {
        final result = jsonDecode(response.body);
        if (result is Map) {
          decoded = Map<String, dynamic>.from(result);
        }
      } catch (_) {
        return {
          'status': 'error',
          'message': 'PIN Reset সার্ভারের উত্তর সঠিক নয়।',
        };
      }

      if (response.statusCode != 200 || decoded['success'] != true) {
        return {
          'status': 'error',
          'message': decoded['message']?.toString() ??
              'সদস্যের PIN Reset করা যায়নি।',
        };
      }

      clearCache();

      await AuditLogService.record(
        action: 'adminResetPin',
        details: 'Admin reset member PIN: ${phone.trim()}',
      );

      return {
        ...decoded,
        'status': 'success',
        'phone': decoded['phone']?.toString() ?? phone.trim(),
        'defaultPin': decoded['defaultPin']?.toString() ?? '1234',
      };
    } on FirebaseAuthException catch (e) {
      return {
        'status': 'error',
        'message':
            'Firebase Authentication Error: ${e.message ?? e.code}',
      };
    } catch (e) {
      return {
        'status': 'error',
        'message': 'PIN Reset করা যায়নি: $e',
      };
    }
  }

  static Future<void> logout() async {
    await FirebaseAuth.instance.signOut();

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('authToken');
    await prefs.remove('isLoggedIn');
    await prefs.remove('userPhone');
    await prefs.remove('userRole');
    await prefs.remove('userName');
    await prefs.remove('firebaseUid');

    clearCache();
  }

  static Future<String?> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('authToken');
  }

  // ---------------- GET Requests ----------------

  static Future<dynamic> _getData(String action) async {
    if (_getCache.containsKey(action)) {
      return _getCache[action];
    }

    final pending = _pendingGets[action];
    if (pending != null) return pending;

    final generation = _cacheGeneration;
    final request = _fetchData(action);

    _pendingGets[action] = request;

    try {
      final result = await request;

      if (generation == _cacheGeneration &&
          !(result is Map && result['status'] == 'error')) {
        _getCache[action] = result;
      }

      return result;
    } finally {
      if (identical(_pendingGets[action], request)) {
        _pendingGets.remove(action);
      }
    }
  }

  static Future<dynamic> _fetchData(String action) async {
    if (!_forceLegacyBackend) {
      if (!FirestoreBackendService.isReady) {
        return {
          'status': 'error',
          'message': 'Firebase লগইন সেশন পাওয়া যায়নি। আবার লগইন করুন।',
        };
      }

      try {
        return await FirestoreBackendService.get(action);
      } catch (e) {
        return {
          'status': 'error',
          'message': 'Firestore read failed: $e',
        };
      }
    }

    try {
      final token = await _token();

      if (token == null || token.isEmpty) {
        return {
          'status': 'error',
          'message': 'Legacy Migration-এর জন্য Apps Script token নেই।',
        };
      }

      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {
          'action': action,
          'token': token,
        },
      );

      final response = await http.get(uri);

      if (response.body.contains('<!DOCTYPE html>') ||
          response.body.contains('<html>')) {
        return {
          'status': 'error',
          'message': 'Apps Script access/deployment সমস্যা।',
        };
      }

      if (response.statusCode != 200) {
        return {
          'status': 'error',
          'message': 'Server Error: ${response.statusCode}',
        };
      }

      final decoded = jsonDecode(response.body);

      if (decoded is Map && decoded['status'] == 'error') {
        return {
          'status': 'error',
          'message': decoded['message'] ?? 'Request rejected',
        };
      }

      return decoded;
    } catch (e) {
      return {
        'status': 'error',
        'message': 'Legacy API Issue: $e',
      };
    }
  }

  // ---------------- POST Requests ----------------

  static Future<Map<String, dynamic>> _postData(
    String action,
    Map<String, dynamic> body,
  ) async {
    if (action == 'updatePin') {
      return updatePin(
        phone: (body['phone'] ?? '').toString(),
        oldPin: (body['oldPin'] ?? '').toString(),
        newPin: (body['newPin'] ?? '').toString(),
      );
    }

    if (!_forceLegacyBackend) {
      if (!FirestoreBackendService.isReady) {
        return {
          'status': 'error',
          'message': 'Firebase লগইন সেশন পাওয়া যায়নি।',
        };
      }

      try {
        final result = await FirestoreBackendService.post(action, body);

        if (result['status'] == 'success') {
          clearCache();

          await AuditLogService.record(
            action: action,
            details: 'Firestore operation completed',
          );
        } else {
          await AuditLogService.record(
            action: action,
            details: result['message']?.toString() ??
                'Firestore operation failed',
            status: 'error',
          );
        }

        return result;
      } catch (e) {
        await AuditLogService.record(
          action: action,
          details: 'Firestore error: $e',
          status: 'error',
        );

        return {
          'status': 'error',
          'message': 'Firestore operation failed: $e',
        };
      }
    }

    try {
      final token = await _token();

      if (token == null || token.isEmpty) {
        return {
          'status': 'error',
          'message': 'Legacy Migration-এর জন্য Apps Script token নেই।',
        };
      }

      final payload = Map<String, dynamic>.from(body)..['token'] = token;

      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {'action': action},
      );

      final response = await _postAppsScript(
        uri,
        _postHeaders,
        jsonEncode(payload),
      );

      if (response.body.contains('<!DOCTYPE html>') ||
          response.body.contains('<html>')) {
        return {
          'status': 'error',
          'message': 'Apps Script access/deployment সমস্যা।',
        };
      }

      if (response.statusCode != 200) {
        return {
          'status': 'error',
          'message': 'Server Error: ${response.statusCode}',
        };
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        return {
          'status': 'error',
          'message': 'সার্ভারের উত্তর সঠিক নয়।',
        };
      }

      final result = Map<String, dynamic>.from(decoded);

      if (result['status'] == 'success') {
        clearCache();
      }

      return result;
    } catch (e) {
      return {
        'status': 'error',
        'message': 'Legacy API Issue: $e',
      };
    }
  }

  // ---------------- Members ----------------

  static Future<dynamic> getAllMembers() => _getData('getAllMembers');

  static Future<Map<String, dynamic>> addMember({
    required String name,
    required String phone,
    required String email,
    required String pin,
    required String role,
    required String designation,
  }) =>
      _postData('addMember', {
        'name': name,
        'phone': phone,
        'email': email,
        'pin': pin,
        'role': role,
        'designation': designation,
      });

  static Future<Map<String, dynamic>> updateRole({
    required String phone,
    required String newRole,
  }) =>
      _postData('updateRole', {
        'phone': phone,
        'newRole': newRole,
      });

  static Future<Map<String, dynamic>> updateDesignation({
    required String phone,
    required String designation,
  }) =>
      _postData('updateDesignation', {
        'phone': phone,
        'designation': designation,
      });

  static Future<Map<String, dynamic>> updateOrder({
    required String phone,
    required int order,
  }) =>
      _postData('updateOrder', {
        'phone': phone,
        'order': order.toString(),
      });

  static Future<Map<String, dynamic>> deleteMember({required String phone}) =>
      _postData('deleteMember', {'phone': phone});

  static Future<Map<String, dynamic>> updateProfilePic({
    required String phone,
    required String base64,
  }) =>
      _postData('updateProfilePic', {
        'phone': phone,
        'base64': base64,
      });

  static Future<Map<String, dynamic>> updateMemberProfile({
    required String phone,
    required String whatsappLink,
    required String messengerLink,
    String facebookLink = '',
    String googleLink = '',
    String telegramLink = '',
    String base64 = '',
    String actorRole = '',
    Map<String, dynamic>? profileFields,
  }) =>
      _postData('updateMemberProfile', {
        'phone': phone,
        'whatsappLink': whatsappLink,
        'messengerLink': messengerLink,
        'facebookLink': facebookLink,
        'googleLink': telegramLink.isNotEmpty ? telegramLink : googleLink,
        'telegramLink': telegramLink.isNotEmpty ? telegramLink : googleLink,
        'base64': base64,
        'actorRole': actorRole,
        if (profileFields != null) 'profileFields': profileFields,
      });

  // ---------------- Transactions ----------------

  static Future<dynamic> getTransactions() => _getData('getTransactions');

  static Future<Map<String, dynamic>> addTransaction({
    required String type,
    required String amount,
    required String note,
    required String memberName,
    required String status,
    required String date,
    required String paymentMethod,
  }) =>
      _postData('addTransaction', {
        'type': type,
        'amount': amount,
        'note': note,
        'memberName': memberName,
        'status': status,
        'date': date,
        'paymentMethod': paymentMethod,
      });

  static Future<Map<String, dynamic>> updateTransactionStatus({
    required String rowIndex,
    required String status,
  }) =>
      _postData('updateTransactionStatus', {
        'rowIndex': rowIndex,
        'status': status,
      });

  static Future<Map<String, dynamic>> updateTransaction({
    required String rowIndex,
    required String type,
    required String amount,
    required String note,
    required String memberName,
    required String date,
  }) => _postData('updateTransaction', {
        'rowIndex': rowIndex,
        'type': type,
        'amount': amount,
        'note': note,
        'memberName': memberName,
        'date': date,
      });

  static Future<Map<String, dynamic>> deleteTransaction({required String rowIndex}) =>
      _postData('deleteTransaction', {'rowIndex': rowIndex});

  static Future<Map<String, dynamic>> generateAutoDue() =>
      _postData('generateAutoDue', {});

  // ---------------- Investments ----------------

  static Future<dynamic> getInvestments() => _getData('getInvestments');

  static Future<Map<String, dynamic>> addInvestment({
    required String sector,
    required String projectName,
    required String investAmount,
    required String startDate,
    required String endDate,
    required String profitAmount,
  }) =>
      _postData('addInvestment', {
        'sector': sector,
        'projectName': projectName,
        'investAmount': investAmount,
        'startDate': startDate,
        'endDate': endDate,
        'profitAmount': profitAmount,
      });

  static Future<Map<String, dynamic>> completeInvestment({
    required String rowIndex,
    required String profitAmount,
    required String completionDate,
    required String note,
  }) =>
      _postData('completeInvestment', {
        'rowIndex': rowIndex,
        'profitAmount': profitAmount,
        'completionDate': completionDate,
        'note': note,
      });

  static Future<Map<String, dynamic>> deleteInvestment({
    required String rowIndex,
  }) =>
      _postData('deleteInvestment', {
        'rowIndex': rowIndex,
      });

  // এডিট: প্রজেক্টের নাম, খাত, বিনিয়োগ ও সম্ভাব্য লাভ আপডেট
  static Future<Map<String, dynamic>> updateInvestment({
    required String rowIndex,
    required String projectName,
    required String sector,
    required double investAmount,
    required double profitAmount,
  }) =>
      _postData('updateInvestment', {
        'rowIndex': rowIndex,
        'ProjectName': projectName,
        'Sector': sector,
        'InvestAmount': investAmount,
        'ProfitAmount': profitAmount,
      });

  // ---------------- Installment Module ----------------

  static Future<dynamic> getInstallmentData() =>
      _getData('getInstallmentData');

  static Future<Map<String, dynamic>> saveInstallmentContract(
    Map<String, dynamic> data,
  ) =>
      _postData('installmentSaveContract', data);

  static Future<Map<String, dynamic>> deleteInstallmentContract({
    required String contractId,
    required String actorPhone,
  }) =>
      _postData('installmentDeleteContract', {
        'contractId': contractId,
        'actorPhone': actorPhone,
      });

  static Future<Map<String, dynamic>> addInstallmentPayment(
    Map<String, dynamic> data,
  ) =>
      _postData('installmentAddPayment', data);

  static Future<Map<String, dynamic>> deleteInstallmentPayment({
    required String paymentId,
    required String actorPhone,
  }) =>
      _postData('installmentDeletePayment', {
        'paymentId': paymentId,
        'actorPhone': actorPhone,
      });

  static Future<Map<String, dynamic>> saveInstallmentExpense(
    Map<String, dynamic> data,
  ) =>
      _postData('installmentSaveExpense', data);

  static Future<Map<String, dynamic>> deleteInstallmentExpense({
    required String expenseId,
    required String actorPhone,
  }) =>
      _postData('installmentDeleteExpense', {
        'expenseId': expenseId,
        'actorPhone': actorPhone,
      });

  static Future<Map<String, dynamic>> saveInstallmentProduct(
    Map<String, dynamic> data,
  ) =>
      _postData('installmentSaveProduct', data);

  static Future<Map<String, dynamic>> deleteInstallmentProduct({
    required String productId,
    required String actorPhone,
  }) =>
      _postData('installmentDeleteProduct', {
        'productId': productId,
        'actorPhone': actorPhone,
      });

  // কিস্তি চুক্তি এডিট (একই ContractID দিয়ে সেভ/আপডেট)
  static Future<Map<String, dynamic>> updateContract({
    required String contractId,
    required String productName,
    required String memberName,
    required double costPrice,
    required double salePrice,
  }) =>
      saveInstallmentContract({
        'ContractID': contractId,
        'ProductName': productName,
        'MemberName': memberName,
        'CostPrice': costPrice,
        'SalePrice': salePrice,
        'isUpdate': true,
      });

  // কিস্তি চুক্তি ডিলেট (বর্তমান ইউজারের ফোন সহ)
  static Future<Map<String, dynamic>> deleteContract({
    required String contractId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final actorPhone = prefs.getString('userPhone') ?? '';
    return deleteInstallmentContract(
      contractId: contractId,
      actorPhone: actorPhone,
    );
  }

  // ---------------- Meetings & Constitution ----------------

  static Future<dynamic> getMeetings() => _getData('getMeetings');

  static Future<Map<String, dynamic>> addMeeting({
    required String date,
    required String title,
    required String description,
  }) =>
      _postData('addMeeting', {
        'date': date,
        'title': title,
        'description': description,
      });

  static Future<dynamic> getConstitution() => _getData('getConstitution');

  static Future<Map<String, dynamic>> addConstitution({
    required String title,
    required String content,
  }) =>
      _postData('addConstitution', {
        'title': title,
        'content': content,
      });

  static Future<dynamic> getLateFees() => _getData('getLateFees');
  static Future<Map<String, dynamic>> addLateFee(Map<String, dynamic> data) =>
      _postData('addLateFee', data);
  static Future<Map<String, dynamic>> updateLateFee(Map<String, dynamic> data) =>
      _postData('updateLateFee', data);
  static Future<Map<String, dynamic>> deleteLateFee(String id) =>
      _postData('deleteLateFee', {'id': id});
  static Future<dynamic> getSmsCharges() => _getData('getSmsCharges');
  static Future<Map<String, dynamic>> saveSmsCharge(Map<String, dynamic> data) =>
      _postData('saveSmsCharge', data);
  static Future<Map<String, dynamic>> deleteSmsCharge(String id) =>
      _postData('deleteSmsCharge', {'id': id});
}