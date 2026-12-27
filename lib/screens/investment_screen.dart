import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import 'add_investment_screen.dart';

// ============================================================================
// কার্ডের কালার প্যালেট (আপনার দেওয়া কালার অনুযায়ী)
// ============================================================================
class CardPalette {
  static const Color cardBgStart = Color(0xFFF3E8FF);
  static const Color cardBgEnd = Color(0xFFE9D5FF);

  static const Color headerStart = Color(0xFF6A00CC);
  static const Color headerMiddle = Color(0xFF480099);
  static const Color headerEnd = Color(0xFF9C27B0);

  static const Color surfaceStart = Color(0xFFF8F0FF);
  static const Color surfaceEnd = Color(0xFFEBD5FF);

  static const Color depositColor = Color(0xFF008A3D);
  static const Color withdrawColor = Color(0xFFE91E35);
  static const Color balanceColor = Color(0xFF1239C9);
  static const Color memberColor = Color(0xFF6500B8);

  static const Color depositBg = Color(0xFFD1FADF);
  static const Color withdrawBg = Color(0xFFFFD9DE);
  static const Color balanceBg = Color(0xFFD5E9FF);
  static const Color memberBg = Color(0xFFE9D5FF);

  static const Color footerStart = Color(0xFFE9D5FF);
  static const Color footerEnd = Color(0xFFD8B4FE);

