import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../app_state.dart';
import 'advanced_features_screen.dart';
import '../l10n/app_localizations.dart';
import 'members_screen.dart';
import 'add_member_screen.dart';
import 'more_screen.dart';
import 'add_transaction_screen.dart';
import 'collection_screen.dart';
import 'constitution_screen.dart';
import 'late_fee_screen.dart';
import 'meeting_screen.dart';
import 'due_list_screen.dart';
import 'report_screen.dart';
import 'salary_screen.dart';
import 'transaction_list_screen.dart';
import 'investment_screen.dart';
import 'installment_product_screen.dart';
import 'committee_screen.dart';
import 'notice_screen.dart';
import 'bank_screen.dart';
import 'app_settings_screen.dart';
import 'entrepreneur_settings_screen.dart';
import 'video_tutorial_screen.dart';
import 'guide_screen.dart';
import 'transaction_history_screen.dart';
import 'financial_management_screen.dart';
import 'loss_project_screen.dart';
import '../services/loss_project_service.dart';
import '../services/stock_service.dart';
import '../services/dealership_service.dart';
import '../services/online_business_service.dart';
import 'pledge_documents_screen.dart';
// ১. Import যোগ করুন — অন্য screen import-এর পাশে:
import 'stock_screen.dart';
import 'dealership_dashboard_page.dart';
import 'online_business_page.dart';
import 'qard_hasan_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final GlobalKey<HomeContentState> _homeKey =
      GlobalKey<HomeContentState>();

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeContent(key: _homeKey),
      const MembersScreen(),
      const CollectionScreen(),
      const ReportScreen(),
      const MoreScreen(),
    ];

    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(
                color: Color(0xFF142F52),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    "বিনিয়োগ উদ্যোক্তা",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    "সব হিসাব এক অ্যাপে",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet, color: Color(0xFF142F52)),
              title: const Text("আর্থিক ব্যবস্থাপনা"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (c) => const FinancialManagementScreen()));
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.calendar_month,
                color: Color(0xFF142F52),
              ),
              title: const Text("সভা (মিটিং)"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const MeetingScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.money_off,
                color: Colors.red,
              ),
              title: const Text("বিলম্ব ফী"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const LateFeeScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined, color: Color(0xFFD0A522)),
              title: const Text("অঙ্গীকারনামা"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (c) => const PledgeDocumentsScreen()));
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.menu_book,
                color: Colors.blue,
              ),
              title: const Text("গঠনতন্ত্র"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const ConstitutionScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      body: SafeArea(
        // IndexedStack keeps each tab alive; switching tabs no longer
        // destroys its State or triggers initState/API reloads.
        child: IndexedStack(
          index: _selectedIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == _selectedIndex) return;
          setState(() => _selectedIndex = index);
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: AppLocalizations.of(context).home),
          NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people_rounded), label: AppLocalizations.of(context).members),
          NavigationDestination(icon: const Icon(Icons.account_balance_wallet_outlined), selectedIcon: const Icon(Icons.account_balance_wallet), label: AppLocalizations.of(context).collection),
          NavigationDestination(icon: const Icon(Icons.bar_chart_outlined), selectedIcon: const Icon(Icons.bar_chart), label: AppLocalizations.of(context).reports),
          NavigationDestination(icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view_rounded), label: AppLocalizations.of(context).more),
        ],
      ),
    );
  }
}

class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => HomeContentState();
}

class HomeContentState extends State<HomeContent> {
  String userName = "Admin";
  String userRole = "Member";

  bool _isLoadingStats = true;
  bool _isBalanceVisible = false;

  double totalAssets = 0.0;
  double totalSavings = 0.0;
  double totalDepositAmount = 0.0;
  double totalExpenseAmount = 0.0;
  double totalIncomeAmount = 0.0;
  double totalCollection = 0.0;
  List<CollectionItem> _collectionItems = [];

  Timer? _balanceTimer;

  String _profilePicUrl = '';

  ImageProvider? get _profileImageProvider {
    final value = _profilePicUrl.trim();
    if (value.isEmpty) return null;
    if (value.startsWith('data:image/')) {
      try { return MemoryImage(base64Decode(value.substring(value.indexOf(',') + 1))); } catch (_) { return null; }
    }
    return NetworkImage(value);
  }
  String _userPhone = '';

  double cashInHand = 0.0;
  double totalInvestment = 0.0;
  double todayDeposit = 0.0;
  double todayExpense = 0.0;
  double thisMonthCollection = 0.0;

  int totalTransactions = 0;
  int pendingMembersCount = 0;
  bool _hasOwnPendingDeposit = false;

  List<dynamic> recentTransactions = [];
  String _recentTypeFilter = 'সব';
  String _recentPeriodFilter = 'সাম্প্রতিক ৭ দিন';

  List<dynamic> recentInvestments = [];

  // Admin Permission Check
  bool get isAdmin =>
      userRole.trim().toLowerCase() == 'admin';

  @override
  void initState() {
    super.initState();
    _loadUser();
    fetchDashboardData();
  }

  @override
  void dispose() {
    _balanceTimer?.cancel();
    super.dispose();
  }

