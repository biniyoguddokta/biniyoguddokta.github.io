import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';

class BankScreen extends StatefulWidget {
  // হোম পেজের "অবশিষ্ট জমা" (cashInHand) থেকে পাঠানো অ্যামাউন্ট। এটি দিলে
  // উপরের "ব্যাংক একাউন্ট" কার্ডে এবং "ডাচ-বাংলা ব্যাংক" অ্যাকাউন্টে ঠিক
  // সেই একই অ্যামাউন্টটা দেখানো হবে — অর্থাৎ হোম পেজ আর ব্যাংক পেজের এই
  // নির্দিষ্ট জায়গাগুলোর টোটাল সবসময় একই থাকবে। অন্য কোথাও (MFS বা অন্য
  // ব্যাংকে) এটা প্রভাব ফেলবে না।
  final double? remainingDeposit;

  const BankScreen({super.key, this.remainingDeposit});

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  // শুধু এই ব্যাংকেই জমার টাকা দেখাবে; বাকি ব্যাংকে ৳ ০ দেখাবে।
  static const String _dutchBangla = "ডাচ-বাংলা ব্যাংক";

  bool isLoading = true;
  double totalBank = 0.0;
  double totalMFS = 0.0;
  List<dynamic> bankOnlyTransactions = [];
  List<dynamic> mfsOnlyTransactions = [];

  bool _isAdmin = false;

  // আপলোড করা লোগোর ছবি (নাম -> base64 ডেটা)।
  // লোকাল ক্যাশ: SharedPreferences (অফলাইন/দ্রুত লোড)।
  // শেয়ারড সোর্স: Firestore `bank_logos` কালেকশন — অন্য ফোন/সদস্যও একই লোগো দেখতে পায়।
  final Map<String, String> _logoData = {};
  final ImagePicker _picker = ImagePicker();

  static final CollectionReference<Map<String, dynamic>> _logosCol =
      FirebaseFirestore.instance.collection('bank_logos');

  /// Firestore ডক আইডি: বাংলা নাম থাকলেও নিরাপদ আইডি।
  String _logoDocId(String name) {
    // Firestore Unicode সাপোর্ট করে; স্পেস/স্ল্যাশ এড়াতে encode করি।
    return Uri.encodeComponent(name).replaceAll('%', '_');
  }

  @override
  void initState() {
    super.initState();
    _loadAdminStatus();
    _loadLogos();
    _fetchData();
  }

  // ---------------- অ্যাডমিন চেক ----------------

  Future<void> _loadAdminStatus() async {
    final admin = await _checkIsAdmin();
    if (mounted) setState(() => _isAdmin = admin);
  }

  Future<bool> _checkIsAdmin() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;

      final prefs = await SharedPreferences.getInstance();
      final rawPhone = (prefs.getString('userPhone') ?? '').toString();

      final normalizedPhone = rawPhone
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^0+'), '');

      if (normalizedPhone.isEmpty) return false;

      final db = FirebaseFirestore.instance;
      final roleDoc = await db
          .collection('admin_roles')
          .doc('somiti_$normalizedPhone')
          .get();

      final registryRole =
          (roleDoc.data()?['role'] ?? '').toString().trim().toLowerCase();

      if (registryRole == 'admin') return true;
      if (roleDoc.exists) return false;

