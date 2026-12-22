import 'dart:convert';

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
  List<dynamic> bankTransactions = [];
  List<dynamic> bankOnlyTransactions = [];
  List<dynamic> mfsOnlyTransactions = [];

  bool showAllTransactions = false;

  // আপলোড করা লোগোর ছবি (নাম -> base64 ডেটা)।
  // আগে এটি ডিভাইসের একটি ফোল্ডারে ফাইল আকারে সেভ হতো (path_provider দিয়ে),
  // কিন্তু ওয়েব ভার্সনে (biniyoguddokta.github.io) path_provider/dart:io এর কোনো
  // ইমপ্লিমেন্টেশন নেই বলে "MissingPluginException" এরর দিত এবং লোগো আপলোড
  // হতো না। তাই এখন ছবিটি সরাসরি base64 টেক্সট হিসেবে SharedPreferences-এ
  // সেভ হয় — এটি ওয়েব, অ্যান্ড্রয়েড, আইওএস সব জায়গাতেই নির্ভরযোগ্যভাবে কাজ করে।
  final Map<String, String> _logoData = {};
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadLogos();
    _fetchData();
  }

  // ---------------- লোগো ----------------

  Future<void> _loadLogos() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, String> loaded = {};
    for (final key in prefs.getKeys()) {
      if (key.startsWith('logo_')) {
        final data = prefs.getString(key);
        if (data == null || data.isEmpty) continue;
        try {
          // পুরনো ভার্সনে এখানে ফাইল পাথ সেভ থাকত, base64 নয় — সেরকম অচেনা
          // (decode করা যায় না এমন) ডেটা পেলে বাদ দেওয়া হচ্ছে।
          base64Decode(data);
          loaded[key.substring(5)] = data;
        } catch (_) {
          await prefs.remove(key);
        }
      }
    }
    if (mounted) setState(() => _logoData..clear()..addAll(loaded));
  }

  Future<void> _pickLogo(String name) async {
    try {
      final XFile? img = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 85,
      );
      if (img == null) return;

      // আগে এখানে path_provider দিয়ে ডিভাইসের ফোল্ডারে ছবিটি ফাইল আকারে
      // সেভ করা হতো। কিন্তু ওয়েব ভার্সনে path_provider-এর কোনো
      // ইমপ্লিমেন্টেশন না থাকায় "MissingPluginException" এরর দিয়ে ব্যর্থ হতো।
      // তাই এখন ছবির বাইট সরাসরি base64 টেক্সটে রূপান্তর করে SharedPreferences-এ
      // সেভ করা হচ্ছে — এতে কোনো ফাইল সিস্টেম/প্লাগইনের দরকার পড়ে না, এবং এটি
      // ওয়েব, অ্যান্ড্রয়েড, আইওএস — সব প্ল্যাটফর্মেই নির্ভরযোগ্যভাবে কাজ করে।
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

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logo_$name', encoded);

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
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('logo_$name');
    if (mounted) setState(() => _logoData.remove(name));
  }

  void _showLogoOptions(String name) {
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
      List<dynamic> tempTx = [];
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
            tempTx.add(tx);
            tempBankTx.add(tx);
          } else if (paymentMethod == 'MFS ACCOUNT') {
            tempMFS += amount;
            tempTx.add(tx);
            tempMFSTx.add(tx);
          }
        }
      }

      setState(() {
        totalBank = tempBank;
        totalMFS = tempMFS;
        bankTransactions = tempTx.reversed.toList();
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

    final List<dynamic> visibleTransactions =
        showAllTransactions ? bankTransactions : bankTransactions.take(3).toList();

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
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.85,
                    children: [
                      _buildProviderTile("বিকাশ", "ব", const Color(0xFFE0115F), totalMFS, isDark,
                          onTap: () => _openMFSDetail("বিকাশ", const Color(0xFFE0115F))),
                      _buildProviderTile("নগদ", "ন", const Color(0xFFEA7E23), totalMFS, isDark,
                          onTap: () => _openMFSDetail("নগদ", const Color(0xFFEA7E23))),
                      _buildProviderTile("রকেট", "র", const Color(0xFF7B3FA0), totalMFS, isDark,
                          onTap: () => _openMFSDetail("রকেট", const Color(0xFF7B3FA0))),
                      _buildProviderTile("উপায়", "উ", const Color(0xFF0C8457), totalMFS, isDark,
                          onTap: () => _openMFSDetail("উপায়", const Color(0xFF0C8457))),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle("ব্যাংক একাউন্ট", isDark),
                  const SizedBox(height: 4),
                  Text(
                    "লোগো বদলাতে ক্যামেরা আইকনে বা লোগোতে চেপে ধরে রাখুন",
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[500] : Colors.grey[600]),
                  ),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.95,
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
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSectionTitle("সাম্প্রতিক লেনদেন", isDark),
                      if (bankTransactions.length > 3)
                        TextButton(
                          onPressed: () {
                            setState(() => showAllTransactions = !showAllTransactions);
                          },
                          child: Text(showAllTransactions ? "কম দেখুন" : "সব দেখুন"),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  if (bankTransactions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(child: Text("কোনো লেনদেন পাওয়া যায়নি!")),
                    )
                  else
                    ...visibleTransactions.map((tx) => Card(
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
                        )),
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
  Widget _buildLogo(String name, String initial, Color color) {
    final data = _logoData[name];
    if (data != null && data.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Image.memory(base64Decode(data),
              width: 40, height: 40, fit: BoxFit.cover),
        );
      } catch (_) {
        // নষ্ট/অচেনা ডেটা হলে নিচের initial badge দেখানো হবে
      }
    }
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
      alignment: Alignment.center,
      child: Text(initial,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
    );
  }

  Widget _buildProviderTile(
      String name, String initial, Color color, double balance, bool isDark,
      {required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: () => _showLogoOptions(name),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLogo(name, initial, color),
                const SizedBox(height: 6),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87),
                ),
                const SizedBox(height: 2),
                Text("৳ ${balance.toStringAsFixed(0)}",
                    style: TextStyle(
                        fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600])),
              ],
            ),
          ),
          // লোগো আপলোডের ছোট ক্যামেরা বাটন
          Positioned(
            top: 2,
            right: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showLogoOptions(name),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.camera_alt, size: 14, color: isDark ? Colors.grey[400] : Colors.grey[500]),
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