  void _loadUser() async {
    SharedPreferences prefs =
        await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      userName = prefs.getString('userName') ?? "User";
      userRole = prefs.getString('userRole') ?? "Member";
      _userPhone = prefs.getString('userPhone') ?? '';
      _profilePicUrl = prefs.getString('userPic') ?? '';
    });
    _refreshOwnProfilePhoto();
  }

  Future<void> _refreshOwnProfilePhoto() async {
    if (_userPhone.isEmpty) return;
    try {
      final result = await ApiService.getAllMembers();
      if (result is! List) return;
      String clean(String v) => v.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^880'), '').replaceFirst(RegExp(r'^0'), '');
      final me = result.cast<dynamic>().whereType<Map>().firstWhere((m) => clean('${m['Phone'] ?? ''}') == clean(_userPhone), orElse: () => <String,dynamic>{});
      final url = (me['ProfilePicUrl'] ?? '').toString();
      if (url.isNotEmpty && mounted) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userPic', url);
        setState(() => _profilePicUrl = url.startsWith('data:image/') ? url : (url.contains('?') ? '$url&t=${DateTime.now().millisecondsSinceEpoch}' : '$url?t=${DateTime.now().millisecondsSinceEpoch}'));
      }
    } catch (_) {}
  }

  void _toggleBalance() {
    setState(() => _isBalanceVisible = true);

    _balanceTimer?.cancel();

    _balanceTimer = Timer(
      const Duration(seconds: 10),
      () {
        if (mounted) {
          setState(() => _isBalanceVisible = false);
        }
      },
    );
  }

  String getGreeting() {
    var hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) return "শুভ সকাল";
    if (hour >= 12 && hour < 16) return "শুভ দুপুর";
    if (hour >= 16 && hour < 18) return "শুভ বিকাল";
    if (hour >= 18 && hour < 20) return "শুভ সন্ধ্যা";

    return "শুভ রাত্রি";
  }

  String _bengaliMonthName(DateTime date) {
    const months = <String>[
      'জানুয়ারি',
      'ফেব্রুয়ারি',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টেম্বর',
      'অক্টোবর',
      'নভেম্বর',
      'ডিসেম্বর',
    ];
    return months[date.month - 1];
  }

  // Recent transaction date parser supports API ISO dates and display-style dates.
  DateTime? _parseRecentTransactionDate(dynamic tx) {
    final raw = (tx is Map ? tx['Date'] : null)?.toString().trim() ?? '';
    if (raw.isEmpty || raw.toLowerCase() == 'null') return null;

    final isoDate = DateTime.tryParse(raw);
    if (isoDate != null) return isoDate;

    const patterns = [
      'yyyy-MM-dd HH:mm:ss',
      'yyyy-MM-dd HH:mm',
      'dd MMM, yyyy • hh:mm a',
      'dd MMM yyyy • hh:mm a',
      'dd MMM, yyyy hh:mm a',
      'dd MMM yyyy hh:mm a',
      'dd/MM/yyyy',
      'dd-MM-yyyy',
    ];

    for (final pattern in patterns) {
      try {
        return DateFormat(pattern, 'en').parseStrict(raw);
      } catch (_) {
        // Try the next known date format.
      }
    }
    return null;
  }

  // ================= DASHBOARD DATA =================

  Future<void> fetchDashboardData({bool forceRefresh = false}) async {
    if (!mounted) return;

    if (forceRefresh) {
      ApiService.clearCache();
      setState(() => _isLoadingStats = true);
    } else if (recentTransactions.isEmpty && recentInvestments.isEmpty) {
      setState(() => _isLoadingStats = true);
    }

    try {
      final results = await Future.wait<dynamic>([
        ApiService.getTransactions(),
        ApiService.getAllMembers(),
        ApiService.getInvestments().catchError((_) => null),
        ApiService.getInstallmentData().catchError((_) => null),
        LossProjectService.load(),
        (() async {
          try {
            return await StockService.loadAll(forceRefresh: forceRefresh);
          } catch (_) {
            // Stock is admin-only in the current backend; a stock load failure
            // must never block the rest of the dashboard.
            return null;
          }
        })(),
        DealershipService.loadAll().catchError((_) => <String, List<Map<String, dynamic>>>{}),
        OnlineBusinessService.loadAll().catchError((_) => <String, List<Map<String, dynamic>>>{}),
      ]);
      final response = results[0];
      final membersRes = results[1];
      final investmentsRes = results[2];
      final installmentRes = results[3];
      final lossRows = results[4] is List ? (results[4] as List).whereType<Map<String, dynamic>>().toList() : <Map<String, dynamic>>[];
      final stockData = results[5];
      final dealershipData = results[6];
      final onlineBusinessData = results[7];

      if (!mounted) return;

      // Normalize all investment sources into one list. The source pages and
      // their records remain unchanged; this is only a dashboard presentation.
      final combinedInvestments = <Map<String, dynamic>>[];
      if (investmentsRes is List) {
        for (final raw in investmentsRes) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          item['_sourceKind'] = 'project';
          item['_sortDate'] = item['StartDate'] ?? item['Date'];
          combinedInvestments.add(item);
        }
      }

      if (installmentRes is Map && installmentRes['contracts'] is List) {
        final payments = installmentRes['payments'] is List
            ? installmentRes['payments'] as List
            : const <dynamic>[];
        String _cStr(Map c, List<String> keys) {
          for (final k in keys) {
            final v = c[k];
            if (v != null && v.toString().trim().isNotEmpty) {
              return v.toString().trim();
            }
          }
          return '';
        }
        double _cNum(Map c, List<String> keys) {
          for (final k in keys) {
            final v = c[k];
            if (v == null) continue;
            final n = double.tryParse(v.toString().replaceAll(',', '').trim());
            if (n != null) return n;
          }
          return 0;
        }
        for (final raw in installmentRes['contracts'] as List) {
          if (raw is! Map) continue;
          final contract = Map<String, dynamic>.from(raw);
          final contractId = _cStr(contract, [
            'ContractID',
            'contractId',
            'id',
            'ID',
          ]);
          final paid = payments.where((payment) {
            if (payment is! Map) return false;
            final pid = (payment['ContractID'] ??
                    payment['contractId'] ??
                    '')
                .toString();
            return pid.isNotEmpty && pid == contractId;
          }).fold<double>(
            0,
            (sum, payment) =>
                sum +
                (double.tryParse(
                      '${(payment as Map)['Amount'] ?? payment['amount'] ?? 0}'
                          .replaceAll(',', ''),
                    ) ??
                    0),
          );
          final cost = _cNum(contract, ['CostPrice', 'costPrice', 'cost']);
          final sale = _cNum(contract, ['SalePrice', 'salePrice', 'sale']);
          final down = _cNum(contract, ['DownPayment', 'downPayment', 'down']);
          final memberName = _cStr(contract, [
            'MemberName',
            'memberName',
            'CustomerName',
            'customerName',
            'name',
            'Name',
          ]);
          final productName = _cStr(contract, [
            'ProductName',
            'productName',
            'product',
            'Product',
          ]);
          final startDate = _cStr(contract, [
            'StartDate',
            'startDate',
            'Date',
            'date',
            'createdAt',
          ]);
          var status = _cStr(contract, ['Status', 'status']);
          if (status.isEmpty) {
            status = sale > 0 && sale <= (down + paid) ? 'সম্পন্ন' : 'সক্রিয়';
          } else {
            final s = status.toLowerCase();
            if (s == 'active' || s == 'running' || s == 'open') {
              status = 'সক্রিয়';
            } else if (s == 'completed' || s == 'done' || s == 'paid') {
              status = 'সম্পন্ন';
            } else if (s == 'cancelled' || s == 'canceled') {
              status = 'বাতিল';
            }
          }
          combinedInvestments.add({
            'ProjectName': productName.isEmpty ? 'কিস্তিতে পণ্য' : productName,
            'Sector':
                'কিস্তিতে পণ্য • ${memberName.isEmpty ? 'ক্রেতা উল্লেখ নেই' : memberName}',
            'InvestAmount': cost,
            'Status': status,
            'Date': startDate,
            '_sortDate': startDate,
            '_sourceKind': 'installment',
            '_sourceId': contractId,
          });
        }
      }

      if (stockData != null) {
        for (final transaction in stockData.transactions) {
          if (transaction.type.toLowerCase() != 'purchase' ||
              transaction.status.toLowerCase() == 'cancelled' ||
              transaction.status.toLowerCase() == 'canceled') continue;
          combinedInvestments.add({
            'ProjectName': transaction.lines.isNotEmpty
                ? transaction.lines.map((line) => line.productName).where((name) => name.isNotEmpty).take(2).join(', ')
                : (transaction.referenceNumber.isNotEmpty ? transaction.referenceNumber : 'স্টক ক্রয়'),
            'Sector': 'স্টক • ${transaction.partyName.isNotEmpty ? transaction.partyName : 'সরবরাহকারী উল্লেখ নেই'}',
            'InvestAmount': transaction.totalAmount,
            'Status': transaction.paymentStatus == 'Paid' ? 'পরিশোধিত' : 'চলমান',
            'Date': transaction.date.toIso8601String(),
            '_sortDate': transaction.date.toIso8601String(),
            '_sourceKind': 'stock',
            '_sourceId': transaction.id,
          });
        }
      }

      combinedInvestments.sort((a, b) {
        final da = DateTime.tryParse('${a['_sortDate'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0);
        final db = DateTime.tryParse('${b['_sortDate'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da);
      });
      recentInvestments = combinedInvestments.take(3).toList();

      // হোম স্ক্রিনের মোট বিনিয়োগে শুধু চলমান প্রজেক্ট ও কিস্তির মূলধন গণনা হবে।
      // সম্পন্ন/বাতিল প্রজেক্ট বিনিয়োগ পেজের ইতিহাসে থাকবে, কিন্তু এখানে যোগ হবে না।
      // স্টক ক্রয়ের আগের হিসাব অপরিবর্তিত রাখা হয়েছে।
      final tempTotalInvestment = combinedInvestments.fold<double>(0, (sum, item) {
        final sourceKind = (item['_sourceKind'] ?? '').toString();
        final status = (item['Status'] ?? '').toString().trim().toLowerCase();
        final isActiveInvestment = status == 'সক্রিয়' || status == 'সক্রিয়' || status == 'চলমান';
        final isCancelled = status == 'বাতিল' || status == 'cancelled' || status == 'canceled';
        final isCompleted = status == 'সম্পন্ন' || status == 'completed' || status == 'পরিশোধিত';

        // হোমে শুধু চলমান বিনিয়োগ; সম্পন্ন/বাতিল বাদ।
        if (sourceKind == 'project' || sourceKind == 'installment') {
          if (!isActiveInvestment) return sum;
        } else if (sourceKind == 'stock') {
          if (isCancelled || isCompleted) return sum;
        } else if (!isActiveInvestment) {
          return sum;
        }

        final amount = double.tryParse(
          '${item['InvestAmount'] ?? 0}'.replaceAll(',', ''),
        ) ?? 0;
        return sum + amount;
      });

      // Transaction API ব্যর্থ হলেও অন্য মডিউলগুলোর আদায় হিসাব চলবে।
      // API response List না হলে মূল লেজার খালি ধরা হবে; dashboard বন্ধ হবে না।
      final responseRows = response is List ? response : <dynamic>[];
      {
        double tempTodayDeposit = 0.0;
        double tempTodayExpense = 0.0;
        double tempMonthCollection = 0.0;

        // শুধু Paid লেনদেন গণনা হবে
        int tempTotalTx = responseRows.where((tx) {
          String status =
              tx['Status']?.toString().trim() ?? 'Paid';
          return status == 'Paid';
        }).length;

        List<dynamic> tempRecent = [];

        double tempTotalAssets = 0.0;
        double tempTotalSavings = 0.0;
        double tempTotalDepositAmount = 0.0;
        double tempTotalExpenseAmount = 0.0;
        double tempTotalIncomeAmount = 0.0;

        String todayDate =
            DateFormat('yyyy-MM-dd').format(DateTime.now());

        String currentMonth =
            DateFormat('yyyy-MM').format(DateTime.now());

        List<String> membersWhoPaid = [];

        for (var tx in responseRows) {
          String type = tx['Type'].toString().trim();

          double amount =
              double.tryParse(tx['Amount'].toString().replaceAll(',', '').trim()) ?? 0.0;

          String fullDateStr =
              tx['Date'].toString().trim();

          String formattedTxDate =
              fullDateStr.length >= 10
                  ? fullDateStr.substring(0, 10)
                  : fullDateStr;

          String status =
              tx['Status']?.toString().trim() ?? 'Paid';

          String txMemberName =
              tx['MemberName'].toString().trim().toLowerCase();

          final isPaid = status.toLowerCase() == 'paid' || status == 'পরিশোধিত';
          if (isPaid) {
            if (type == 'জমা') {
              tempTotalSavings += amount;
              tempTotalDepositAmount += amount;
            }
            if (type == 'খরচ') tempTotalExpenseAmount += amount;
            if (type == 'আয়') tempTotalIncomeAmount += amount;

            if (type == 'জমা' || type == 'আয়' || type == 'বিলম্ব ফী') {
              tempTotalAssets += amount;
            } else if (type == 'বিনিয়োগ' || type == 'খরচ') {
              tempTotalAssets -= amount;
            }
          }

          if (formattedTxDate == todayDate &&
              status == 'Paid') {
            if (type == 'জমা') {
              tempTodayDeposit += amount;
            }

            if (type == 'খরচ') {
              tempTodayExpense += amount;
            }
          }

          if (formattedTxDate.contains(currentMonth) &&
              type == 'জমা' &&
              status == 'Paid') {
            tempMonthCollection += amount;
            membersWhoPaid.add(txMemberName);
          }
        }

        // কিস্তিতে পণ্যের সম্ভাব্য নিট মুনাফা (মোট মুনাফা - ব্যবসায়িক ব্যয়)
        // এবং লোকাল Loss Project-এর নিট ক্ষতি মোট সম্পদে একবারই সমন্বয় হবে।
        double installmentNetProfit = 0;
        if (installmentRes is Map && installmentRes['error'] == null) {
          final contracts = (installmentRes['contracts'] as List? ?? []);
          final expenses = (installmentRes['expenses'] as List? ?? []);
          final grossProfit = contracts.fold<double>(0, (sum, item) {
            if (item is! Map) return sum;
            final sale = double.tryParse((item['SalePrice'] ?? '0').toString().replaceAll(',', '')) ?? 0;
            final cost = double.tryParse((item['CostPrice'] ?? '0').toString().replaceAll(',', '')) ?? 0;
            return sum + sale - cost;
          });
          final installmentExpenses = expenses.fold<double>(0, (sum, item) {
            if (item is! Map) return sum;
            return sum + (double.tryParse((item['Amount'] ?? '0').toString().replaceAll(',', '')) ?? 0);
          });
          installmentNetProfit = grossProfit - installmentExpenses;
        }
        final localNetLoss = LossProjectService.netLoss(lossRows);
        tempTotalAssets += installmentNetProfit - localNetLoss;

        String _normName(String value) =>
            value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

        final paidNameSet = membersWhoPaid.map(_normName).where((e) => e.isNotEmpty).toSet();

        int tempPendingCount = 0;
        bool tempOwnPending = false;
        final myName = _normName(userName);
        final myPhoneDigits = _userPhone.replaceAll(RegExp(r'\D'), '');

        if (membersRes is List) {
          for (var mem in membersRes) {
            if (mem is! Map) continue;
            final status = (mem['Status'] ?? mem['status'] ?? 'Active')
                .toString()
                .trim()
                .toLowerCase();
            if (status == 'inactive' || status == 'নিষ্ক্রিয়' || status == 'নিষ্ক্রিয়' || status == 'disabled') {
              continue;
            }

            final mName = _normName((mem['Name'] ?? mem['name'] ?? '').toString());
            if (mName.isEmpty) continue;

            final memberPhone = (mem['Phone'] ?? mem['phone'] ?? '')
                .toString()
                .replaceAll(RegExp(r'\D'), '');

            final hasPaid = paidNameSet.contains(mName);
            if (!hasPaid) {
              tempPendingCount++;
            }

            final isMe = (myName.isNotEmpty && mName == myName) ||
                (myPhoneDigits.isNotEmpty &&
                    memberPhone.isNotEmpty &&
                    (memberPhone == myPhoneDigits ||
                        memberPhone.endsWith(myPhoneDigits) ||
                        myPhoneDigits.endsWith(memberPhone)));
            if (isMe && !hasPaid) {
              tempOwnPending = true;
            }
          }
        } else if (myName.isNotEmpty && !paidNameSet.contains(myName)) {
          // মেম্বার তালিকা না পেলে নাম দিয়ে নিজের বকেয়া আন্দাজ।
          tempOwnPending = true;
        }

        // 🔥 এখানে আপনার দেওয়া নতুন কোডটি বসানো হয়েছে 🔥
        // শুধুমাত্র Paid (সফল) লেনদেনগুলো ফিল্টার করে সাম্প্রতিক লেনদেন দেখানো হবে
        List<dynamic> paidTransactions = responseRows.where((tx) {
          String status = tx['Status']?.toString().trim() ?? 'Paid';
          return status == 'Paid';
        }).toList();

        // Keep the newest successful transactions for the dashboard filters.
        // This changes only the dashboard preview list, not the transaction records.
        paidTransactions.sort((a, b) {
          final dateA = _parseRecentTransactionDate(a) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final dateB = _parseRecentTransactionDate(b) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return dateB.compareTo(dateA);
        });
        tempRecent = paidTransactions.take(100).toList();
        // 🔥 সাম্প্রতিক লেনদেনের ডেটা প্রস্তুত 🔥

        // কিস্তিতে পণ্য: শুধু চলমান/সক্রিয় চুক্তির ডাউনপেমেন্ট + কিস্তি আদায় মোট আদায়ে যোগ হবে।
        // সম্পন্ন/বাতিল চুক্তির আদায় হোম মোট থেকে বাদ — নইলে অবশিষ্ট জমা ডাবল-কাউন্ট হয়।
        double _readAmt(dynamic item) {
          if (item is! Map) return 0;
          return double.tryParse(
                '${item['amount'] ?? item['Amount'] ?? 0}'.replaceAll(',', '').trim(),
              ) ?? 0;
        }
        bool _isActiveContractStatus(dynamic status) {
          final s = (status ?? '').toString().trim().toLowerCase();
          if (s.isEmpty) return true;
          if (s == 'সম্পন্ন' || s == 'বাতিল' || s == 'cancelled' || s == 'canceled' || s == 'completed') {
            return false;
          }
          return true;
        }
        final installmentPayments = installmentRes is Map && installmentRes['payments'] is List
            ? installmentRes['payments'] as List
            : const <dynamic>[];
        final contractsList = installmentRes is Map && installmentRes['contracts'] is List
            ? installmentRes['contracts'] as List
            : const <dynamic>[];
        final activeContractIds = <String>{};
        double downPaymentCollected = 0;
        for (final item in contractsList) {
          if (item is! Map) continue;
          final status = item['Status'] ?? item['status'];
          final paidOnContract = installmentPayments.where((payment) {
            if (payment is! Map) return false;
            final cid = (payment['ContractID'] ?? payment['contractId'] ?? '').toString();
            final id = (item['ContractID'] ?? item['contractId'] ?? item['id'] ?? '').toString();
            return cid.isNotEmpty && cid == id;
          }).fold<double>(0, (sum, payment) => sum + _readAmt(payment));
          final sale = double.tryParse('${item['SalePrice'] ?? item['salePrice'] ?? 0}'.replaceAll(',', '')) ?? 0;
          final down = double.tryParse('${item['downPayment'] ?? item['DownPayment'] ?? 0}'.replaceAll(',', '').trim()) ?? 0;
          final inferredDone = sale > 0 && sale <= (down + paidOnContract);
          final active = _isActiveContractStatus(status) && !inferredDone;
          if (!active) continue;
          final id = (item['ContractID'] ?? item['contractId'] ?? item['id'] ?? '').toString();
          if (id.isNotEmpty) activeContractIds.add(id);
          downPaymentCollected += down;
        }
        final paymentsCollected = installmentPayments.fold<double>(0, (sum, item) {
          if (item is! Map) return sum;
          final cid = (item['ContractID'] ?? item['contractId'] ?? '').toString();
          if (cid.isEmpty || !activeContractIds.contains(cid)) return sum;
          return sum + _readAmt(item);
        });
        final tempInstallmentCollected = paymentsCollected + downPaymentCollected;

        double readCollectionAmount(dynamic value) =>
            double.tryParse('${value ?? 0}'.replaceAll(',', '').trim()) ?? 0;

        // প্রতিটি ব্যবসায়িক মডিউলের প্রকৃত আদায় তার নিজস্ব সংরক্ষিত paidAmount থেকে।
        // paidAmount-এ প্রথম জমা ও পরবর্তী পেমেন্ট দুটোই অন্তর্ভুক্ত থাকে।
        // স্টক: শুধু চলমান (পূর্ণ পরিশোধিত নয়) বিক্রয়ের আদায়।
        final stockCollected = stockData is StockData
            ? stockData.transactions
                .where((e) => e.type.trim().toLowerCase() == 'sale' &&
                    e.paymentStatus.toString().trim().toLowerCase() != 'paid')
                .fold<double>(0, (sum, e) => sum + e.paidAmount)
            : 0.0;
        final dealershipTrades = dealershipData is Map && dealershipData['transactions'] is List
            ? dealershipData['transactions'] as List
            : const <dynamic>[];
        final dealershipCollected = dealershipTrades.where((e) {
          if (e is! Map) return false;
          final type = (e['type'] ?? '').toString().trim();
          if (!(type == 'বিক্রয়' || type == 'ক্রয় ফেরত')) return false;
          final payStatus = (e['paymentStatus'] ?? e['PaymentStatus'] ?? e['status'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          // পূর্ণ পরিশোধিত লেনদেনের আদায় চলমান মোট থেকে বাদ
          return payStatus != 'paid' && payStatus != 'পরিশোধিত';
        }).fold<double>(0, (sum, e) =>
            sum + readCollectionAmount((e as Map)['paidAmount']));

        final onlineOrders = onlineBusinessData is Map && onlineBusinessData['orders'] is List
            ? onlineBusinessData['orders'] as List
            : const <dynamic>[];
        final onlineCollected = onlineOrders.where((e) {
          if (e is! Map) return false;
          final type = (e['type'] ?? '').toString().trim();
          if (!(type == 'বিক্রয়' || type == 'ক্রয় ফেরত')) return false;
          final payStatus = (e['paymentStatus'] ?? e['PaymentStatus'] ?? e['status'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          return payStatus != 'paid' && payStatus != 'পরিশোধিত';
        }).fold<double>(0, (sum, e) =>
            sum + readCollectionAmount((e as Map)['paidAmount']));

        final collectionTotals = <String, double>{
          'মুরাবাহা পদ্ধতি': tempInstallmentCollected,
          'স্টক ব্যবসা': stockCollected,
          'ডিলারশিপ': dealershipCollected,
          'অনলাইন ব্যবসা': onlineCollected,
          'অন্যান্য আদায়': 0,
        };

        // কেন্দ্রীয় লেজারের অন্যান্য Paid আয়; আলাদা মডিউলের আদায় পুনরায় গণনা নয়।
        {
          for (final row in responseRows) {
            if (row is! Map) continue;
            final status = (row['Status'] ?? row['status'] ?? 'Paid')
                .toString().trim().toLowerCase();
            if (status != 'paid' && status != 'পরিশোধিত') continue;
            final type = (row['Type'] ?? row['type'] ?? '')
                .toString().trim().toLowerCase();
            if (!(type.contains('আয়') || type.contains('আয়') || type == 'income')) continue;
            final note = (row['Note'] ?? row['note'] ?? '').toString().toLowerCase();
            final source = (row['Source'] ?? row['source'] ?? '').toString().toLowerCase();
            if (note.contains('মুরাবাহা') || note.contains('কিস্তি') ||
                source.contains('installment') || source.contains('stock') ||
                source.contains('dealership') || source.contains('online_business') ||
                note.contains('স্টক') || note.contains('ডিলারশিপ') ||
                note.contains('অনলাইন ব্যবসা')) continue;
            final amount = readCollectionAmount(row['Amount'] ?? row['amount']);
            if (amount > 0) {
              collectionTotals['অন্যান্য আদায়'] =
                  (collectionTotals['অন্যান্য আদায়'] ?? 0) + amount;
            }
          }
        }
        final tempCollectionItems = <CollectionItem>[
          CollectionItem(title: 'মুরাবাহা পদ্ধতি', amount: collectionTotals['মুরাবাহা পদ্ধতি'] ?? 0, icon: Icons.shopping_bag_rounded, color: const Color(0xFF1769AA), tint: const Color(0xFFE3EEFB), onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => InstallmentProductScreen(userRole: userRole)));
            if (mounted) fetchDashboardData(forceRefresh: true);
          }),
          CollectionItem(title: 'স্টক ব্যবসা', amount: collectionTotals['স্টক ব্যবসা'] ?? 0, icon: Icons.inventory_2_rounded, color: const Color(0xFF6845B5), tint: const Color(0xFFEDE7FA), onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => StockScreen(userRole: userRole)));
            if (mounted) fetchDashboardData(forceRefresh: true);
          }),
          CollectionItem(title: 'ডিলারশিপ', amount: collectionTotals['ডিলারশিপ'] ?? 0, icon: Icons.storefront_rounded, color: const Color(0xFFB94A25), tint: const Color(0xFFFFE9E1), onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => DealershipDashboardPage(isAdmin: isAdmin, userName: userName)));
            if (mounted) fetchDashboardData(forceRefresh: true);
          }),
          CollectionItem(title: 'অনলাইন ব্যবসা', amount: collectionTotals['অনলাইন ব্যবসা'] ?? 0, icon: Icons.language_rounded, color: const Color(0xFF2456A6), tint: const Color(0xFFE5EDFC), onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => OnlineBusinessPage(isAdmin: isAdmin, businessName: 'অনলাইন ব্যবসা', userName: userName)));
            if (mounted) fetchDashboardData(forceRefresh: true);
          }),
          CollectionItem(title: 'অন্যান্য আদায়', amount: collectionTotals['অন্যান্য আদায়'] ?? 0, icon: Icons.payments_rounded, color: const Color(0xFF14805B), tint: const Color(0xFFE1F4EC), onTap: () => _openHomeAction('আয়')),
        ];
        final tempTotalCollection = tempCollectionItems.fold<double>(0, (sum, item) => sum + item.amount);

        // অবশিষ্ট জমা = মোট সঞ্চয় - চলমান মোট বিনিয়োগ + সব মডিউলের মোট আদায় - মোট খরচ।
        final tempCashInHand = tempTotalSavings - tempTotalInvestment + tempTotalCollection - tempTotalExpenseAmount;

        setState(() {
          cashInHand = tempCashInHand;
          totalInvestment = tempTotalInvestment;
          totalSavings = tempTotalSavings;
          totalDepositAmount = tempTotalDepositAmount;
          totalExpenseAmount = tempTotalExpenseAmount;
          totalIncomeAmount = tempTotalIncomeAmount;
          totalCollection = tempTotalCollection;
          _collectionItems = tempCollectionItems;
          todayDeposit = tempTodayDeposit;
          todayExpense = tempTodayExpense;
          thisMonthCollection = tempMonthCollection;
          totalTransactions = tempTotalTx;
          pendingMembersCount = tempPendingCount;
          _hasOwnPendingDeposit = tempOwnPending;
          recentTransactions = tempRecent;
          totalAssets = tempTotalSavings;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }

      debugPrint("Dashboard Error: $e");
    }
  }

  Widget _buildRecentInvestments(bool isDark) {
    if (_isLoadingStats && recentInvestments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (recentInvestments.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 15),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2B) : const Color(0xFFF6F8FC),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          'এখনো কোনো বিনিয়োগের তথ্য পাওয়া যায়নি',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isDark ? Colors.white60 : const Color(0xFF5B6577),
            fontSize: 13,
          ),
        ),
      );
    }

    final sliderItems = recentInvestments.take(3).map((investment) {
      final sourceKind = (investment['_sourceKind'] ?? 'project').toString();
      final sector = (investment['Sector'] ?? '').toString();
      final personName = sector.contains(' • ')
          ? sector.split(' • ').skip(1).join(' • ').trim()
          : (sector.isNotEmpty ? sector : 'তথ্য উল্লেখ নেই');
      final sourceLabel = sourceKind == 'stock'
          ? 'স্টক বিনিয়োগ'
          : sourceKind == 'installment'
              ? 'কিস্তিতে পণ্য'
              : 'বিনিয়োগ প্রজেক্ট';
      final amount = double.tryParse(
            '${investment['InvestAmount'] ?? 0}'.replaceAll(',', ''),
          ) ??
          0;

      return RecentInvestment(
        title: (investment['ProjectName'] ?? 'নাম উল্লেখ নেই').toString(),
        personName: personName,
        typeLabel: sourceLabel,
        amount: '৳ ${NumberFormat('#,##0.##').format(amount)}',
        statusLabel: (investment['Status'] ?? 'চলমান').toString(),
      );
    }).toList();

    return RecentInvestmentsSlider(
      items: sliderItems,
      onSeeAll: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => InvestmentScreen(userRole: userRole),
        ),
      ),
    );
  }

  // ================= BUILD =================

  List<dynamic> get _filteredRecentTransactions {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);

    return recentTransactions.where((tx) {
      final rawType = (tx is Map ? tx['Type'] : null)?.toString().trim() ?? '';
      final normalizedType = rawType.replaceAll('য়', 'য়');
      final selectedType = _recentTypeFilter.replaceAll('য়', 'য়');

      if (_recentTypeFilter != 'সব' && normalizedType != selectedType) {
        return false;
      }

      if (_recentPeriodFilter != 'সব সময়') {
        final date = _parseRecentTransactionDate(tx);
        if (date == null) return false;

        final days = _recentPeriodFilter == 'সাম্প্রতিক ৭ দিন' ? 7 : 30;
        final firstIncludedDay = startOfToday.subtract(
          Duration(days: days - 1),
        );
        if (date.isBefore(firstIncludedDay)) return false;
      }

      return true;
    }).take(4).toList();
  }

  Color _recentTransactionColor(String type) {
    final normalized = type.replaceAll('য়', 'য়');
    switch (normalized) {
      case 'জমা':
      case 'আয়':
      case 'বিলম্ব ফী':
        return const Color(0xFF079B25);
      case 'খরচ':
        return const Color(0xFFE51C23);
      case 'বিনিয়োগ':
        return const Color(0xFF6817D8);
      default:
        return const Color(0xFF1768D5);
    }
  }

  IconData _recentTransactionIcon(String type) {
    final normalized = type.replaceAll('য়', 'য়');
    switch (normalized) {
      case 'জমা':
        return Icons.south_rounded;
      case 'খরচ':
        return Icons.shopping_cart_rounded;
      case 'আয়':
        return Icons.savings_rounded;
      case 'বিনিয়োগ':
        return Icons.trending_up_rounded;
      case 'বিলম্ব ফী':
        return Icons.warning_amber_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  Widget _buildRecentTransactions(bool isDark) {
    const purple = Color(0xFF6515E8);
    const navy = Color(0xFF171B50);
    final screenWidth = MediaQuery.of(context).size.width;
    final compact = screenWidth < 390;
    final cardColor = isDark ? const Color(0xFF202033) : Colors.white;
    final muted = isDark ? Colors.white60 : const Color(0xFF62558F);
    final visibleTransactions = _filteredRecentTransactions;

    Widget buildTypeChip(String label) {
      final selected = _recentTypeFilter == label;
      return Padding(
        padding: const EdgeInsets.only(right: 7),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) {
            setState(() => _recentTypeFilter = label);
          },
          labelStyle: TextStyle(
            color: selected
                ? Colors.white
                : (isDark ? Colors.white70 : navy),
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w800,
          ),
          selectedColor: purple,
          backgroundColor:
              isDark ? Colors.white10 : const Color(0xFFEDE5FF),
          side: BorderSide(
            color: selected ? purple : const Color(0xFFDCD0FA),
          ),
          shape: const StadiumBorder(),
          elevation: selected ? 3 : 0,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        ),
      );
    }

    final dateSelector = PopupMenuButton<String>(
      tooltip: 'তারিখ অনুযায়ী লেনদেন দেখুন',
      initialValue: _recentPeriodFilter,
      onSelected: (value) {
        setState(() => _recentPeriodFilter = value);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'সাম্প্রতিক ৭ দিন',
          child: Text('সাম্প্রতিক ৭ দিন'),
        ),
        PopupMenuItem(
          value: 'সাম্প্রতিক ৩০ দিন',
          child: Text('সাম্প্রতিক ৩০ দিন'),
        ),
        PopupMenuItem(
          value: 'সব সময়',
          child: Text('সব সময়'),
        ),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 13,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: isDark ? Colors.white10 : const Color(0xFFEDE5FF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFDCD0FA),
          ),
          boxShadow: isDark
              ? const []
              : [
                  BoxShadow(
                    color: purple.withOpacity(.10),
                    blurRadius: 7,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_rounded,
              color: purple,
              size: compact ? 17 : 19,
            ),
            const SizedBox(width: 5),
            Text(
              _recentPeriodFilter,
              style: TextStyle(
                color: isDark ? Colors.white : navy,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: isDark ? Colors.white70 : navy,
              size: 19,
            ),
          ],
        ),
      ),
    );

    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(15, 4, 15, compact ? 12 : 14),
      padding: EdgeInsets.fromLTRB(
        compact ? 11 : 14,
        compact ? 11 : 13,
        compact ? 11 : 14,
        8,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE7DDFB),
        ),
        boxShadow: [
          BoxShadow(
            color: purple.withOpacity(isDark ? .10 : .13),
            blurRadius: 17,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Purple history header and the existing full-history navigation.
          Row(
            children: [
              Container(
                width: compact ? 42 : 46,
                height: compact ? 42 : 46,
                decoration: BoxDecoration(
                  color: purple.withOpacity(.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.history_rounded,
                  color: purple,
                  size: 29,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'সাম্প্রতিক লেনদেন',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : navy,
                    fontSize: compact ? 17 : 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: purple,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 11 : 15,
                    vertical: compact ? 8 : 10,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(),
                  elevation: 3,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TransactionHistoryScreen(),
                    ),
                  );
                },
                child: Text(
                  'সব দেখুন  →',
                  style: TextStyle(
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 9 : 11),

          // Horizontal category chips; date selector stays visible on narrow phones.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                buildTypeChip('সব'),
                buildTypeChip('জমা'),
                buildTypeChip('খরচ'),
                buildTypeChip('আয়'),
                buildTypeChip('বিনিয়োগ'),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 3, bottom: 5),
              child: dateSelector,
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: isDark ? Colors.white12 : const Color(0xFFEAE3F8),
          ),

          if (_isLoadingStats && recentTransactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: purple,
                ),
              ),
            )
          else if (visibleTransactions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'এই ফিল্টারে কোনো পরিশোধিত লেনদেন নেই',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            ...visibleTransactions.map((tx) {
              final type =
                  (tx['Type'] ?? 'লেনদেন').toString().trim();
              final member =
                  (tx['MemberName'] ?? 'নাম উল্লেখ নেই').toString();
              final note = (tx['Note'] ?? '').toString().trim();
              final date = _parseRecentTransactionDate(tx);
              final color = _recentTransactionColor(type);
              final normalizedType = type.replaceAll('য়', 'য়');
              final isPositive = const [
                'জমা',
                'আয়',
                'বিলম্ব ফী',
              ].contains(normalizedType);
              final amount = double.tryParse(
                    (tx['Amount'] ?? '0')
                        .toString()
                        .replaceAll(',', '')
                        .replaceAll('৳', '')
                        .trim(),
                  ) ??
                  0;
              final dateText = date == null
                  ? (tx['Date'] ?? 'তারিখ নেই').toString()
                  : DateFormat('dd MMM, yyyy • hh:mm a', 'en')
                      .format(date);
              final detailText = note.isNotEmpty ? note : member;

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TransactionHistoryScreen(),
                      ),
                    );
                  },
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: compact ? 68 : 74,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 7 : 8,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFECE6F8),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: compact ? 47 : 53,
                          height: compact ? 47 : 53,
                          decoration: BoxDecoration(
                            color: color.withOpacity(.13),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: color.withOpacity(.08),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            _recentTransactionIcon(type),
                            color: color,
                            size: compact ? 24 : 28,
                          ),
                        ),
                        SizedBox(width: compact ? 8 : 11),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                type,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: color,
                                  fontSize: compact ? 14 : 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$detailText | $dateText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: compact ? 9.5 : 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: compact ? 4 : 7),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: compact ? 104 : 132,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '${isPositive ? '+' : '-'} ৳ ${NumberFormat('#,##0').format(amount)}',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: isPositive
                                        ? const Color(0xFF079B25)
                                        : const Color(0xFFE51C23),
                                    fontSize: compact ? 13 : 16,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 9 : 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF19C878)
                                      .withOpacity(.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Paid',
                                  style: TextStyle(
                                    color: const Color(0xFF078A43),
                                    fontSize: compact ? 10 : 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: isDark ? Colors.white70 : navy,
                          size: compact ? 21 : 25,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: () => fetchDashboardData(forceRefresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Container(
          color: isDark ? const Color(0xFF121827) : const Color(0xFFF8F7FC),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // বিসমিল্লাহির রহমানির রহিম — একদম সবার উপরে, হেডারেরও আগে
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B3D27), Color(0xFF167A4C)]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            // Premium header + brand identity
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Row(
                children: [
                  Builder(
                    builder: (context) => Material(
                      color: isDark ? Colors.white10 : const Color(0xFFEAF7EF),
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: Icon(Icons.menu_rounded, color: isDark ? Colors.white : const Color(0xFF087A43)),
                        onPressed: () => Scaffold.of(context).openDrawer(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 46, height: 46,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0xFF0B9B59), Color(0xFF075D3C)]),
                    ),
                    child: const Icon(Icons.groups_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('বিনিয়োগ উদ্যোক্তা', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF17233B))),
                        Text('স্মার্ট বিনিয়োগ, সমৃদ্ধ ভবিষ্যৎ', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Smart Search',
                    icon: Icon(Icons.search_rounded, size: 26, color: isDark ? Colors.white : const Color(0xFF17233B)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SmartSearchScreen())),
                  ),
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (c) => const MoreScreen())); await _refreshOwnProfilePhoto(); },
                    child: CircleAvatar(
                      radius: 19, backgroundColor: const Color(0xFF087A43),
                      backgroundImage: _profileImageProvider,
                      child: _profileImageProvider == null ? const Icon(Icons.person, color: Colors.white, size: 22) : null,
                    ),
                  ),
                ],
              ),
            ),

            // সূরা আল-বাকারা, আয়াত ২৮২ — ঋণ লিখে রাখার নির্দেশ
            Container(
              margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF04140D), Color(0xFF0B3D27), Color(0xFF167A4C)],
                  stops: [0.0, 0.48, 1.0],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: const Color(0xFF0A3C23).withOpacity(.28), blurRadius: 16, offset: const Offset(0, 6))],
              ),
              child: Stack(
                children: [
                  Positioned(top: -24, right: -24, child: _softCircle(85)),
                  Positioned(bottom: -28, left: -16, child: _softCircle(75)),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'হে মুমিনগণ! যখন তোমরা নির্দিষ্ট মেয়াদের জন্য ঋণের লেনদেন করো, তখন তা লিখে রাখো।',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF9FE8C2),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'সূরা আল-বাকারা · আয়াত ২৮২',
                          style: TextStyle(
                            color: Colors.white.withOpacity(.5),
                            fontSize: 9.5,
                            letterSpacing: .3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Premium summary card: savings, investment, collection and remaining deposit.
            HomeSummaryCard(
              totalSavings: totalSavings,
              totalInvestment: totalInvestment,
              totalCollection: totalCollection,
              remainingDeposit: cashInHand,
              onTapSavings: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionListScreen(type: 'জমা', userRole: userRole))),
              onTapInvestment: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvestmentScreen(userRole: userRole))),
              onTapCollection: () => showCollectionSheet(context, items: _collectionItems),
              onTapRemaining: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BankScreen(remainingDeposit: cashInHand))),
            ),

            // সাম্প্রতিক বিনিয়োগ
            _buildRecentInvestments(isDark),

            const SizedBox(height: 12),

            // ৪. বকেয়া বক্স

            // শুধু যাদের এই মাসের জমা বকেয়া আছে তাদের হোমে দেখাবে।
            if (DateTime.now().day >= 16 && _hasOwnPendingDeposit)
              InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const DueListScreen(),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 5,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF172B4D),
                      Color(0xFF0B1426),
                      Color(0xFF263A5B),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: const Color(0xFF526B91).withOpacity(.55),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0B1426).withOpacity(.22),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_clock,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            "আপনার ${_bengaliMonthName(DateTime.now())} মাসের জমা বকেয়া আছে",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            "জমা দিতে ট্যাপ করুন।",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),

            // ৫. শুভেচ্ছা

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Text(
                    "${getGreeting()}, ",
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                  Text(
                    "$userName ",
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15),
              child: Text(
                "বিনিয়োগ উদ্যোক্তা",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Dashboard statistics
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _isLoadingStats
                  ? const Center(child: CircularProgressIndicator())
                  : GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 11,
                      crossAxisSpacing: 11,
                      childAspectRatio: 2.15,
                      children: [
                        _buildInfoCard('হাতে নগদ', '৳ ${cashInHand.toStringAsFixed(0)}', Icons.account_balance_wallet_rounded, const Color(0xFF1685D8), isDark),
                        _buildInfoCard('আজকের জমা', '৳ ${todayDeposit.toStringAsFixed(0)}', Icons.south_west_rounded, const Color(0xFF159B61), isDark),
                        _buildInfoCard('আজকের খরচ', '৳ ${todayExpense.toStringAsFixed(0)}', Icons.north_east_rounded, const Color(0xFFE64B62), isDark),
                        InkWell(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const TransactionHistoryScreen())),
                          borderRadius: BorderRadius.circular(18),
                          child: _buildInfoCard('সব লেনদেন', '$totalTransactions টি', Icons.receipt_long_rounded, const Color(0xFF8B4DCE), isDark),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 20),

            // ৭. চারটি অ্যাকশন বাটন — নতুন সলিড কালার ডিজাইন
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: HomeActionButtons(
                onDeposit: () => _openHomeAction('জমা'),
                onExpense: () => _openHomeAction('খরচ'),
                onIncome: () => _openHomeAction('আয়'),
                onInvestment: () => _openHomeAction('বিনিয়োগ'),
                depositAmount: '৳ ${NumberFormat('#,##0').format(totalDepositAmount)}',
                expenseAmount: '৳ ${NumberFormat('#,##0').format(totalExpenseAmount)}',
                incomeAmount: '৳ ${NumberFormat('#,##0').format(totalIncomeAmount)}',
                investmentAmount: '৳ ${NumberFormat('#,##0').format(totalInvestment)}',
              ),
            ),

            const SizedBox(height: 30),

            // ৮. মডিউল ও ফিচার

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
              child: Row(children: [
                const Icon(Icons.bolt_rounded, color: Color(0xFF6817D8), size: 22),
                const SizedBox(width: 7),
                Text('দ্রুত অ্যাক্সেস', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF17233B))),
                const Spacer(),
                Text('সব মডিউল', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : const Color(0xFF6817D8), fontWeight: FontWeight.w700)),
              ]),
            ),

            const SizedBox(height: 15),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 8,
                childAspectRatio: 0.92,
                children: [
                  // Row 1
                  _buildQuickAccessItem(
                    icon: Icons.people_rounded,
                    label: 'সদস্য',
                    color: Colors.blue,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MembersScreen()),
                    ),
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.person_add_alt_1_rounded,
                    label: 'সদস্য যোগ',
                    color: Colors.green,
                    isDark: isDark,
                    onTap: isAdmin
                        ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AddMemberScreen(),
                              ),
                            )
                        : null,
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.groups_rounded,
                    label: 'কমিটি',
                    color: Colors.orange,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CommitteeScreen(userRole: userRole),
                      ),
                    ),
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.assignment_ind_rounded,
                    label: 'দায়িত্ব',
                    color: Colors.purple,
                    isDark: isDark,
                  ),

                  // Row 2
                  _buildQuickAccessItem(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'মুরাবাহা',
                    color: Colors.blueAccent,
                    isDark: isDark,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              InstallmentProductScreen(userRole: userRole),
                        ),
                      );
                      if (mounted) fetchDashboardData(forceRefresh: true);
                    },
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.volunteer_activism_rounded,
                    label: 'কর্জে হাসানা',
                    color: Colors.teal,
                    isDark: isDark,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QardHasanScreen(userRole: userRole),
                        ),
                      );
                      if (mounted) fetchDashboardData(forceRefresh: true);
                    },
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.storefront_rounded,
                    label: 'ডিলারশিপ',
                    color: Colors.deepOrange,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DealershipDashboardPage(
                          isAdmin: isAdmin,
                          userName: userName,
                        ),
                      ),
                    ),
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.inventory_2_rounded,
                    label: 'স্টক পন্য',
                    color: Colors.purple,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StockScreen(userRole: userRole),
                      ),
                    ),
                  ),

                  // Row 3
                  _buildQuickAccessItem(
                    icon: Icons.payments_rounded,
                    label: 'স্যালারি',
                    color: Colors.green,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SalaryScreen()),
                    ),
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.trending_down_rounded,
                    label: 'লস প্রজেক্ট',
                    color: Colors.redAccent,
                    isDark: isDark,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LossProjectScreen(),
                        ),
                      );
                      if (mounted) fetchDashboardData(forceRefresh: true);
                    },
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.pie_chart_rounded,
                    label: 'শেয়ার ক্রয়',
                    color: Colors.deepPurple,
                    isDark: isDark,
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.account_balance_rounded,
                    label: 'ব্যাংক',
                    color: Colors.lightBlue,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => BankScreen(remainingDeposit: cashInHand)),
                    ),
                  ),

                  // Row 4
                  _buildQuickAccessItem(
                    icon: Icons.language_rounded,
                    label: 'অনলাইন ব্যবসা',
                    color: Colors.indigo,
                    isDark: isDark,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OnlineBusinessPage(
                            isAdmin: isAdmin,
                            businessName: 'অনলাইন ব্যবসা',
                            userName: userName,
                          ),
                        ),
                      );
                      if (mounted) fetchDashboardData(forceRefresh: true);
                    },
                  ),
                  _buildQuickAccessItem(
                    icon: null,
                    label: 'Empty',
                    color: Colors.grey,
                    isDark: isDark,
                  ),
                  _buildQuickAccessItem(
                    icon: null,
                    label: 'Empty',
                    color: Colors.grey,
                    isDark: isDark,
                  ),
                  _buildQuickAccessItem(
                    icon: null,
                    label: 'Empty',
                    color: Colors.grey,
                    isDark: isDark,
                  ),

                  // Row 5
                  _buildQuickAccessItem(
                    icon: Icons.campaign_rounded,
                    label: 'বিজ্ঞপ্তি',
                    color: Colors.deepOrange,
                    isDark: isDark,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NoticeScreen()),
                    ),
                  ),
                  _buildQuickAccessItem(
                    icon: null,
                    label: 'Empty',
                    color: Colors.grey,
                    isDark: isDark,
                  ),
                  _buildQuickAccessItem(
                    icon: null,
                    label: 'Empty',
                    color: Colors.grey,
                    isDark: isDark,
                  ),
                  _buildQuickAccessItem(
                    icon: Icons.badge_rounded,
                    label: 'কর্মী প্রফাইল',
                    color: Colors.cyan,
                    isDark: isDark,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // ৯. Premium Recent Transactions — existing history screen retained.
            _buildRecentTransactions(isDark),

            const SizedBox(height: 30),

            // SMS

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15),
              child: Text(
                "SMS",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 15),

            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  _buildSmsIcon(
                    Icons.sms,
                    "SMS ক্রেডিট",
                    const Color(0xFF43A047),
                  ),
                  _buildSmsIcon(
                    Icons.chat_bubble_outline,
                    "SMS টেম্পলেট",
                    Colors.blue,
                  ),
                  _buildSmsIcon(
                    Icons.campaign,
                    "বাংক SMS",
                    Colors.orange,
                  ),
                  _buildSmsIcon(
                    Icons.history,
                    "SMS ইতিহাস",
                    const Color(0xFF142F52),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // চার্ট ও বিশ্লেষণ

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15),
              child: Text(
                "চার্ট ও বিশ্লেষণ",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 15),

            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 15),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.grey[800]
                      : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.show_chart,
                              color: Color(0xFF142F52),
                            ),
                            SizedBox(width: 10),
                            Text(
                              "আদায় প্রবণতা",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF142F52),
                                borderRadius:
                                    BorderRadius.circular(20),
                              ),
                              child: const Text(
                                "৭ দিন",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius:
                                    BorderRadius.circular(20),
                              ),
                              child: const Text(
                                "৩০ দিন",
                                style: TextStyle(
                                  color: Color(0xFF142F52),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      padding:
                          const EdgeInsets.symmetric(
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(15),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            "এই মাসের মোট আদায়",
                            style: TextStyle(
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            "৳ ${thisMonthCollection.toStringAsFixed(0)}",
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? Colors.greenAccent
                                  : const Color(0xFF142F52),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            // সেটিংস, শেখা ও সাহায্য

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15),
              child: Text(
                "সেটিংস, শেখা ও সাহায্য",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ),

            const SizedBox(height: 15),

            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSettingsCard(
                      Icons.settings,
                      "অ্যাপ সেটিংস",
                      "শব্দ ও কম্পন",
                      const Color(0xFF142F52),
                      isDark,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) =>
                                const AppSettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildSettingsCard(
                      Icons.settings_suggest,
                      "উদ্যোক্তা সেটিংস",
                      "ভাষা, দশমিক ও নিয়ম",
                      Colors.green,
                      isDark,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) =>
                                const EntrepreneurSettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 15),

            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSettingsCard(
                      Icons.play_circle_fill,
                      "ভিডিও টিউটোরিয়াল",
                      "দেখে দেখে শিখুন",
                      Colors.red,
                      isDark,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) =>
                                const VideoTutorialScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildSettingsCard(
                      Icons.menu_book,
                      "নির্দেশিকা",
                      "প্রতিটি পাতার ম্যানুয়াল",
                      Colors.orange,
                      isDark,
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) =>
                                const GuideScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // ভাষা পরিবর্তন

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 10,
              ),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.grey[800]
                      : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.translate,
                      color: Color(0xFF142F52),
                    ),
                    const SizedBox(width: 15),
                    const Expanded(
                      child: Text(
                        "অ্যাপের ভাষা",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<Locale>(
                      valueListenable: localeNotifier,
                      builder: (context, locale, _) => SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'bn', label: Text('বাংলা')),
                          ButtonSegment(value: 'en', label: Text('English')),
                        ],
                        selected: {locale.languageCode},
                        onSelectionChanged: (values) async {
                          final value = values.first;
                          localeNotifier.value = Locale(value);
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString('app_language', value);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            // App footer
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
              child: Center(
                child: Text(
                  '© 2026 বিনিয়োগ উদ্যোক্তা',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFD0A522).withOpacity(.85)
                        : const Color(0xFF142F52).withOpacity(.78),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .2,
                  ),
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  // ================= কাস্টম উইজেটসমূহ =================

  // আয়াত কার্ডের হালকা ডেকোরেটিভ বৃত্ত
  Widget _softCircle(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(0.04),
      ),
    );
  }

  Widget _buildInfoCard(
    String title,
    String amount,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF20283A) : color.withOpacity(.09),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: color.withOpacity(.16)),
        boxShadow: [BoxShadow(color: color.withOpacity(.07), blurRadius: 12, offset: const Offset(0, 5))],
      ),
      child: Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: color, shape: BoxShape.circle), child: Icon(icon, color: Colors.white, size: 20)),
        const SizedBox(width: 10),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : const Color(0xFF5D6472), fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(amount, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF17233B)))),
        ])),
      ]),
    );
  }

  Future<void> _openHomeAction(String type) async {
    if (type == 'বিনিয়োগ') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (c) => InvestmentScreen(userRole: userRole),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (c) => TransactionListScreen(
            type: type,
            userRole: userRole,
          ),
        ),
      );
    }
  }

  Widget _buildActionButton(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    String type,
  ) {
    return Expanded(
      child: InkWell(
        onTap: () async {
          if (type == "বিনিয়োগ") {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (c) => InvestmentScreen(
                  userRole: userRole,
                ),
              ),
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (c) => TransactionListScreen(
                  type: type,
                  userRole: userRole,
                ),
              ),
            );
          }

          // Successful POST operations invalidate the shared API cache.
          // Re-entering the dashboard can reuse cached data without a spinner.
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, color.withOpacity(.82)]),
            borderRadius: BorderRadius.circular(17),
            boxShadow: [BoxShadow(color: color.withOpacity(.20), blurRadius: 9, offset: const Offset(0, 4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(height: 5),
              FittedBox(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAccessItem({
    required IconData? icon,
    required String label,
    required Color color,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF20283A)
                  : color.withOpacity(icon == null ? .035 : .075),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: color.withOpacity(icon == null ? .10 : .16),
              ),
              boxShadow: [
                if (icon != null)
                  BoxShadow(
                    color: color.withOpacity(.055),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
              ],
            ),
            child: icon == null
                ? null
                : Icon(icon, color: color, size: 25),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: isDark
                    ? Colors.white
                    : const Color(0xFF263247),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmsIcon(
    IconData icon,
    String label,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: color.withOpacity(.09),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(.18)),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : const Color(0xFF263247),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsCard(
    IconData icon,
    String title,
    String subtitle,
    Color color,
    bool isDark,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF20283A) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(.16)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 25),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF263247))),
                  const SizedBox(height: 4),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10,
                          color: isDark ? Colors.white60 : Colors.black54)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CollectionItem {
  final String title;
  final double amount;
  final IconData icon;
  final Color color;
  final Color tint;
  final VoidCallback onTap;

  const CollectionItem({
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
    required this.tint,
    required this.onTap,
  });
}

