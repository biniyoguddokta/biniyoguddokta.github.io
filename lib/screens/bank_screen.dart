import 'package:flutter/material.dart';
import '../services/api_service.dart';

class BankScreen extends StatefulWidget {
  const BankScreen({super.key});

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  bool isLoading = true;
  double totalBank = 0.0;
  double totalMFS = 0.0;
  List<dynamic> bankTransactions = [];

  // নোট: "জমা" পেজে PaymentMethod হিসেবে শুধু "BANK ACCOUNT" বা "MFS ACCOUNT"
  // বাছাই করা হয় — কোন নির্দিষ্ট ব্যাংক (ডাচ-বাংলা/ইসলামী/সোনালী) বা কোন নির্দিষ্ট
  // MFS (বিকাশ/নগদ/রকেট/উপায়) সেটা আলাদাভাবে সংরক্ষিত হয় না। তাই নিচের লোগোগুলো
  // শুধু চেনার সুবিধার্থে দেখানো হচ্ছে — একই ক্যাটাগরির সবগুলো লোগোর নিচে ওই
  // ক্যাটাগরির (ব্যাংক বা MFS) সর্বমোট ব্যালেন্স দেখানো হবে, এবং ট্যাপ করলে ওই
  // ক্যাটাগরির পূর্ণ লেনদেনের তালিকা খুলবে। ভবিষ্যতে "জমা" পেজে নির্দিষ্ট ব্যাংক/MFS
  // নাম সংরক্ষণ করা শুরু হলে (যেমন tx['AccountName']) এখানে প্রতিটি লোগোর নিজস্ব
  // ব্যালেন্স আলাদাভাবে দেখানো সহজেই যোগ করা যাবে।

  bool showAllTransactions = false; // "সব দেখুন" চাপলে true হবে

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  // ব্যাংক ও MFS এর জন্য আলাদা লেনদেনের তালিকা (প্রতিটি লোগো ট্যাপে এটাই দেখানো হবে)
  List<dynamic> bankOnlyTransactions = [];
  List<dynamic> mfsOnlyTransactions = [];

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

  // "ব্যাংক একাউন্ট" ক্যাটাগরির যেকোনো লোগোতে ট্যাপ করলে — মোট ব্যাংক ব্যালেন্স +
  // ব্যাংকের সব লেনদেন দেখাবে। লোগোর নামটা শুধু শিরোনাম হিসেবে ব্যবহার হয়।
  void _openBankDetail(String logoName, Color color) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ProviderDetailScreen(
          title: logoName,
          color: color,
          balance: totalBank,
          transactions: bankOnlyTransactions,
        ),
      ),
    );
  }

  // "MFS একাউন্ট" ক্যাটাগরির যেকোনো লোগোতে ট্যাপ করলে — মোট MFS ব্যালেন্স +
  // MFS এর সব লেনদেন দেখাবে।
  void _openMFSDetail(String logoName, Color color) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ProviderDetailScreen(
          title: logoName,
          color: color,
          balance: totalMFS,
          transactions: mfsOnlyTransactions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // "সব দেখুন" না চাপলে শুধু প্রথম ৩টা লেনদেন দেখাবে
    final List<dynamic> visibleTransactions = showAllTransactions
        ? bankTransactions
        : bankTransactions.take(3).toList();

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
                  // মোট ব্যালেন্স কার্ড (ব্যাংক / MFS)
                  Row(
                    children: [
                      Expanded(
                        child: _buildBalanceCard(
                            "ব্যাংক একাউন্ট", totalBank, Icons.account_balance, Colors.blue, isDark),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildBalanceCard(
                            "MFS একাউন্ট", totalMFS, Icons.phone_android, Colors.orange, isDark),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // মোবাইল ব্যাংকিং (MFS) লোগো গ্রিড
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

                  // ব্যাংক একাউন্ট লোগো গ্রিড
                  _buildSectionTitle("ব্যাংক একাউন্ট", isDark),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.95,
                    children: [
                      _buildProviderTile("ডাচ-বাংলা ব্যাংক", "ড", const Color(0xFF133C8B), totalBank, isDark,
                          onTap: () => _openBankDetail("ডাচ-বাংলা ব্যাংক", const Color(0xFF133C8B))),
                      _buildProviderTile("ইসলামী ব্যাংক", "ই", const Color(0xFF0E8A4B), totalBank, isDark,
                          onTap: () => _openBankDetail("ইসলামী ব্যাংক", const Color(0xFF0E8A4B))),
                      _buildProviderTile("সোনালী ব্যাংক", "স", const Color(0xFFB8860B), totalBank, isDark,
                          onTap: () => _openBankDetail("সোনালী ব্যাংক", const Color(0xFFB8860B))),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // সাম্প্রতিক লেনদেন (সংক্ষিপ্ত লিস্ট + সব দেখুন)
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

  // একটি ব্যাংক/MFS এর লোগো (initial badge) + ওই ক্যাটাগরির সর্বমোট ব্যালেন্স —
  // ট্যাপ করলে ডিটেইলস পেজে যাবে (onTap দিয়ে ঠিক করা হয় ব্যাংক নাকি MFS এর পেজ খুলবে)
  Widget _buildProviderTile(
      String name, String initial, Color color, double balance, bool isDark,
      {required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[800] : Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
              alignment: Alignment.center,
              child: Text(initial,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
            ),
            const SizedBox(height: 2),
            Text("৳ ${balance.toStringAsFixed(0)}",
                style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600])),
          ],
        ),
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

  const _ProviderDetailScreen({
    required this.title,
    required this.color,
    required this.balance,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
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
                  Text("$title এর ব্যালেন্স", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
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
