import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import 'add_investment_screen.dart';

class InvestmentScreen extends StatefulWidget {
  final String userRole;
  const InvestmentScreen({super.key, required this.userRole});

  @override
  State<InvestmentScreen> createState() => _InvestmentScreenState();
}

class _InvestmentScreenState extends State<InvestmentScreen> {
  List<dynamic> investments = [];
  List<Map<String, dynamic>> installmentContracts = [];
  bool isLoading = true;
  String selectedTab = "সক্রিয়";

  // ব্যাকএন্ডে নতুন বিনিয়োগ ডিফল্টভাবে 'চলমান' status দিয়ে সংরক্ষিত হয় (Code-Final.gs),
  // তাই 'সক্রিয়' ও 'চলমান' উভয়কেই এখানে একই (active) অবস্থা হিসেবে ধরা হচ্ছে, নইলে
  // নতুন যোগ করা প্রজেক্ট ড্যাশবোর্ড/তালিকায় ভুলভাবে ০ হিসেবে দেখাবে।
  bool _isActive(dynamic status) {
    final s = (status ?? '').toString().trim();
    return s == 'সক্রিয়' || s == 'চলমান';
  }

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => isLoading = true);
    final results = await Future.wait([
      ApiService.getInvestments(),
      ApiService.getInstallmentData(),
    ]);
    if (!mounted) return;
    final investmentResult = results[0];
    final installmentResult = results[1];
    setState(() {
      if (investmentResult is List) investments = investmentResult;
      if (installmentResult is Map && installmentResult['contracts'] is List) {
        installmentContracts = (installmentResult['contracts'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      isLoading = false;
    });
  }

  // 🔥 প্রজেক্ট সম্পূর্ণ করার ডায়ালগ
  void _showCompleteDialog(String rowIndex, String currentProfit) {
    TextEditingController profitController = TextEditingController(text: currentProfit != "0" ? currentProfit : "");
    TextEditingController noteController = TextEditingController();
    TextEditingController dateController = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("প্রজেক্ট সম্পূর্ণ করুন"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: profitController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "মোট লাভ (৳)"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dateController,
                readOnly: true,
                decoration: const InputDecoration(labelText: "সম্পূর্ণ হওয়ার তারিখ"),
                onTap: () async {
                  DateTime? picked = await showDatePicker(
                    context: context, 
                    initialDate: DateTime.now(), 
                    firstDate: DateTime(2020), 
                    lastDate: DateTime(2030)
                  );
                  if (picked != null) {
                    dateController.text = DateFormat('yyyy-MM-dd').format(picked);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(labelText: "নোট (মেয়াদ, বিবরণ ইত্যাদি)"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text("বাতিল")
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF142F52)),
            onPressed: () async {
              if (profitController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("লাভের পরিমাণ দিন!"), backgroundColor: Colors.red));
                return;
              }
              
              Navigator.pop(context);
              setState(() => isLoading = true);
              
              var res = await ApiService.completeInvestment(
                rowIndex: rowIndex,
                profitAmount: profitController.text.trim(),
                completionDate: dateController.text,
                note: noteController.text.trim(),
              );

              if (res['status'] == "success" || res['message'] == "Success (302)") {
                _fetchData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("প্রজেক্ট সম্পূর্ণ হয়েছে এবং লাভ আয়-তে যুক্ত হয়েছে!"), backgroundColor: Colors.green));
              } else {
                setState(() => isLoading = false);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message'] ?? "সমস্যা হয়েছে"), backgroundColor: Colors.red));
              }
            },
            child: const Text("সম্পূর্ণ করুন", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Map investment) async {
    final project = (investment['ProjectName'] ?? 'এই প্রজেক্ট').toString();
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('প্রজেক্ট ডিলেট করবেন?'),
        content: Text('“$project” প্রজেক্টটি বিনিয়োগ তালিকা থেকে মুছে যাবে। পূর্বের লেনদেন/হিসাব মুছে ফেলা হবে না।'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ডিলেট করুন'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => isLoading = true);
    final result = await ApiService.deleteInvestment(rowIndex: (investment['RowIndex'] ?? '').toString());
    if (!mounted) return;
    if (result['status'] == 'success') {
      await _fetchData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('প্রজেক্ট ডিলেট করা হয়েছে')));
    } else {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((result['message'] ?? 'ডিলেট করা যায়নি').toString())));
    }
  }

  // 🆕 "সব দেখুন" → সব প্রজেক্ট (সক্রিয়/সম্পন্ন/বাতিল নির্বিশেষে) পূর্ণ তালিকা শিট
  void _showAllProjects(bool isAdmin, NumberFormat money) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .78,
        minChildSize: .4,
        maxChildSize: .95,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          child: Column(children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 5, decoration: BoxDecoration(color: const Color(0xFFE2E2EC), borderRadius: BorderRadius.circular(10))),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(children: [Expanded(child: Text('সব বিনিয়োগ প্রজেক্ট', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF20233A))))]),
            ),
            Expanded(
              child: investments.isEmpty
                  ? const Center(child: Text('কোনো প্রজেক্ট নেই', style: TextStyle(color: Colors.black54)))
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: investments.map<Widget>((inv) => _projectCard(inv, isAdmin, money)).toList(),
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  // 🆕 "সব দেখুন" → কিস্তিতে পণ্যের বিনিয়োগ পূর্ণ তালিকা শিট
  void _showAllInstallments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .78,
        minChildSize: .4,
        maxChildSize: .95,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          child: Column(children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 5, decoration: BoxDecoration(color: const Color(0xFFE2E2EC), borderRadius: BorderRadius.circular(10))),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(children: [Expanded(child: Text('সব কিস্তির পণ্যের বিনিয়োগ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF20233A))))]),
            ),
            Expanded(
              child: installmentContracts.isEmpty
                  ? const Center(child: Text('কোনো কিস্তির পণ্য নেই', style: TextStyle(color: Colors.black54)))
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: installmentContracts.map(_buildInstallmentInvestmentCard).toList(),
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = investments.where((inv) {
      final s = (inv['Status'] ?? 'সক্রিয়').toString();
      if (selectedTab == 'সক্রিয়') return _isActive(s);
      return s == selectedTab;
    }).toList();
    final projectInvestment = investments.fold<double>(
      0,
      (sum, item) => sum +
          (double.tryParse('${item['InvestAmount'] ?? 0}'.replaceAll(',', '')) ?? 0),
    );
    // কিস্তির পণ্যে বিনিয়োগ হিসেবে ক্রয়মূল্য (CostPrice) গণনা হবে;
    // বিক্রয়মূল্যকে বিনিয়োগ হিসেবে দেখানো হবে না।
    final installmentInvestment = installmentContracts.fold<double>(
      0,
      (sum, contract) => sum +
          (double.tryParse('${contract['CostPrice'] ?? 0}'.replaceAll(',', '')) ?? 0),
    );
    final total = projectInvestment + installmentInvestment;
    final projectProfit = investments.fold<double>(
      0,
      (sum, item) => sum +
          (double.tryParse('${item['ProfitAmount'] ?? 0}'.replaceAll(',', '')) ?? 0),
    );
    final installmentProfit = installmentContracts.fold<double>(
      0,
      (sum, contract) {
        final sale = double.tryParse('${contract['SalePrice'] ?? 0}'.replaceAll(',', '')) ?? 0;
        final cost = double.tryParse('${contract['CostPrice'] ?? 0}'.replaceAll(',', '')) ?? 0;
        return sum + (sale - cost).clamp(0, double.infinity);
      },
    );
    final profit = projectProfit + installmentProfit;
    final activeInstallments = installmentContracts.where((c) {
      final status = (c['Status'] ?? 'চলমান').toString().trim();
      return !['সম্পন্ন', 'বাতিল', 'cancelled', 'completed'].contains(status.toLowerCase());
    }).length;
    final completedInstallments = installmentContracts.length - activeInstallments;
    final isAdmin = widget.userRole.trim().toLowerCase() == 'admin';
    final money = NumberFormat('#,##0.##');

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5FB),
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF17122B), Color(0xFF3B1270), Color(0xFF6D28D9)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        title: const Text('বিনিয়োগ ব্যবস্থাপনা', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [IconButton(onPressed: _fetchData, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF5146A5), Color(0xFF8175D8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(23),
                      boxShadow: [BoxShadow(color: const Color(0xFF5146A5).withOpacity(.22), blurRadius: 20, offset: const Offset(0, 9))],
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [Icon(Icons.account_balance_wallet_rounded, color: Colors.white70), SizedBox(width: 8), Text('মোট বিনিয়োগ', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600))]),
                      const SizedBox(height: 8),
                      Text('৳ ${money.format(total)}', style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 14),
                      Row(children: [
                        _heroMetric('${investments.length + installmentContracts.length}', 'মোট বিনিয়োগ'),
                        const SizedBox(width: 22),
                        _heroMetric('${investments.where((e) => _isActive(e['Status'])).length + activeInstallments}', 'চলমান'),
                        const SizedBox(width: 22),
                        _heroMetric('${investments.where((e) => (e['Status'] ?? '') == 'সম্পন্ন').length + completedInstallments}', 'সম্পন্ন'),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  // 🆕 আগের বড় সামারি টাইল এখন আরও কম্প্যাক্ট (আইকন পাশাপাশি)
                  Row(children: [
                    Expanded(child: _summaryTile('মোট সম্ভাব্য লাভ', profit, const Color(0xFF16865A), Icons.trending_up_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _summaryTile('কিস্তি চুক্তি', installmentContracts.length.toDouble(), const Color(0xFF3975C6), Icons.shopping_bag_outlined, isCount: true)),
                  ]),
                  const SizedBox(height: 18),

                  // ===== সেকশন ১: বিনিয়োগ প্রজেক্ট (এখন রঙিন বক্সে স্লাইড করা যায়) =====
                  _sectionHeader('বিনিয়োগ প্রজেক্ট', () => _showAllProjects(isAdmin, money)),
                  if (isAdmin)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddInvestmentScreen()));
                            _fetchData();
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text('নতুন প্রজেক্ট'),
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: ['সক্রিয়', 'সম্পন্ন', 'বাতিল'].map((tab) {
                        final selected = selectedTab == tab;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => selectedTab = tab),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: selected ? const Color(0xFF5146A5) : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Center(
                                child: Text(tab, style: TextStyle(
                                  color: selected ? Colors.white : Colors.black54,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                )),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _slideBox(
                    gradientColors: const [Color(0xFF6D28D9), Color(0xFF9333EA), Color(0xFFC026D3)],
                    shadowColor: const Color(0xFF9333EA),
                    child: filtered.isEmpty
                        ? _emptyProjectsBox(isAdmin)
                        : Row(
                            children: filtered.asMap().entries.map((e) {
                              final isLast = e.key == filtered.length - 1;
                              return Padding(
                                padding: EdgeInsets.only(right: isLast ? 0 : 12),
                                child: _projectSlimCard(e.value, isAdmin, money, e.key),
                              );
                            }).toList(),
                          ),
                  ),

                  // ===== সেকশন ২: কিস্তিতে পণ্যের বিনিয়োগ (রঙিন বক্সে স্লাইড করা যায়) =====
                  if (installmentContracts.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _sectionHeader('কিস্তিতে পণ্যের বিনিয়োগ', _showAllInstallments),
                    _slideBox(
                      gradientColors: const [Color(0xFF0F766E), Color(0xFF0891B2), Color(0xFF0EA5E9)],
                      shadowColor: const Color(0xFF0891B2),
                      child: Row(
                        children: [
                          ...installmentContracts.asMap().entries.map(
                                (e) => Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: _installmentSlimCard(e.value, e.key, money),
                                ),
                              ),
                          _viewAllTile(_showAllInstallments),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
      floatingActionButton: isAdmin ? FloatingActionButton.extended(
        backgroundColor: const Color(0xFF5146A5), foregroundColor: Colors.white,
        onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddInvestmentScreen())); _fetchData(); },
        icon: const Icon(Icons.add), label: const Text('নতুন প্রজেক্ট'),
      ) : null,
    );
  }

  Widget _heroMetric(String value, String label) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11))]);

  // 🆕 কম্প্যাক্ট (ছোট) সামারি টাইল — আইকন পাশে, মান ও টাইটেল একসাথে একলাইনে
  Widget _summaryTile(String title, double value, Color color, IconData icon, {bool isCount = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.05), blurRadius: 16, offset: const Offset(0, 6))]),
        child: Row(children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(isCount ? value.toStringAsFixed(0) : '৳ ${NumberFormat('#,##0.##').format(value)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
                Text(title, style: const TextStyle(fontSize: 10.5, color: Colors.black54), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ]),
      );

  // 🆕 সেকশন হেডার: টাইটেল + "সব দেখুন"
  Widget _sectionHeader(String title, VoidCallback onViewAll) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF20233A)))),
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('সব দেখুন', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF5146A5))),
              SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF5146A5)),
            ]),
          ),
        ]),
      );

  // 🆕 রঙিন বক্স যার ভেতরে ঘরগুলো হাত দিয়ে টেনে পাশে সরানো যায় (horizontal slide)
  Widget _slideBox({required List<Color> gradientColors, required Color shadowColor, required Widget child}) => Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradientColors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: shadowColor.withOpacity(.35), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, physics: const BouncingScrollPhysics(), child: child),
      );

  Widget _emptyProjectsBox(bool isAdmin) => Container(
        width: 180,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(.6), width: 1.4),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.work_outline_rounded, size: 34, color: Color(0xFFAAA9C5)),
          const SizedBox(height: 8),
          const Text('এই বিভাগে কোনো প্রজেক্ট নেই', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600)),
          if (isAdmin) ...[
            const SizedBox(height: 7),
            InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddInvestmentScreen()));
                _fetchData();
              },
              child: const Text('+ নতুন প্রজেক্ট', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF5146A5))),
            ),
          ],
        ]),
      );

  // 🆕 বক্সের ভেতরের ছোট "ঘর" আকারের প্রজেক্ট কার্ড (horizontal slider আইটেম)
  Widget _projectSlimCard(Map inv, bool isAdmin, NumberFormat money, int index) {
    final status = (inv['Status'] ?? 'অজানা').toString();
    final active = _isActive(status);
    final amount = double.tryParse('${inv['InvestAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;
    final expectedProfit = double.tryParse('${inv['ProfitAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;
    final isAlt = index.isOdd;
    final bg = isAlt ? const Color(0xFFFFF2E0) : const Color(0xFFF3EEFE);
    final chipBg = isAlt ? const Color(0xFFFCE3BE) : const Color(0xFFE2D7FB);
    final accent = isAlt ? const Color(0xFFB45309) : const Color(0xFF6D28D9);
    final titleColor = isAlt ? const Color(0xFF7C3F0A) : const Color(0xFF3B1270);

    return Container(
      width: 172,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: chipBg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(width: 26, height: 26, decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(8)), child: Icon(Icons.business_center_rounded, size: 14, color: accent)),
          const SizedBox(width: 7),
          Expanded(child: Text((inv['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: titleColor))),
        ]),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(color: active ? const Color(0xFFDCFCE7) : const Color(0xFFEDEBFA), borderRadius: BorderRadius.circular(999)),
          child: Text(status, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: active ? const Color(0xFF15803D) : accent)),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.7), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('বিনিয়োগ', style: TextStyle(fontSize: 9, color: Colors.black54)),
              Text('৳ ${money.format(amount)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: titleColor)),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              const Text('লাভ', style: TextStyle(fontSize: 9, color: Colors.black54)),
              Text('৳ ${money.format(expectedProfit)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF15803D))),
            ]),
          ]),
        ),
        const SizedBox(height: 7),
        Text('${inv['StartDate'] ?? '—'} → ${inv['EndDate'] ?? '—'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.black54)),
        if (isAdmin) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (active)
              InkWell(
                onTap: () => _showCompleteDialog((inv['RowIndex'] ?? '').toString(), (inv['ProfitAmount'] ?? '0').toString()),
                child: Icon(Icons.check_circle_outline, size: 16, color: accent),
              ),
            const SizedBox(width: 10),
            InkWell(onTap: () => _confirmDelete(inv), child: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red)),
          ]),
        ],
      ]),
    );
  }

  Widget _projectValue(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: Colors.black54, fontSize: 11)), const SizedBox(height: 3), Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF292B45)))]);

  // আসল (পূর্ণাঙ্গ) প্রজেক্ট কার্ড — অপরিবর্তিত, এখন শুধু "সব দেখুন" শিটে ব্যবহৃত হয়
  Widget _projectCard(Map inv, bool isAdmin, NumberFormat money) {
    final status = (inv['Status'] ?? 'অজানা').toString();
    final active = _isActive(status);
    final amount = double.tryParse('${inv['InvestAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;
    final expectedProfit = double.tryParse('${inv['ProfitAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 11), padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE9E9F2)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.025), blurRadius: 10, offset: const Offset(0, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFF5146A5).withOpacity(.09), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.business_center_rounded, color: Color(0xFF5146A5))), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((inv['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), const SizedBox(height: 3), Text((inv['Sector'] ?? 'বিনিয়োগ প্রকল্প').toString(), style: const TextStyle(color: Colors.black54, fontSize: 12))])), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: active ? const Color(0xFFE7F6EE) : const Color(0xFFEDEBFA), borderRadius: BorderRadius.circular(20)), child: Text(status, style: TextStyle(color: active ? const Color(0xFF16865A) : const Color(0xFF5146A5), fontSize: 11, fontWeight: FontWeight.w700)))]),
        const SizedBox(height: 14), Row(children: [Expanded(child: _projectValue('বিনিয়োগ', '৳ ${money.format(amount)}')), Expanded(child: _projectValue('সম্ভাব্য লাভ', '৳ ${money.format(expectedProfit)}'))]),
        const SizedBox(height: 12), const Divider(height: 1), const SizedBox(height: 8),
        Row(children: [Expanded(child: Text('${inv['StartDate'] ?? '—'}  →  ${inv['EndDate'] ?? '—'}', style: const TextStyle(color: Colors.black54, fontSize: 11))), if (isAdmin && active) TextButton.icon(onPressed: () => _showCompleteDialog((inv['RowIndex'] ?? '').toString(), (inv['ProfitAmount'] ?? '0').toString()), icon: const Icon(Icons.check_circle_outline, size: 17), label: const Text('সম্পন্ন')), if (isAdmin) IconButton(tooltip: 'প্রজেক্ট ডিলেট', onPressed: () => _confirmDelete(inv), icon: const Icon(Icons.delete_outline_rounded, color: Colors.red))]),
      ]),
    );
  }

  // 🆕 বক্সের ভেতরের ছোট "ঘর" আকারের কিস্তি-পণ্য কার্ড (horizontal slider আইটেম)
  Widget _installmentSlimCard(Map<String, dynamic> contract, int index, NumberFormat money) {
    final sale = num.tryParse((contract['SalePrice'] ?? '0').toString()) ?? 0;
    final cost = num.tryParse((contract['CostPrice'] ?? '0').toString()) ?? 0;
    final expectedProfit = (sale - cost).clamp(0, double.infinity);
    final down = num.tryParse((contract['DownPayment'] ?? '0').toString()) ?? 0;
    final months = num.tryParse((contract['Months'] ?? '0').toString()) ?? 0;
    final status = (contract['Status'] ?? 'চলমান').toString();
    final isAlt = index.isOdd;
    final bg = isAlt ? const Color(0xFFFFF2E0) : const Color(0xFFF3EEFE);
    final chipBg = isAlt ? const Color(0xFFFCE3BE) : const Color(0xFFE2D7FB);
    final accent = isAlt ? const Color(0xFFB45309) : const Color(0xFF6D28D9);
    final titleColor = isAlt ? const Color(0xFF7C3F0A) : const Color(0xFF3B1270);
    final subColor = isAlt ? const Color(0xFF8A6A3D) : const Color(0xFF6B5E85);

    return Container(
      width: 165,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: chipBg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(width: 24, height: 24, decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(7)), child: Icon(Icons.shopping_bag_outlined, size: 13, color: accent)),
          const SizedBox(width: 6),
          Expanded(child: Text((contract['ProductName'] ?? 'কিস্তির পণ্য').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: titleColor))),
          const SizedBox(width: 4),
          Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(999)), child: Text(status, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF15803D)))),
        ]),
        const SizedBox(height: 6),
        Text('ক্রেতা: ${(contract['MemberName'] ?? '').toString()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: subColor)),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.7), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('বিনিয়োগ', style: TextStyle(fontSize: 9, color: subColor)),
              Text('৳ ${money.format(cost)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: titleColor)),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              Text('লাভ', style: TextStyle(fontSize: 9, color: subColor)),
              Text('৳ ${money.format(expectedProfit)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D))),
            ]),
          ]),
        ),
        const SizedBox(height: 6),
        Text('৳${money.format(sale)} • ${months.toStringAsFixed(0)} মাস', style: TextStyle(fontSize: 9.5, color: subColor)),
        Text('ডাউনপেমেন্ট: ৳ ${money.format(down)}', style: TextStyle(fontSize: 9.5, color: subColor)),
      ]),
    );
  }

  // 🆕 স্লাইডারের শেষে "সব প্রজেক্ট দেখুন" টাইল
  Widget _viewAllTile(VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 100,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.14), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(.55), width: 1.3)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
            Container(width: 28, height: 28, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF0891B2))),
            const SizedBox(height: 7),
            const Text('সব প্রজেক্ট\nদেখুন', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white, height: 1.3)),
          ]),
        ),
      );

  // মূল (পূর্ণাঙ্গ) কিস্তি-পণ্য কার্ড — অপরিবর্তিত, এখন শুধু "সব দেখুন" শিটে ব্যবহৃত হয়
  Widget _buildInstallmentInvestmentCard(Map<String, dynamic> contract) {
    final sale = num.tryParse((contract['SalePrice'] ?? '0').toString()) ?? 0;
    final cost = num.tryParse((contract['CostPrice'] ?? '0').toString()) ?? 0;
    final expectedProfit = (sale - cost).clamp(0, double.infinity);
    final down = num.tryParse((contract['DownPayment'] ?? '0').toString()) ?? 0;
    final months = num.tryParse((contract['Months'] ?? '0').toString()) ?? 0;
    final money = NumberFormat('#,##0.##');
    final contractId = (contract['ContractID'] ?? '').toString();
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (installmentContracts.first['ContractID'] == contractId)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('কিস্তিতে পণ্যের বিনিয়োগ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF142F52))),
            ),
          Row(children: [
            const Icon(Icons.shopping_bag_outlined, color: Color(0xFF142F52)),
            const SizedBox(width: 8),
            Expanded(child: Text((contract['ProductName'] ?? 'কিস্তির পণ্য').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
            Text((contract['Status'] ?? 'চলমান').toString(), style: const TextStyle(color: Color(0xFF142F52), fontSize: 12)),
          ]),
          const SizedBox(height: 7),
          Text('ক্রেতা: ${(contract['MemberName'] ?? '').toString()}'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _projectValue('পণ্যের বিনিয়োগ', '৳ ${money.format(cost)}')),
            Expanded(child: _projectValue('সম্ভাব্য লাভ', '৳ ${money.format(expectedProfit)}')),
          ]),
          const SizedBox(height: 6),
          Text('বিক্রয়মূল্য: ৳ ${money.format(sale)}  •  মেয়াদ: ${months.toStringAsFixed(0)} মাস'),
          Text('ডাউনপেমেন্ট: ৳ ${money.format(down)}'),
        ]),
      ),
    );
  }

  Widget _buildTab(String title) {
    bool isSelected = selectedTab == title;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedTab = title),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: isSelected ? const Color(0xFF142F52) : Colors.transparent, borderRadius: BorderRadius.circular(15)),
          child: Center(child: Text(title, style: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold))),
        ),
      ),
    );
  }
}