      // Fallback: সদস্য কালেকশনে role দেখে নেওয়া
      final raw = rawPhone.trim();
      for (final collection in ['members', 'legacy_members']) {
        final snap = await db.collection(collection).limit(2000).get();
        for (final doc in snap.docs) {
          final data = doc.data();
          final storedPhone =
              (data['phone'] ?? data['Phone'] ?? '').toString().trim();
          if (storedPhone == raw) {
            final role = (data['role'] ?? data['Role'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
            return role == 'admin' || role == 'administrator';
          }
        }
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  // ---------------- লোগো ----------------

  Future<void> _loadLogos() async {
    final Map<String, String> loaded = {};

    // ১) লোকাল ক্যাশ (দ্রুত দেখানোর জন্য)
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        if (!key.startsWith('logo_')) continue;
        final data = prefs.getString(key);
        if (data == null || data.isEmpty) continue;
        try {
          base64Decode(data);
          loaded[key.substring(5)] = data;
        } catch (_) {
          await prefs.remove(key);
        }
      }
    } catch (_) {}

    if (mounted && loaded.isNotEmpty) {
      setState(() => _logoData..clear()..addAll(loaded));
    }

    // ২) Firestore থেকে শেয়ারড লোগো (অন্য ডিভাইস/সদস্যের আপলোড)
    try {
      final snap = await _logosCol.get();
      final prefs = await SharedPreferences.getInstance();
      for (final doc in snap.docs) {
        final data = doc.data();
        final name = (data['name'] ?? '').toString().trim();
        final b64 = (data['data'] ?? '').toString();
        if (name.isEmpty || b64.isEmpty) continue;
        try {
          base64Decode(b64);
        } catch (_) {
          continue;
        }
        loaded[name] = b64;
        // লোকাল ক্যাশও আপডেট — পরের বার দ্রুত লোড
        await prefs.setString('logo_$name', b64);
      }
    } catch (_) {
      // Firestore অফলাইন/অথ না থাকলে লোকাল ক্যাশ দিয়ে চলবে
    }

    if (mounted) setState(() => _logoData..clear()..addAll(loaded));
  }

  Future<void> _saveLogoEverywhere(String name, String encoded) async {
    // লোকাল
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logo_$name', encoded);
    } catch (_) {}

    // Firestore — সব ডিভাইস/সদস্য দেখতে পাবে
    try {
      await _logosCol.doc(_logoDocId(name)).set({
        'name': name,
        'data': encoded,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "লোগো এই ডিভাইসে সেভ হয়েছে, কিন্তু ক্লাউডে পাঠানো যায়নি: $e",
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _pickLogo(String name) async {
    if (!_isAdmin) return;

    try {
      final XFile? img = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 85,
      );
      if (img == null) return;

      final bytes = await img.readAsBytes();

      if (bytes.length > 2 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("ছবিটি অনেক বড়। দয়া করে ছোট আকারের একটি ছবি বেছে নিন।"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final encoded = base64Encode(bytes);
      await _saveLogoEverywhere(name, encoded);

      if (mounted) setState(() => _logoData[name] = encoded);
    } on PlatformException catch (e) {
      if (!mounted) return;
      final deniedPermission = e.code.toLowerCase().contains('permission') ||
          (e.message ?? '').toLowerCase().contains('permission');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deniedPermission
                ? "গ্যালারি থেকে ছবি নেওয়ার অনুমতি নেই। ফোনের Settings > Apps > বিনিয়োগ উদ্যোক্তা > Permissions থেকে ফটো/মিডিয়া অনুমতি চালু করুন।"
                : "লোগো আপলোড করা যায়নি: ${e.message ?? e.code}",
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("লোগো আপলোড করা যায়নি: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _removeLogo(String name) async {
    if (!_isAdmin) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('logo_$name');
    } catch (_) {}
    try {
      await _logosCol.doc(_logoDocId(name)).delete();
    } catch (_) {}
    if (mounted) setState(() => _logoData.remove(name));
  }

  void _showLogoOptions(String name) {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('শুধু অ্যাডমিন লোগো পরিবর্তন করতে পারবেন।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.upload),
              title: Text("$name এর লোগো আপলোড করুন"),
              onTap: () {
                Navigator.pop(ctx);
                _pickLogo(name);
              },
            ),
            if (_logoData.containsKey(name))
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text("লোগো মুছুন"),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeLogo(name);
                },
              ),
          ],
        ),
      ),
    );
  }

  // ---------------- ডাটা ----------------

  void _fetchData() async {
    setState(() => isLoading = true);
    var res = await ApiService.getTransactions();
    if (res is List) {
      double tempBank = 0.0;
      double tempMFS = 0.0;
      List<dynamic> tempBankTx = [];
      List<dynamic> tempMFSTx = [];

      for (var tx in res) {
        String type = tx['Type'].toString();
        String paymentMethod = tx['PaymentMethod']?.toString() ?? 'HAND CASH';
        double amount = double.tryParse(tx['Amount'].toString()) ?? 0.0;
        String status = tx['Status']?.toString() ?? 'Paid';

        if (status == 'Paid' && (type == 'জমা' || type == 'আয়')) {
          if (paymentMethod == 'BANK ACCOUNT') {
            tempBank += amount;
            tempBankTx.add(tx);
          } else if (paymentMethod == 'MFS ACCOUNT') {
            tempMFS += amount;
            tempMFSTx.add(tx);
          }
        }
      }

      setState(() {
        totalBank = tempBank;
        totalMFS = tempMFS;
        bankOnlyTransactions = tempBankTx.reversed.toList();
        mfsOnlyTransactions = tempMFSTx.reversed.toList();
        isLoading = false;
      });
    } else {
      setState(() => isLoading = false);
    }
  }