  static const Color cardBorder = Color(0xFFB66AFF);
  static const Color dividerColor = Color(0xFFD8C5F0);
  static const Color cardShadow = Color(0x336A00CC);
}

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
  String selectedProject = "সব প্রজেক্ট";

  final NumberFormat _money = NumberFormat('#,##0.##');

  bool _isActive(dynamic status) {
    final s = (status ?? '').toString().trim().toLowerCase();
    return s == 'সক্রিয়' ||
        s == 'সক্রিয়' ||
        s == 'চলমান' ||
        s == 'active' ||
        s == 'running' ||
        s == 'open' ||
        s.isEmpty;
  }

  // চলমান/active সবগুলোকে ডিসপ্লেতে "সক্রিয়" হিসেবে দেখাবে
  String _displayStatus(dynamic status) {
    final s = (status ?? '').toString().trim();
    final lower = s.toLowerCase();
    if (s.isEmpty ||
        s == 'সক্রিয়' ||
        s == 'সক্রিয়' ||
        s == 'চলমান' ||
        lower == 'active' ||
        lower == 'running' ||
        lower == 'open') {
      return 'সক্রিয়';
    }
    if (s == 'সম্পন্ন' ||
        lower == 'completed' ||
        lower == 'done' ||
        lower == 'paid') {
      return 'সম্পন্ন';
    }
    if (s == 'বাতিল' || lower == 'cancelled' || lower == 'canceled') {
      return 'বাতিল';
    }
    return s;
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
    final product =
        _pickStr(c, ['ProductName', 'productName', 'product', 'Product']);
    final projectName = _pickStr(c, ['ProjectName', 'projectName']);
    final id = _pickStr(c, ['ContractID', 'contractId', 'id', 'ID']);
    final start =
        _pickStr(c, ['StartDate', 'startDate', 'Date', 'date', 'createdAt']);
    var status = _pickStr(c, ['Status', 'status']);
    if (status.isEmpty) {
      status = sale > 0 && sale <= down ? 'সম্পন্ন' : 'সক্রিয়';
    } else {
      status = _displayStatus(status);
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
    c['ProjectName'] = projectName.isEmpty ? 'কিস্তি পণ্য খাত' : projectName;
    c['ContractID'] = id;
    c['contractId'] = id;
    c['Status'] = status;
    c['status'] = status;
    c['StartDate'] = start;
    c['startDate'] = start;
    c['_sortDate'] =
        _pickDate(c, ['StartDate', 'startDate', 'updatedAt', 'createdAt']);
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

  Future<void> _openAddProject() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddInvestmentScreen()),
    );
    _fetchData();
  }

  // সব ইউনিফাইড আইটেম (প্রজেক্ট + কিস্তির পণ্য একসাথে)
  List<Map<String, dynamic>> get _allUnifiedItems {
    final list = <Map<String, dynamic>>[];

    for (final inv in investments) {
      if (inv is Map) {
        final m = Map<String, dynamic>.from(inv);
        list.add({
          'isInstallment': false,
          'id': (m['RowIndex'] ?? '').toString(),
          'projectName': (m['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(),
          'projectKey': (m['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(),
          'sector': (m['Sector'] ?? 'বিনিয়োগ প্রকল্প').toString(),
          'amount': _pickNum(m, ['InvestAmount', 'investAmount']),
          'profit': _pickNum(m, ['ProfitAmount', 'profitAmount']),
          'status': _displayStatus(m['Status']),
          'startDate': (m['StartDate'] ?? '—').toString(),
          'endDate': (m['EndDate'] ?? '—').toString(),
          'raw': m,
        });
      }
    }

    for (final c in installmentContracts) {
      final cost = _pickNum(c, ['CostPrice']);
      final sale = _pickNum(c, ['SalePrice']);
      final profit = (sale - cost) > 0 ? (sale - cost) : 0.0;
      final member = _pickStr(c, ['MemberName']);
      final product = _pickStr(c, ['ProductName']);
      final proj = _pickStr(c, ['ProjectName']);
      list.add({
        'isInstallment': true,
        'id': _pickStr(c, ['ContractID']),
        'projectName': product.isEmpty ? 'কিস্তির পণ্য' : product,
        'projectKey': proj.isEmpty ? 'কিস্তি পণ্য খাত' : proj,
        'sector':
            'কিস্তি • ${member.isEmpty ? 'নাম উল্লেখ নেই' : member} (প্রজেক্ট: ${proj.isEmpty ? '—' : proj})',
        'amount': cost,
        'profit': profit,
        'status': _displayStatus(c['Status']),
        'startDate': _pickStr(c, ['StartDate']),
        'endDate': '${_pickNum(c, ['Months']).toStringAsFixed(0)} মাস',
        'raw': c,
      });
    }

    return list;
  }

  List<String> get _availableProjects {
    final set = <String>{'সব প্রজেক্ট'};
    for (final item in _allUnifiedItems) {
      final key = item['projectKey'].toString().trim();
      if (key.isNotEmpty) set.add(key);
    }
    return set.toList();
  }

  // প্রজেক্ট সিলেক্ট বটম শিট
  void _showProjectSelector() {
    final projects = _availableProjects;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Icon(Icons.filter_list_rounded, color: Color(0xFF5146A5)),
                  SizedBox(width: 8),
                  Text(
                    'প্রজেক্ট সিলেক্ট করুন',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF20233A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.48,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: projects.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final p = projects[i];
                    final isSel = selectedProject == p;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isSel
                              ? const Color(0xFF5146A5)
                              : const Color(0xFFEAE8F5),
                        ),
                      ),
                      tileColor: isSel
                          ? const Color(0xFFF1EEFF)
                          : const Color(0xFFFAF9FE),
                      leading: Icon(
                        p == 'সব প্রজেক্ট'
                            ? Icons.apps_rounded
                            : Icons.business_center_rounded,
                        color: isSel
                            ? const Color(0xFF5146A5)
                            : Colors.black54,
                      ),
                      title: Text(
                        p,
                        style: TextStyle(
                          fontWeight:
                              isSel ? FontWeight.w800 : FontWeight.w600,
                          color: const Color(0xFF20233A),
                        ),
                      ),
                      trailing: isSel
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF5146A5),
                            )
                          : null,
                      onTap: () {
                        setState(() => selectedProject = p);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // অ্যাডমিন লং-প্রেস অ্যাকশন শিট
  void _showAdminActionSheet(Map<String, dynamic> item) {
    final isInstallment = item['isInstallment'] == true;
    final status = _displayStatus(item['status']);
    final active = _isActive(status);
    final title = item['projectName'].toString();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF20233A),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: const Color(0xFFF0EDFF),
                leading: const Icon(
                  Icons.edit_rounded,
                  color: Color(0xFF5146A5),
                ),
                title: const Text(
                  'এডিট করুন',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF5146A5),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openEditDialog(item);
                },
              ),
              const SizedBox(height: 8),
              if (active && !isInstallment)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    tileColor: const Color(0xFFE7F6EE),
                    leading: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: Color(0xFF16865A),
                    ),
                    title: const Text(
                      'প্রজেক্ট সম্পন্ন করুন',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF16865A),
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showCompleteDialog(
                        item['id'].toString(),
                        (item['raw']['ProfitAmount'] ?? '0').toString(),
                      );
                    },
                  ),
                ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: const Color(0xFFFFEBEE),
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red,
                ),
                title: const Text(
                  'ডিলেট করুন',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.red,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDelete(item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // এডিট ডায়ালগ
  void _openEditDialog(Map<String, dynamic> item) {
    final isInstallment = item['isInstallment'] == true;
    final raw = Map<String, dynamic>.from(item['raw'] as Map);

    final titleCtrl = TextEditingController(
      text: isInstallment
          ? _pickStr(raw, ['ProductName'])
          : _pickStr(raw, ['ProjectName']),
    );
    final subCtrl = TextEditingController(
      text: isInstallment
          ? _pickStr(raw, ['MemberName'])
          : _pickStr(raw, ['Sector']),
    );
    final amountCtrl = TextEditingController(
      text: _pickNum(raw, isInstallment ? ['CostPrice'] : ['InvestAmount'])
          .toStringAsFixed(0),
    );
    final profitCtrl = TextEditingController(
      text: isInstallment
          ? ((_pickNum(raw, ['SalePrice']) - _pickNum(raw, ['CostPrice'])) > 0
                  ? (_pickNum(raw, ['SalePrice']) -
                          _pickNum(raw, ['CostPrice']))
                      .toStringAsFixed(0)
                  : '0')
          : _pickNum(raw, ['ProfitAmount']).toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isInstallment ? 'কিস্তি চুক্তি এডিট' : 'প্রজেক্ট এডিট করুন',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF20233A),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: isInstallment ? 'পণ্যের নাম' : 'প্রজেক্টের নাম',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subCtrl,
                decoration: InputDecoration(
                  labelText: isInstallment ? 'ক্রেতার নাম' : 'খাত / বিবরণ',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isInstallment
                      ? 'ক্রয়মূল্য (৳)'
                      : 'বিনিয়োগের পরিমাণ (৳)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: profitCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'সম্ভাব্য লাভ (৳)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5146A5),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('নাম দিন!'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              setState(() => isLoading = true);

              final amountVal = double.tryParse(amountCtrl.text.trim()) ?? 0;
              final profitVal = double.tryParse(profitCtrl.text.trim()) ?? 0;

              Map<String, dynamic> res;
              if (isInstallment) {
                final cost = amountVal;
                final sale = cost + profitVal;
                res = await ApiService.updateContract(
                  contractId: item['id'].toString(),
                  productName: titleCtrl.text.trim(),
                  memberName: subCtrl.text.trim(),
                  costPrice: cost,
                  salePrice: sale,
                );
              } else {
                res = await ApiService.updateInvestment(
                  rowIndex: item['id'].toString(),
                  projectName: titleCtrl.text.trim(),
                  sector: subCtrl.text.trim(),
                  investAmount: amountVal,
                  profitAmount: profitVal,
                );
              }

              if (!mounted) return;
              if (res['status'] == 'success' ||
                  res['message'] == 'Success (302)') {
                await _fetchData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('সফলভাবে আপডেট হয়েছে'),
                    backgroundColor: Color(0xFF16865A),
                  ),
                );
              } else {
                setState(() => isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      (res['message'] ?? 'আপডেট করা যায়নি').toString(),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('সেভ করুন'),
          ),
        ],
      ),
    );
  }

  // 🔥 প্রজেক্ট সম্পূর্ণ করার ডায়ালগ (অরজিনাল অনুযায়ী)
  void _showCompleteDialog(String rowIndex, String currentProfit) {
    final profitController = TextEditingController(
      text: currentProfit != "0" ? currentProfit : "",
    );
    final noteController = TextEditingController();
    final dateController = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "প্রজেক্ট সম্পূর্ণ করুন",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: profitController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "মোট লাভ (৳)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dateController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: "সম্পূর্ণ হওয়ার তারিখ",
                  border: OutlineInputBorder(),
                ),
                onTap: () async {
                  DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    dateController.text =
                        DateFormat('yyyy-MM-dd').format(picked);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                  labelText: "নোট (মেয়াদ, বিবরণ ইত্যাদি)",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("বাতিল"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5146A5),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (profitController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("লাভের পরিমাণ দিন!"),
                    backgroundColor: Colors.red,
                  ),
                );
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

              if (!mounted) return;
              if (res['status'] == "success" ||
                  res['message'] == "Success (302)") {
                await _fetchData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        "প্রজেক্ট সম্পূর্ণ হয়েছে এবং লাভ আয়-তে যুক্ত হয়েছে!"),
                    backgroundColor: Colors.green,
                  ),
                );
              } else {
                setState(() => isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res['message'] ?? "সমস্যা হয়েছে"),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text("সম্পূর্ণ করুন"),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> item) async {
    final isInstallment = item['isInstallment'] == true;
    final title = item['projectName'].toString();
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('ডিলেট করবেন?'),
        content: Text(
          '“$title” ${isInstallment ? 'চুক্তিটি' : 'প্রজেক্টটি'} তালিকা থেকে মুছে যাবে।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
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
    final result = isInstallment
        ? await ApiService.deleteContract(contractId: item['id'].toString())
        : await ApiService.deleteInvestment(rowIndex: item['id'].toString());
    if (!mounted) return;
    if (result['status'] == 'success') {
      await _fetchData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সফলভাবে ডিলেট করা হয়েছে')),
      );
    } else {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((result['message'] ?? 'ডিলেট করা যায়নি').toString()),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allItems = _allUnifiedItems;

    final filteredByProject = allItems.where((item) {
      if (selectedProject == 'সব প্রজেক্ট') return true;
      return item['projectKey'].toString() == selectedProject;
    }).toList();

    final filtered = filteredByProject.where((item) {
      final s = _displayStatus(item['status']);
      if (selectedTab == 'সক্রিয়') return _isActive(s);
      return s == selectedTab;
    }).toList();

    final totalInvestment = filteredByProject.fold<double>(
      0,
      (sum, item) => sum + (item['amount'] as double),
    );
    final totalProfit = filteredByProject.fold<double>(
      0,
      (sum, item) => sum + (item['profit'] as double),
    );
    final activeCount =
        filteredByProject.where((e) => _isActive(e['status'])).length;
    final completedCount = filteredByProject
        .where((e) => _displayStatus(e['status']) == 'সম্পন্ন')
        .length;
    final isAdmin = widget.userRole.trim().toLowerCase() == 'admin';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5FB),
      appBar: AppBar(
        elevation: 0,
        centerTitle: false,
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF3B3486),
        title: const Text(
          'বিনিয়োগ ব্যবস্থাপনা',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
        actions: [
          IconButton(
            onPressed: _fetchData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF5146A5)),
            )
          : RefreshIndicator(
              color: const Color(0xFF5146A5),
              onRefresh: _fetchData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  // ================= প্রিমিয়াম টপ হিরো কার্ড (কালো + ইন্ডিগো মিক্স) =================
                  _buildPremiumHeroCard(
                    totalInvestment: totalInvestment,
                    totalCount: filteredByProject.length,
                    activeCount: activeCount,
                    completedCount: completedCount,
                  ),
                  const SizedBox(height: 13),

                  // ================= সামারি + প্রজেক্ট সিলেক্ট =================
                  Row(
                    children: [
                      Expanded(
                        child: _summaryTile(
                          title: 'মোট সম্ভাব্য লাভ',
                          valueText: '৳ ${_money.format(totalProfit)}',
                          color: const Color(0xFF16865A),
                          icon: Icons.trending_up_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _projectSelectTile(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ================= সেকশন হেডার =================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'বিনিয়োগ প্রজেক্ট',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF20233A),
                          ),
                        ),
                      ),
                      if (isAdmin)
                        TextButton.icon(
                          onPressed: _openAddProject,
                          icon: const Icon(
                            Icons.add_circle_outline,
                            size: 18,
                            color: Color(0xFF5146A5),
                          ),
                          label: const Text(
                            'নতুন প্রজেক্ট',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF5146A5),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // ================= ট্যাব বার =================
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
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
                                color: selected
                                    ? const Color(0xFF5146A5)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Center(
                                child: Text(
                                  tab,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : Colors.black54,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ================= ২ কলামের গ্রিড কার্ড =================
                  if (filtered.isEmpty)
                    _emptyProjects()
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 11,
                        mainAxisSpacing: 11,
                        mainAxisExtent: 174,
                      ),
                      itemBuilder: (context, index) {
                        return _buildGridInvestmentCard(
                          filtered[index],
                          isAdmin,
                        );
                      },
                    ),
                ],
              ),
            ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF5146A5),
              foregroundColor: Colors.white,
              onPressed: _openAddProject,
              icon: const Icon(Icons.add),
              label: const Text('নতুন প্রজেক্ট'),
            )
          : null,
    );
  }

  // ================= প্রিমিয়াম টপ হিরো কার্ড =================
  Widget _buildPremiumHeroCard({
    required double totalInvestment,
    required int totalCount,
    required int activeCount,
    required int completedCount,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF0B0912), // Deep Black
            Color(0xFF1A1530), // Black + Deep Indigo
            Color(0xFF3B3486), // Indigo/Purple Mix
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            Positioned(
              right: -35,
              top: -35,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              left: -25,
              bottom: -45,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF8175D8).withOpacity(0.14),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.12),
                          ),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Colors.white70,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'মোট বিনিয়োগ',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          selectedProject,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '৳ ${_money.format(totalInvestment)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.09),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        _heroMetric('$totalCount', 'মোট বিনিয়োগ'),
                        _heroDivider(),
                        _heroMetric('$activeCount', 'সক্রিয়'),
                        _heroDivider(),
                        _heroMetric('$completedCount', 'সম্পন্ন'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroMetric(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  Widget _heroDivider() => Container(
        width: 1,
        height: 26,
        color: Colors.white.withOpacity(0.18),
      );

  // ================= সামারি টাইল =================
  Widget _summaryTile({
    required String title,
    required String valueText,
    required Color color,
    required IconData icon,
  }) {
    return Container(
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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valueText,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ================= প্রজেক্ট সিলেক্ট টাইল =================
  Widget _projectSelectTile() {
    const color = Color(0xFF3975C6);
    return GestureDetector(
      onTap: _showProjectSelector,
      child: Container(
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
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withOpacity(.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.filter_list_rounded,
                    color: color,
                    size: 18,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: color.withOpacity(.85),
                  size: 19,
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                selectedProject,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'প্রজেক্ট সিলেক্ট',
              style: TextStyle(
                fontSize: 11,
                color: Colors.black54,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyProjects() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.work_outline_rounded,
              size: 42,
              color: Color(0xFFAAA9C5),
            ),
            SizedBox(height: 9),
            Text(
              'এই বিভাগে কোনো প্রজেক্ট নেই',
              style: TextStyle(
                color: Colors.black54,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  // ================= গ্রিড কার্ড =================
  Widget _buildGridInvestmentCard(Map<String, dynamic> item, bool isAdmin) {
    final status = _displayStatus(item['status']);
    final active = _isActive(status);
    final isInstallment = item['isInstallment'] == true;
    final amount = item['amount'] as double;
    final profit = item['profit'] as double;
    final title = item['projectName'].toString();
    final sector = item['sector'].toString();
    final startDate = item['startDate'].toString();
    final endDate = item['endDate'].toString();

    final accentColor = isInstallment
        ? const Color(0xFF1B4F9C)
        : const Color(0xFF5146A5);
    final accentBg = isInstallment
        ? const Color(0xFFE8F0FF)
        : const Color(0xFFF0EDFF);

    return GestureDetector(
      onLongPress: isAdmin ? () => _showAdminActionSheet(item) : null,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            // আগের মতো সাদা + হালকা পার্পল মিক্স
            colors: [Color(0xFFFFFFFF), Color(0xFFF7F4FF)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4D9FF)),
          boxShadow: [
            BoxShadow(
              color: CardPalette.cardShadow,
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: accentBg,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              isInstallment
                                  ? Icons.shopping_bag_rounded
                                  : Icons.business_center_rounded,
                              color: accentColor,
                              size: 15,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? CardPalette.depositBg
                                  : const Color(0xFFEDEBFA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              status, // সবসময় "সক্রিয়" দেখাবে
                              style: TextStyle(
                                color: active
                                    ? const Color(0xFF16865A)
                                    : const Color(0xFF5146A5),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: Color(0xFF20233A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sector,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // মেট্রিক বক্স: সাদা + হালকা মিক্স (আগের ক্লিন লুক)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFEAE4F8),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'বিনিয়োগ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      color: Colors.black54,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '৳ ${_money.format(amount)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 24,
                              color: const Color(0xFFE8E6F4),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'সম্ভাব্য লাভ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      color: Colors.black54,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '৳ ${_money.format(profit)}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF16865A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // নিচের ফুটার: পার্পল মিক্স
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      CardPalette.footerStart,
                      CardPalette.footerEnd,
                    ],
                  ),
                  border: Border(
                    top: BorderSide(color: CardPalette.dividerColor),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$startDate → $endDate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: CardPalette.headerMiddle,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isAdmin)
                      const Icon(
                        Icons.touch_app_rounded,
                        size: 12,
                        color: CardPalette.headerStart,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}