void showCollectionSheet(
  BuildContext context, {
  required List<CollectionItem> items,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF171D2B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 38, height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(5))),
              const SizedBox(height: 14),
              Text('আদায়ের বিবরণ', style: TextStyle(fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF17233B))),
              const SizedBox(height: 10),
              ...items.map((item) => ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: CircleAvatar(backgroundColor: item.tint,
                    child: Icon(item.icon, color: item.color)),
                title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('৳ ${NumberFormat('#,##0.##').format(item.amount)}'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(sheetContext);
                  item.onTap();
                },
              )),
            ],
          ),
        ),
      );
    },
  );
}

class RecentInvestment {
  final String title;
  final String personName;
  final String typeLabel;
  final String amount;
  final String statusLabel;

  const RecentInvestment({
    required this.title,
    required this.personName,
    required this.typeLabel,
    required this.amount,
    required this.statusLabel,
  });
}

class RecentInvestmentsSlider extends StatelessWidget {
  final List<RecentInvestment> items;
  final VoidCallback onSeeAll;

  const RecentInvestmentsSlider({
    super.key,
    required this.items,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            const Expanded(child: Text('সাম্প্রতিক বিনিয়োগ',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
            TextButton(onPressed: onSeeAll, child: const Text('সব দেখুন')),
          ]),
        ),
        SizedBox(
          height: 142,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              return Container(
                width: 245,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF20283A) : const Color(0xFFF6F8FC),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: const Color(0xFF142F52).withOpacity(.10)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text('${item.personName} • ${item.typeLabel}', maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  const Spacer(),
                  Row(children: [
                    Expanded(child: Text(item.amount,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
                    Text(item.statusLabel, style: const TextStyle(fontSize: 10,
                        color: Color(0xFF16805B), fontWeight: FontWeight.w700)),
                  ]),
                ]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HomeSummaryCard extends StatelessWidget {
  final double totalSavings;
  final double totalInvestment;
  final double totalCollection;
  final double remainingDeposit;
  final VoidCallback onTapSavings;
  final VoidCallback onTapInvestment;
  final VoidCallback onTapCollection;
  final VoidCallback onTapRemaining;

  const HomeSummaryCard({
    super.key,
    required this.totalSavings,
    required this.totalInvestment,
    required this.totalCollection,
    required this.remainingDeposit,
    required this.onTapSavings,
    required this.onTapInvestment,
    required this.onTapCollection,
    required this.onTapRemaining,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final entries = <({String title, double amount, IconData icon, Color color, VoidCallback tap})>[
      (title: 'মোট সঞ্চয়', amount: totalSavings, icon: Icons.savings_rounded, color: const Color(0xFF159B61), tap: onTapSavings),
      (title: 'মোট বিনিয়োগ', amount: totalInvestment, icon: Icons.trending_up_rounded, color: const Color(0xFF1769AA), tap: onTapInvestment),
      (title: 'মোট আদায়', amount: totalCollection, icon: Icons.payments_rounded, color: const Color(0xFF6845B5), tap: onTapCollection),
      (title: 'অবশিষ্ট জমা', amount: remainingDeposit, icon: Icons.account_balance_wallet_rounded, color: const Color(0xFFB87918), tap: onTapRemaining),
    ];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2636) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF142F52).withOpacity(.10)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.035), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: entries.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, childAspectRatio: 2.45,
            crossAxisSpacing: 9, mainAxisSpacing: 9),
        itemBuilder: (context, index) {
          final e = entries[index];
          return InkWell(
            onTap: e.tap,
            borderRadius: BorderRadius.circular(13),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: e.color.withOpacity(isDark ? .15 : .07),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(children: [
                Icon(e.icon, color: e.color, size: 22),
                const SizedBox(width: 7),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: isDark ? Colors.white70 : Colors.black54)),
                  const SizedBox(height: 3),
                  FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown,
                      child: Text('৳ ${NumberFormat('#,##0.##').format(e.amount)}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : const Color(0xFF17233B)))),
                ])),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class HomeActionButtons extends StatelessWidget {
  final VoidCallback onDeposit;
  final VoidCallback onExpense;
  final VoidCallback onIncome;
  final VoidCallback onInvestment;
  final String depositAmount;
  final String expenseAmount;
  final String incomeAmount;
  final String investmentAmount;

  const HomeActionButtons({
    super.key,
    required this.onDeposit,
    required this.onExpense,
    required this.onIncome,
    required this.onInvestment,
    required this.depositAmount,
    required this.expenseAmount,
    required this.incomeAmount,
    required this.investmentAmount,
  });

  @override
  Widget build(BuildContext context) {
    final actions = <({String title, IconData icon, Color color, String amount, VoidCallback tap})>[
      (title: 'জমা', icon: Icons.add_circle_outline_rounded, color: const Color(0xFF159B61), amount: depositAmount, tap: onDeposit),
      (title: 'খরচ', icon: Icons.remove_circle_outline_rounded, color: const Color(0xFFE64B62), amount: expenseAmount, tap: onExpense),
      (title: 'আয়', icon: Icons.payments_outlined, color: const Color(0xFF1769AA), amount: incomeAmount, tap: onIncome),
      (title: 'বিনিয়োগ', icon: Icons.trending_up_rounded, color: const Color(0xFF6845B5), amount: investmentAmount, tap: onInvestment),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, childAspectRatio: 2.5,
          crossAxisSpacing: 9, mainAxisSpacing: 9),
      itemBuilder: (context, index) {
        final a = actions[index];
        return Material(
          color: a.color,
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            onTap: a.tap,
            borderRadius: BorderRadius.circular(15),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(children: [
                Icon(a.icon, color: Colors.white, size: 23),
                const SizedBox(width: 8),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title, style: const TextStyle(color: Colors.white,
                      fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 3),
                  FittedBox(alignment: Alignment.centerLeft,
                      child: Text(a.amount, style: const TextStyle(
                          color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600))),
                ])),
              ]),
            ),
          ),
        );
      },
    );
  }
}