  // হোম পেজ থেকে "অবশিষ্ট জমা" (remainingDeposit) পাঠানো থাকলে সেটাই দেখানো
  // হবে — না থাকলে লেনদেন থেকে হিসাব করা totalBank দেখানো হবে। এই অ্যামাউন্টটা
  // শুধু উপরের "ব্যাংক একাউন্ট" কার্ডে এবং "ডাচ-বাংলা ব্যাংক" অ্যাকাউন্টে
  // দেখানো হয় — অন্য কোথাও (MFS বা অন্য কোনো ব্যাংকে) না।
  double get _displayedBankTotal => widget.remainingDeposit ?? totalBank;

  // কোন ব্যাংকের ব্যালেন্স কত — শুধু ডাচ-বাংলা পাবে, বাকিরা ০
  double _bankBalanceFor(String bankName) =>
      bankName == _dutchBangla ? _displayedBankTotal : 0.0;

  List<dynamic> _bankTransactionsFor(String bankName) =>
      bankName == _dutchBangla ? bankOnlyTransactions : <dynamic>[];

  void _openBankDetail(String logoName, Color color) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ProviderDetailScreen(
          title: logoName,
          color: color,
          balance: _bankBalanceFor(logoName),
          transactions: _bankTransactionsFor(logoName),
          logoBase64: _logoData[logoName],
        ),
      ),
    );
  }

  void _openMFSDetail(String logoName, Color color) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ProviderDetailScreen(
          title: logoName,
          color: color,
          balance: totalMFS,
          transactions: mfsOnlyTransactions,
          logoBase64: _logoData[logoName],
        ),
      ),
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text("ব্যাংক ও MFS হিসাব"),
        backgroundColor: const Color(0xFF142F52),
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchData)],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async => _fetchData(),
              child: ListView(
                padding: const EdgeInsets.all(15),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildBalanceCard(
                            "ব্যাংক একাউন্ট", _displayedBankTotal, Icons.account_balance, Colors.blue, isDark),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildBalanceCard(
                            "MFS একাউন্ট", totalMFS, Icons.phone_android, Colors.orange, isDark),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle("মোবাইল ব্যাংকিং (MFS)", isDark),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.68,
                    children: [
                      _buildProviderTile("বিকাশ", "ব", const Color(0xFFE0115F), totalMFS, isDark,
                          showName: false,
                          onTap: () => _openMFSDetail("বিকাশ", const Color(0xFFE0115F))),
                      _buildProviderTile("নগদ", "ন", const Color(0xFFEA7E23), totalMFS, isDark,
                          showName: false,
                          onTap: () => _openMFSDetail("নগদ", const Color(0xFFEA7E23))),
                      _buildProviderTile("রকেট", "র", const Color(0xFF7B3FA0), totalMFS, isDark,
                          showName: false,
                          onTap: () => _openMFSDetail("রকেট", const Color(0xFF7B3FA0))),
                      _buildProviderTile("উপায়", "উ", const Color(0xFF0C8457), totalMFS, isDark,
                          showName: false,
                          onTap: () => _openMFSDetail("উপায়", const Color(0xFF0C8457))),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle("ব্যাংক একাউন্ট", isDark),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.72,
                    children: [
                      _buildProviderTile(_dutchBangla, "ড", const Color(0xFF133C8B),
                          _bankBalanceFor(_dutchBangla), isDark,
                          onTap: () => _openBankDetail(_dutchBangla, const Color(0xFF133C8B))),
                      _buildProviderTile("ইসলামী ব্যাংক", "ই", const Color(0xFF0E8A4B),
                          _bankBalanceFor("ইসলামী ব্যাংক"), isDark,
                          onTap: () => _openBankDetail("ইসলামী ব্যাংক", const Color(0xFF0E8A4B))),
                      _buildProviderTile("সোনালী ব্যাংক", "স", const Color(0xFFB8860B),
                          _bankBalanceFor("সোনালী ব্যাংক"), isDark,
                          onTap: () => _openBankDetail("সোনালী ব্যাংক", const Color(0xFFB8860B))),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: isDark ? Colors.grey[300] : Colors.grey[800],
      ),
    );
  }

  Widget _buildBalanceCard(String title, double amount, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[800] : Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 5),
          Text("৳ ${amount.toStringAsFixed(0)}",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  // লোগো: আপলোড করা ছবি থাকলে ছবি, না থাকলে initial badge
  // সাইজ গ্রিড সেলের ভিতরে মাপসই — উপচে না পড়ে
  Widget _buildLogo(String name, String initial, Color color, {double size = 48}) {
    final data = _logoData[name];
    if (data != null && data.isNotEmpty) {
      try {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.22),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              base64Decode(data),
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (_) {}
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, color.withOpacity(0.78)],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.36,
        ),
      ),
    );
  }

  Widget _buildProviderTile(
      String name, String initial, Color color, double balance, bool isDark,
      {required VoidCallback onTap, bool showName = true}) {
    final isDutch = name == _dutchBangla;
    final amountColor = balance > 0
        ? color
        : (isDark ? Colors.grey[500]! : Colors.grey[500]!);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: _isAdmin ? () => _showLogoOptions(name) : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            height: double.infinity,
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: isDutch
                  ? Border.all(color: color.withOpacity(0.5), width: 1.5)
                  : Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.06)
                          : const Color(0xFFE8ECF2),
                    ),
              boxShadow: [
                BoxShadow(
                  color: isDutch
                      ? color.withOpacity(0.16)
                      : Colors.black.withOpacity(0.05),
                  blurRadius: isDutch ? 10 : 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLogo(name, initial, color,
                    size: showName ? (isDutch ? 52 : 46) : 46),
                const SizedBox(height: 8),
                if (showName) ...[
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      color: isDark ? Colors.white : const Color(0xFF1A2333),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                // অবশিষ্ট এমাউন্ট — রঙিন পিল, গ্রিডের ভিতরেই
                Flexible(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: showName ? 3 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: balance > 0
                          ? color.withOpacity(isDark ? 0.25 : 0.12)
                          : (isDark
                              ? Colors.white.withOpacity(0.06)
                              : const Color(0xFFF0F2F5)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      "৳ ${balance.toStringAsFixed(0)}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: showName ? (isDutch ? 12 : 11) : 14,
                        fontWeight: FontWeight.w800,
                        color: amountColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isAdmin)
            Positioned(
              top: 3,
              right: 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _showLogoOptions(name),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.black.withOpacity(0.4)
                        : Colors.white.withOpacity(0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.camera_alt,
                    size: 12,
                    color: isDark ? Colors.grey[300] : Colors.grey[600],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// নির্দিষ্ট ব্যাংক/MFS এর ব্যালেন্স ও লেনদেন দেখানোর পেজ
class _ProviderDetailScreen extends StatelessWidget {
  final String title;
  final Color color;
  final double balance;
  final List<dynamic> transactions;
  final String? logoBase64;

  const _ProviderDetailScreen({
    required this.title,
    required this.color,
    required this.balance,
    required this.transactions,
    this.logoBase64,
  });

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final hasLogo = logoBase64 != null && logoBase64!.isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(title),
        backgroundColor: color,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
              ),
              child: Column(
                children: [
                  if (hasLogo) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(base64Decode(logoBase64!),
                          width: 64, height: 64, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text("$title এর ব্যালেন্স",
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text("৳ ${balance.toStringAsFixed(0)}",
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 15),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text("লেনদেনের ইতিহাস",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.grey)),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: transactions.isEmpty
                ? const Center(child: Text("কোনো লেনদেন পাওয়া যায়নি!"))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    itemCount: transactions.length,
                    itemBuilder: (context, index) {
                      var tx = transactions[index];
                      return Card(
                        color: isDark ? Colors.grey[800] : Colors.white,
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(
                              backgroundColor: Colors.green,
                              child: Icon(Icons.money, color: Colors.white)),
                          title: Text("জমা: ৳ ${tx['Amount']}",
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                          subtitle: Text("${tx['MemberName']} | ${tx['PaymentMethod']}"),
                          trailing: Text(tx['Date'].toString().split(' ')[0],
                              style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}