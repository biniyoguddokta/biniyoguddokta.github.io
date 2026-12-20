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
    final s = (status ?? '').toString().trim().toLowerCase();
    return s == 'সক্রিয়' ||
        s == 'সক্রিয়' ||
        s == 'চলমান' ||
        s == 'active' ||
        s == 'running' ||
        s.isEmpty;
  }

  String _pickStr(Map data, List<String> keys) {
    for (final k in keys) {
      final v = data[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  double _pickNum(Map data, List<String> keys) {
    for (final k in keys) {
      final v = data[k];
      if (v == null) continue;
      final n = double.tryParse(v.toString().replaceAll(',', '').trim());
      if (n != null) return n;
    }
    return 0;
  }

  DateTime _pickDate(Map data, List<String> keys) {
    for (final k in keys) {
      final v = data[k];
      if (v == null) continue;
      final d = DateTime.tryParse(v.toString());
      if (d != null) return d;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Map<String, dynamic> _normalizeContract(Map raw) {
    final c = Map<String, dynamic>.from(raw);
    final cost = _pickNum(c, ['CostPrice', 'costPrice', 'cost']);
    final sale = _pickNum(c, ['SalePrice', 'salePrice', 'sale']);
    final down = _pickNum(c, ['DownPayment', 'downPayment', 'down']);
    final months = _pickNum(c, ['Months', 'months']);
    final member = _pickStr(c, [
      'MemberName',
      'memberName',
      'CustomerName',
      'customerName',
      'Name',
      'name',
    ]);
    final product = _pickStr(c, ['ProductName', 'productName', 'product', 'Product']);
    final id = _pickStr(c, ['ContractID', 'contractId', 'id', 'ID']);
    final start = _pickStr(c, ['StartDate', 'startDate', 'Date', 'date', 'createdAt']);
    var status = _pickStr(c, ['Status', 'status']);
    if (status.isEmpty) {
      status = sale > 0 && sale <= down ? 'সম্পন্ন' : 'সক্রিয়';
    } else {
      final s = status.toLowerCase();
      if (s == 'active' || s == 'running' || s == 'open') status = 'সক্রিয়';
      if (s == 'completed' || s == 'done' || s == 'paid') status = 'সম্পন্ন';
      if (s == 'cancelled' || s == 'canceled') status = 'বাতিল';
    }
    c['CostPrice'] = cost;
    c['costPrice'] = cost;
    c['SalePrice'] = sale;
    c['salePrice'] = sale;
    c['DownPayment'] = down;
    c['downPayment'] = down;
    c['Months'] = months;
    c['months'] = months;
    c['MemberName'] = member;
    c['memberName'] = member;
    c['ProductName'] = product.isEmpty ? 'কিস্তির পণ্য' : product;
    c['productName'] = c['ProductName'];
    c['ContractID'] = id;
    c['contractId'] = id;
    c['Status'] = status;
    c['status'] = status;
    c['StartDate'] = start;
    c['startDate'] = start;
    c['_sortDate'] = _pickDate(c, ['StartDate', 'startDate', 'updatedAt', 'createdAt']);
    return c;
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
      if (investmentResult is List) {
        investments = List<dynamic>.from(investmentResult);
        investments.sort((a, b) {
          if (a is! Map || b is! Map) return 0;
          final da = _pickDate(Map<String, dynamic>.from(a), [
            'StartDate',
            'startDate',
            'Date',
            'date',
            'createdAt',
          ]);
          final db = _pickDate(Map<String, dynamic>.from(b), [
            'StartDate',
            'startDate',
            'Date',
            'date',
            'createdAt',
          ]);
          return db.compareTo(da); // newest first
        });
      }
      if (installmentResult is Map && installmentResult['contracts'] is List) {
        installmentContracts = (installmentResult['contracts'] as List)
            .whereType<Map>()
            .map((e) => _normalizeContract(Map<String, dynamic>.from(e)))
            .toList()
          ..sort((a, b) {
            final da = a['_sortDate'] as DateTime? ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final db = b['_sortDate'] as DateTime? ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return db.compareTo(da); // newest first
          });
      }
      isLoading = false;
    });
  }

  // 🔥 প্রজেক্ট সম্পূর্ণ করার ডায়ালগ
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
                decoration: const InputDecoration(labelText: "সম্পূর্ণ হওয়ার তারিখ"),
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
                decoration: const InputDecoration(labelText: "নোট (মেয়াদ, বিবরণ ইত্যাদি)"),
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
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("প্রজেক্ট সম্পূর্ণ হয়েছে এবং লাভ আয়-তে যুক্ত হয়েছে!"), backgroundColor: Colors.green));
              } else {
                setState(() => isLoading = false);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message'] ?? "সমস্যা হয়েছে"), backgroundColor: Colors.red));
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
        content: Text('“$project” প্রজেক্টটি বিনিয়োগ তালিকা থেকে মুছে যাবে। পূর্বের লেনদেন/হিসাব মুছে ফেলা হবে না।'),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('প্রজেক্ট ডিলেট করা হয়েছে')));
    } else {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((result['message'] ?? 'ডিলেট করা যায়নি').toString())));
    }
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
    // কিস্তির পণ্যে বিনিয়োগ হিসেবে ক্রয়মূল্য (CostPrice) গণনা হবে;
    // বিক্রয়মূল্যকে বিনিয়োগ হিসেবে দেখানো হবে না।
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
        backgroundColor: const Color(0xFF3B3486),
        title: const Text('বিনিয়োগ ব্যবস্থাপনা', style: TextStyle(fontWeight: FontWeight.w800)),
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
                      const Row(children: [Icon(Icons.account_balance_wallet_rounded, color: Colors.white70), SizedBox(width: 8), Text('মোট বিনিয়োগ', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600))]),
                      const SizedBox(height: 8),
                      Text('৳ ${money.format(total)}', style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 14),
                      Row(children: [
                        _heroMetric('${investments.length + installmentContracts.length}', 'মোট বিনিয়োগ'),
                        const SizedBox(width: 22),
                        _heroMetric('${investments.where((e) => _isActive(e['Status'])).length + activeInstallments}', 'চলমান'),
                        const SizedBox(width: 22),
                        _heroMetric('${investments.where((e) => (e['Status'] ?? '') == 'সম্পন্ন').length + completedInstallments}', 'সম্পন্ন'),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 13),
                  Row(children: [
                    Expanded(child: _summaryTile('মোট সম্ভাব্য লাভ', profit, const Color(0xFF16865A), Icons.trending_up_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _summaryTile('কিস্তি চুক্তি', installmentContracts.length.toDouble(), const Color(0xFF3975C6), Icons.shopping_bag_outlined, isCount: true)),
                  ]),
                  const SizedBox(height: 20),
                  Row(children: [const Expanded(child: Text('বিনিয়োগ প্রজেক্ট', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF20233A)))), if (isAdmin) TextButton.icon(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddInvestmentScreen())); _fetchData(); }, icon: const Icon(Icons.add_circle_outline), label: const Text('নতুন প্রজেক্ট'))]),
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
                  if (filtered.isEmpty) _emptyProjects() else ...filtered.map((inv) => _projectCard(inv, isAdmin, money)),
                  if (installmentContracts.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('কিস্তিতে পণ্যের বিনিয়োগ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF20233A))),
                    const SizedBox(height: 8),
                    ...installmentContracts.map(_buildInstallmentInvestmentCard),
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

  Widget _summaryTile(String title, double value, Color color, IconData icon, {bool isCount = false}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, color.withOpacity(.06)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(.14)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(.08),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              isCount
                  ? value.toStringAsFixed(0)
                  : '৳ ${NumberFormat('#,##0.##').format(value)}',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black54,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  Widget _emptyProjects() => Container(padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: const Column(children: [Icon(Icons.work_outline_rounded, size: 42, color: Color(0xFFAAA9C5)), SizedBox(height: 9), Text('এই বিভাগে কোনো প্রজেক্ট নেই', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))]));

  Widget _projectCard(Map inv, bool isAdmin, NumberFormat money) {
    final status = (inv['Status'] ?? 'সক্রিয়').toString();
    final active = _isActive(status);
    final amount = double.tryParse('${inv['InvestAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;
    final expectedProfit = double.tryParse('${inv['ProfitAmount'] ?? 0}'.replaceAll(',', '')) ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF7F5FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4DFF8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5146A5).withOpacity(.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF5146A5), Color(0xFF7A6FD4)],
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.business_center_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (inv['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: Color(0xFF20233A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        (inv['Sector'] ?? 'বিনিয়োগ প্রকল্প').toString(),
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFFE7F6EE)
                        : const Color(0xFFEDEBFA),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: active
                          ? const Color(0xFF16865A)
                          : const Color(0xFF5146A5),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _premiumMetric(
                    'বিনিয়োগ',
                    '৳ ${money.format(amount)}',
                    const Color(0xFF5146A5),
                    const Color(0xFFF0EDFF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _premiumMetric(
                    'সম্ভাব্য লাভ',
                    '৳ ${money.format(expectedProfit)}',
                    const Color(0xFF16865A),
                    const Color(0xFFE7F6EE),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${inv['StartDate'] ?? '—'}  →  ${inv['EndDate'] ?? '—'}',
                    style: const TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ),
                if (isAdmin && active)
                  TextButton.icon(
                    onPressed: () => _showCompleteDialog(
                      (inv['RowIndex'] ?? '').toString(),
                      (inv['ProfitAmount'] ?? '0').toString(),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: const Text('সম্পন্ন'),
                  ),
                if (isAdmin)
                  IconButton(
                    tooltip: 'প্রজেক্ট ডিলেট',
                    onPressed: () => _confirmDelete(inv),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectValue(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: Colors.black54, fontSize: 11)), const SizedBox(height: 3), Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF292B45)))]);


  Widget _buildInstallmentInvestmentCard(Map<String, dynamic> contract) {
    final sale = _pickNum(contract, ['SalePrice', 'salePrice']);
    final cost = _pickNum(contract, ['CostPrice', 'costPrice']);
    final expectedProfit = (sale - cost).clamp(0, double.infinity);
    final down = _pickNum(contract, ['DownPayment', 'downPayment']);
    final months = _pickNum(contract, ['Months', 'months']);
    final money = NumberFormat('#,##0.##');
    final contractId = _pickStr(contract, ['ContractID', 'contractId', 'id']);
    final member = _pickStr(contract, ['MemberName', 'memberName']);
    final product = _pickStr(contract, ['ProductName', 'productName']);
    final status = _pickStr(contract, ['Status', 'status']);
    final isFirst = installmentContracts.isNotEmpty &&
        _pickStr(installmentContracts.first, ['ContractID', 'contractId', 'id']) ==
            contractId;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF3F7FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD7E3F7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B4F9C).withOpacity(.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isFirst)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'কিস্তিতে পণ্যের বিনিয়োগ',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: Color(0xFF142F52),
                  ),
                ),
              ),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1B4F9C), Color(0xFF3D7BD9)],
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.isEmpty ? 'কিস্তির পণ্য' : product,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: Color(0xFF142F52),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'ক্রেতা: ${member.isEmpty ? 'নাম উল্লেখ নেই' : member}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF5B6B82),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F7EF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.isEmpty ? 'চলমান' : status,
                    style: const TextStyle(
                      color: Color(0xFF16865A),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _premiumMetric(
                    'পণ্যের বিনিয়োগ',
                    '৳ ${money.format(cost)}',
                    const Color(0xFF1B4F9C),
                    const Color(0xFFE8F0FF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _premiumMetric(
                    'সম্ভাব্য লাভ',
                    '৳ ${money.format(expectedProfit)}',
                    const Color(0xFF16865A),
                    const Color(0xFFE7F6EE),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F9FC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'বিক্রয় ৳ ${money.format(sale)}  •  ডাউন ৳ ${money.format(down)}  •  ${months.toStringAsFixed(0)} মাস',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF5B6B82),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _premiumMetric(
    String label,
    String value,
    Color color,
    Color bg,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color.withOpacity(.85),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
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
