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
      ]);
      final response = results[0];
      final membersRes = results[1];
      final investmentsRes = results[2];
      final installmentRes = results[3];
      final lossRows = results[4] is List ? (results[4] as List).whereType<Map<String, dynamic>>().toList() : <Map<String, dynamic>>[];
      final stockData = results[5];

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
        for (final raw in installmentRes['contracts'] as List) {
          if (raw is! Map) continue;
          final contract = Map<String, dynamic>.from(raw);
          final contractId = (contract['ContractID'] ?? '').toString();
          final paid = payments.where((payment) => payment is Map &&
              (payment['ContractID'] ?? '').toString() == contractId).fold<double>(
            0,
            (sum, payment) => sum + (double.tryParse(
              '${payment['Amount'] ?? 0}'.replaceAll(',', ''),
            ) ?? 0),
          );
          final cost = double.tryParse(
            '${contract['CostPrice'] ?? 0}'.replaceAll(',', ''),
          ) ?? 0;
          combinedInvestments.add({
            'ProjectName': contract['ProductName'] ?? 'কিস্তিতে পণ্য',
            'Sector': 'কিস্তিতে পণ্য • ${contract['MemberName'] ?? 'ক্রেতা উল্লেখ নেই'}',
            'InvestAmount': cost,
            'Status': (contract['Status'] ?? '').toString().isNotEmpty
                ? contract['Status']
                : ((double.tryParse('${contract['SalePrice'] ?? 0}') ?? 0) <=
                        ((double.tryParse('${contract['DownPayment'] ?? 0}') ?? 0) + paid)
                    ? 'সম্পন্ন'
                    : 'সক্রিয়'),
            'Date': contract['StartDate'],
            '_sortDate': contract['StartDate'],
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

        if (sourceKind == 'project' || sourceKind == 'installment') {
          if (!isActiveInvestment) return sum;
        } else if (sourceKind == 'stock' && isCancelled) {
          return sum;
        }

        final amount = double.tryParse(
          '${item['InvestAmount'] ?? 0}'.replaceAll(',', ''),
        ) ?? 0;
        return sum + amount;
      });

      if (response is List) {
        double tempTodayDeposit = 0.0;
        double tempTodayExpense = 0.0;
        double tempMonthCollection = 0.0;

        // শুধু Paid লেনদেন গণনা হবে
        int tempTotalTx = response.where((tx) {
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

        for (var tx in response) {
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

        int tempPendingCount = 0;

        if (membersRes is List) {
          for (var mem in membersRes) {
            String mName =
                mem['Name'].toString().trim().toLowerCase();

            if (mName.isEmpty) continue;

            if (!membersWhoPaid.contains(mName)) {
              tempPendingCount++;
            }
          }
        }

        // 🔥 এখানে আপনার দেওয়া নতুন কোডটি বসানো হয়েছে 🔥
        // শুধুমাত্র Paid (সফল) লেনদেনগুলো ফিল্টার করে সাম্প্রতিক লেনদেন দেখানো হবে
        List<dynamic> paidTransactions = response.where((tx) {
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

        // কিস্তিতে পণ্য থেকে বাস্তবে আদায় হওয়া টাকা অবশিষ্ট সঞ্চয়ে যোগ হবে।
        // Down payment নয়; শুধু payment history-তে থাকা আদায় গণনা হবে।
        final installmentPayments = installmentRes is Map && installmentRes['payments'] is List
            ? installmentRes['payments'] as List
            : const <dynamic>[];
        final tempInstallmentCollected = installmentPayments.fold<double>(0, (sum, item) {
          if (item is! Map) return sum;
          final amount = double.tryParse(
                '${item['Amount'] ?? 0}'.replaceAll(',', '').trim(),
              ) ?? 0;
          return sum + amount;
        });

        // মোট আদায়ের খাতভিত্তিক সারাংশ: মুরাবাহা পেমেন্ট আলাদা,
        // অন্যান্য মডিউলের Paid আয় কেন্দ্রীয় লেজার থেকে শ্রেণিবদ্ধ করা হয়।
        final collectionTotals = <String, double>{
          'মুরাবাহা পদ্ধতি': tempInstallmentCollected,
          'স্টক ব্যবসা': 0,
          'ডিলারশিপ': 0,
          'অনলাইন ব্যবসা': 0,
          'অন্যান্য আদায়': 0,
        };
        if (response is List) {
          for (final row in response) {
            if (row is! Map) continue;
            final status = (row['Status'] ?? 'Paid').toString().trim().toLowerCase();
            if (status != 'paid' && status != 'পরিশোধিত') continue;
            final type = (row['Type'] ?? row['type'] ?? '').toString().trim().toLowerCase();
            if (!(type.contains('আয়') || type.contains('আয়') || type == 'income')) continue;
            final note = (row['Note'] ?? row['note'] ?? '').toString().toLowerCase();
            final source = (row['Source'] ?? row['source'] ?? '').toString().toLowerCase();
            // কিস্তির পেমেন্ট আলাদা payments তালিকা থেকে এসেছে, তাই ডাবল কাউন্ট নয়।
            if (note.contains('মুরাবাহা') || note.contains('কিস্তি') || source.contains('installment')) continue;
            final amount = double.tryParse('${row['Amount'] ?? row['amount'] ?? 0}'.replaceAll(',', '').trim()) ?? 0;
            if (amount <= 0) continue;
            String category = 'অন্যান্য আদায়';
            if (source.contains('stock') || note.contains('স্টক')) {
              category = 'স্টক ব্যবসা';
            } else if (source.contains('dealership') || note.contains('ডিলারশিপ')) {
              category = 'ডিলারশিপ';
            } else if (source.contains('online_business') || note.contains('অনলাইন ব্যবসা')) {
              category = 'অনলাইন ব্যবসা';
            }
            collectionTotals[category] = (collectionTotals[category] ?? 0) + amount;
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

        // অবশিষ্ট জমা = মোট সঞ্চয় - চলমান মোট বিনিয়োগ + কিস্তিতে পণ্য থেকে আদায়।
        final tempCashInHand = tempTotalSavings - tempTotalInvestment + tempInstallmentCollected;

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
          recentTransactions = tempRecent;
          totalAssets = tempTotalSavings;
          _isLoadingStats = false;
        });
      } else {
        setState(() => _isLoadingStats = false);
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
        onTap: () {
          final route = sourceKind == 'installment'
              ? MaterialPageRoute(builder: (_) => InstallmentProductScreen(userRole: userRole))
              : sourceKind == 'stock'
                  ? MaterialPageRoute(builder: (_) => StockScreen(userRole: userRole))
                  : MaterialPageRoute(builder: (_) => InvestmentScreen(userRole: userRole));
          Navigator.push(context, route);
        },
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

            // Navy premium total-assets hero card
            GestureDetector(
              onTap: _toggleBalance,
              child: Container(
                margin: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0F2A4A), Color(0xFF1F4E8C), Color(0xFF2E6FBE)]),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [BoxShadow(color: const Color(0xFF0F2A4A).withOpacity(.3), blurRadius: 18, offset: const Offset(0, 9))],
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // বাম অংশ: মোট সম্পদ
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [const Text('মোট সঞ্চয়', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)), const SizedBox(width: 8), Icon(_isBalanceVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: Colors.white70, size: 17)]),
                            const SizedBox(height: 8),
                            Text(_isBalanceVisible ? '৳ ${totalSavings.toStringAsFixed(0)}' : '••••••••', style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: .3)),
                            const SizedBox(height: 8),
                            const Text('সকল ব্যবস্থাপনা, উজ্জ্বল ভবিষ্যৎ', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),

                      // মাঝের বিভাজক রেখা
                      Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 14), color: Colors.white.withOpacity(.18)),

                      // ডান অংশ: উপরে মোট বিনিয়োগ, নিচে অবশিষ্ট জমা
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: const [Icon(Icons.trending_up_rounded, color: Color(0xFF9FE8C2), size: 15), SizedBox(width: 5), Flexible(child: Text('মোট বিনিয়োগ', style: TextStyle(color: Colors.white70, fontSize: 11), overflow: TextOverflow.ellipsis))]),
                                  const SizedBox(height: 4),
                                  Text(_isBalanceVisible ? '৳ ${totalInvestment.toStringAsFixed(0)}' : '••••••', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: Colors.white.withOpacity(.14)),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: const [Icon(Icons.savings_rounded, color: Color(0xFFFFD36A), size: 15), SizedBox(width: 5), Flexible(child: Text('অবশিষ্ট জমা', style: TextStyle(color: Colors.white70, fontSize: 11), overflow: TextOverflow.ellipsis))]),
                                  const SizedBox(height: 4),
                                  Text(_isBalanceVisible ? '৳ ${cashInHand.toStringAsFixed(0)}' : '••••••', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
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
            ),


            // সাম্প্রতিক বিনিয়োগ
            _buildRecentInvestments(isDark),

            const SizedBox(height: 12),

            // ৪. বকেয়া বক্স

            if (DateTime.now().day >= 16 && pendingMembersCount > 0)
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
                          const Text(
                            "সদস্য যাদের জমা বকেয়া আছে",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "এই মাসে $pendingMembersCount জন জমা দেননি। দেখতে ট্যাপ করুন।",
                            style: const TextStyle(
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
                      MaterialPageRoute(builder: (_) => const BankScreen()),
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
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(
            icon,
            color: color,
            size: 30,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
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
      child: Container(
        height: 80,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[800] : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: Colors.grey.shade200,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: color,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ==================== HOME ACTION BUTTON DESIGN ====================

/// ============================================================
/// হোম স্ক্রিনের ৪টি অ্যাকশন বাটন: জমা, খরচ, আয়, বিনিয়োগ
/// ============================================================
/// ডিজাইন স্পেক (অন্য এআই বা ডেভেলপারের জন্য):
///
/// - ৪টি বাটন এক সারিতে, সমান চওড়া, মাঝে ৮px ফাঁক।
/// - প্রতিটি বাটন সলিড এক রঙের (গ্র্যাডিয়েন্ট নেই)।
/// - গোল কোণ: 18, ন্যূনতম উচ্চতা: 88।
/// - ওপরে একটি ৩৬×৩৬ গোল আইকন বৃত্ত: সাদা ২০% স্বচ্ছতা, ভেতরে ২০px আইকন।
/// - নিচে লেবেল: ১৩px, মাঝারি বোল্ড (w500), সাদা।
/// - ঐচ্ছিক পরিমাণ (amount) লেবেলের নিচে, ১২px, সাদা ৯০%।
/// - ট্যাপ করলে ভেতরের ইন্টারফেসে যাবে (onTap)। ট্যাপে রিপল ইফেক্ট থাকবে।
/// - বিনিয়োগ বাটন নেভি রঙের; তার আইকন ও পরিমাণ সোনালি (#E2B65A),
///   আইকন বৃত্ত সোনালি ২৫% স্বচ্ছতা।
///
/// রং:
///   জমা      #12805C
///   খরচ      #C23B4A
///   আয়      #0E7C86
///   বিনিয়োগ #0B1F4A  (সোনালি অ্যাকসেন্ট #E2B65A)
///
/// ব্যবহার:
/// HomeActionButtons(
///   onDeposit: () {},
///   onExpense: () {},
///   onIncome: () {},
///   onInvestment: () {},
///   depositAmount: '৳ 1,20,000',   // ঐচ্ছিক
///   expenseAmount: '৳ 35,500',
///   incomeAmount: '৳ 18,200',
///   investmentAmount: '৳ 50,000',
/// )

class ActionColors {
  static const Color deposit = Color(0xFF12805C);
  static const Color expense = Color(0xFFC23B4A);
  static const Color income = Color(0xFF0E7C86);
  static const Color investment = Color(0xFF0B1F4A);
  static const Color gold = Color(0xFFE2B65A);
}

class HomeActionButtons extends StatelessWidget {
  final VoidCallback? onDeposit;
  final VoidCallback? onExpense;
  final VoidCallback? onIncome;
  final VoidCallback? onInvestment;
  final String? depositAmount;
  final String? expenseAmount;
  final String? incomeAmount;
  final String? investmentAmount;

  const HomeActionButtons({
    super.key,
    this.onDeposit,
    this.onExpense,
    this.onIncome,
    this.onInvestment,
    this.depositAmount,
    this.expenseAmount,
    this.incomeAmount,
    this.investmentAmount,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionButton(
            label: 'জমা',
            icon: Icons.payments_outlined,
            color: ActionColors.deposit,
            amount: depositAmount,
            onTap: onDeposit,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionButton(
            label: 'খরচ',
            icon: Icons.shopping_bag_outlined,
            color: ActionColors.expense,
            amount: expenseAmount,
            onTap: onExpense,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionButton(
            label: 'আয়',
            icon: Icons.savings_outlined,
            color: ActionColors.income,
            amount: incomeAmount,
            onTap: onIncome,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionButton(
            label: 'বিনিয়োগ',
            icon: Icons.trending_up_rounded,
            color: ActionColors.investment,
            accent: ActionColors.gold, // শুধু বিনিয়োগে সোনালি
            amount: investmentAmount,
            onTap: onInvestment,
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color? accent; // দিলে আইকন ও পরিমাণ এই রঙে হবে
  final String? amount;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    this.accent,
    this.amount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color iconColor = accent ?? Colors.white;
    final Color circleColor = accent != null
        ? accent!.withOpacity(0.25)
        : Colors.white.withOpacity(0.2);
    final Color amountColor =
        accent ?? Colors.white.withOpacity(0.9);

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 88),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: circleColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                if (amount != null) ...[
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount!,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: amountColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}


// ==================== RECENT INVESTMENTS SLIDER DESIGN ====================

/// ------------------------------------------------------------
/// সাম্প্রতিক বিনিয়োগ – প্রিমিয়াম স্লাইডার
/// ------------------------------------------------------------
/// ব্যবহার:
///
/// RecentInvestmentsSlider(
///   items: [
///     RecentInvestment(
///       title: 'প্রজেক্টর',
///       personName: 'মোঃ সুজা উল করিম',
///       typeLabel: 'কিস্তিতে পণ্য',
///       amount: '৳ 10,000',
///       statusLabel: 'চলমান',
///     ),
///     RecentInvestment(
///       title: 'ইজিবাইক ব্যাটারি (KGF-150 MPR)',
///       personName: 'মোঃ জবাইদুল ইসলাম',
///       typeLabel: 'কিস্তিতে পণ্য',
///       amount: '৳ 40,000',
///       statusLabel: 'চলমান',
///     ),
///   ],
///   onSeeAll: () {},
/// )
///
/// ফন্ট: আপনার অ্যাপের থিমের ফন্টই ব্যবহার হবে। আমার ডিজাইনে
/// Hind Siliguri ছিল; চাইলে থিমে সেটি সেট করে নিন।

// ---------------------------- রং ----------------------------
class InvColors {
  static const Color navy = Color(0xFF0B1F4A); // কার্ড
  static const Color gold = Color(0xFFE2B65A); // টাকা, আইকন বর্ডার, সক্রিয় ডট
  static const Color goldDark = Color(0xFF8A6A1F); // "সব দেখুন"
  static const Color mint = Color(0xFF5EE0AA); // চলমান
  static const Color background = Color(0xFFF6F8FC); // পটভূমি
  static const Color subtitle = Color(0xFF5B6577); // হেডার সাবটাইটেল, "১০ সে."
  static const Color cardSubtext = Color(0xFFB7C3DD); // কার্ডের ছোট লেখা
  static const Color dotInactive = Color(0xFFC5CCDB);
  static const Color progressTrack = Color(0xFFDDE2EE);
}

// --------------------------- মডেল ---------------------------
class RecentInvestment {
  final String title;
  final String personName;
  final String typeLabel;
  final String amount;
  final String statusLabel;
  final VoidCallback? onTap;

  const RecentInvestment({
    required this.title,
    required this.personName,
    required this.typeLabel,
    required this.amount,
    this.statusLabel = 'চলমান',
    this.onTap,
  });
}

// -------------------------- সেকশন --------------------------
class RecentInvestmentsSlider extends StatefulWidget {
  final List<RecentInvestment> items;
  final VoidCallback? onSeeAll;
  final Duration autoSlideDuration;

  const RecentInvestmentsSlider({
    super.key,
    required this.items,
    this.onSeeAll,
    this.autoSlideDuration = const Duration(seconds: 10),
  });

  @override
  State<RecentInvestmentsSlider> createState() =>
      _RecentInvestmentsSliderState();
}

class _RecentInvestmentsSliderState extends State<RecentInvestmentsSlider>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _timer;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.82);
    _timer = AnimationController(vsync: this, duration: widget.autoSlideDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _goNext();
      });
    if (widget.items.length > 1) _timer.forward();
  }

  void _goNext() {
    if (!mounted || widget.items.length < 2) return;
    final next = (_current + 1) % widget.items.length;
    // ডান থেকে বামে স্লাইড হবে; শেষ কার্ডের পর আবার প্রথমটিতে ফিরবে।
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOutCubic,
    );
  }

  void _onPageChanged(int index) {
    setState(() => _current = index);
    // অটো বা হাতে স্লাইড, যেটাই হোক, টাইমার আবার ১০ সেকেন্ড থেকে শুরু।
    if (widget.items.length > 1) _timer.forward(from: 0);
  }

  @override
  void dispose() {
    _timer.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.autoSlideDuration.inSeconds;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: InvColors.background,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---------------- হেডার ----------------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: InvColors.navy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.trending_up_rounded,
                      color: InvColors.gold, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'সাম্প্রতিক বিনিয়োগ',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: InvColors.navy,
                          height: 1.3,
                        ),
                      ),
                      Text(
                        'সর্বশেষ যুক্ত হওয়া প্রজেক্ট',
                        style: TextStyle(
                          fontSize: 13,
                          color: InvColors.subtitle,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: widget.onSeeAll,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    child: Text(
                      'সব দেখুন',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: InvColors.goldDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ---------------- স্লাইডার ----------------
          SizedBox(
            height: 196, // শ্যাডোর জায়গাসহ
            child: PageView.builder(
              controller: _pageController,
              padEnds: false,
              clipBehavior: Clip.none,
              onPageChanged: _onPageChanged,
              itemCount: widget.items.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: EdgeInsets.only(
                    left: index == 0 ? 20 : 0,
                    right: 14,
                    bottom: 12,
                  ),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: index == _current ? 1.0 : 0.75,
                    child: _InvestmentCard(item: widget.items[index]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // ------------- ডট + প্রগ্রেস বার -------------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                ...List.generate(widget.items.length, (i) {
                  final active = i == _current;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.only(right: 12),
                    width: active ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? InvColors.gold : InvColors.dotInactive,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: AnimatedBuilder(
                      animation: _timer,
                      builder: (context, _) => LinearProgressIndicator(
                        value: widget.items.length > 1 ? _timer.value : 0,
                        minHeight: 4,
                        backgroundColor: InvColors.progressTrack,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            InvColors.navy),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${_toBangla(seconds)} সে.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: InvColors.subtitle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _toBangla(int n) {
    const en = '0123456789';
    const bn = '০১২৩৪৫৬৭৮৯';
    return n
        .toString()
        .split('')
        .map((c) => en.contains(c) ? bn[en.indexOf(c)] : c)
        .join();
  }
}

// ---------------------------- কার্ড ----------------------------
class _InvestmentCard extends StatelessWidget {
  final RecentInvestment item;

  const _InvestmentCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: InvColors.navy,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: InvColors.navy.withOpacity(0.28),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: InvColors.gold, width: 1.5),
                ),
                child: const Icon(Icons.shopping_bag_outlined,
                    color: InvColors.gold, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      item.personName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: InvColors.cardSubtext,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: InvColors.gold.withOpacity(0.35)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.typeLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: InvColors.cardSubtext,
                    ),
                  ),
                  Text(
                    item.amount,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: InvColors.gold,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF2ECC8C).withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.statusLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: InvColors.mint,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}


class SummaryColors {
  static const Color gradientStart = Color(0xFF0F2A4A);
  static const Color gradientMid = Color(0xFF1F4E8C);
  static const Color gradientEnd = Color(0xFF2E6FBE);
  static const Color savingsIcon = Color(0xFFC9B8FF);
  static const Color collectionIcon = Color(0xFF8FD3FF);
  static const Color investmentIcon = Color(0xFF9FE8C2);
  static const Color remainingIcon = Color(0xFFFFD36A);
}

class HomeSummaryCard extends StatelessWidget {
  final double totalSavings, totalCollection, totalInvestment, remainingDeposit;
  final VoidCallback? onTapSavings, onTapCollection, onTapInvestment, onTapRemaining;
  const HomeSummaryCard({super.key, required this.totalSavings, required this.totalCollection, required this.totalInvestment, required this.remainingDeposit, this.onTapSavings, this.onTapCollection, this.onTapInvestment, this.onTapRemaining});
  String _fmt(double value) => '৳ ${NumberFormat('#,##0').format(value)}';
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(18, 10, 18, 16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [SummaryColors.gradientStart, SummaryColors.gradientMid, SummaryColors.gradientEnd]),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [BoxShadow(color: SummaryColors.gradientStart.withOpacity(.3), blurRadius: 18, offset: const Offset(0, 9))],
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(25),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Column(children: [
            Expanded(child: _SummaryCell(icon: Icons.account_balance_wallet_rounded, iconColor: SummaryColors.savingsIcon, label: 'মোট সঞ্চয়', amount: _fmt(totalSavings), onTap: onTapSavings)),
            const _SummaryDivider(),
            Expanded(child: _SummaryCell(icon: Icons.paid_rounded, iconColor: SummaryColors.collectionIcon, label: 'মোট আদায়', amount: _fmt(totalCollection), onTap: onTapCollection)),
          ])),
          Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 2), color: Colors.white.withOpacity(.18)),
          Expanded(child: Column(children: [
            Expanded(child: _SummaryCell(icon: Icons.trending_up_rounded, iconColor: SummaryColors.investmentIcon, label: 'মোট বিনিয়োগ', amount: _fmt(totalInvestment), onTap: onTapInvestment)),
            const _SummaryDivider(),
            Expanded(child: _SummaryCell(icon: Icons.savings_rounded, iconColor: SummaryColors.remainingIcon, label: 'অবশিষ্ট জমা', amount: _fmt(remainingDeposit), onTap: onTapRemaining)),
          ])),
        ])),
      ),
    ),
  );
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();
  @override
  Widget build(BuildContext context) => Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 10), color: Colors.white.withOpacity(.14));
}

class _SummaryCell extends StatelessWidget {
  final IconData icon; final Color iconColor; final String label, amount; final VoidCallback? onTap;
  const _SummaryCell({required this.icon, required this.iconColor, required this.label, required this.amount, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(14),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: iconColor, size: 15), const SizedBox(width: 5), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11)))]),
      const SizedBox(height: 4),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(amount, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700))),
    ])),
  );
}

class CollectionItem {
  final String title; final double amount; final IconData icon; final Color color, tint; final VoidCallback? onTap;
  const CollectionItem({required this.title, required this.amount, required this.icon, required this.color, required this.tint, this.onTap});
}

Future<void> showCollectionSheet(BuildContext context, {required List<CollectionItem> items}) => showModalBottomSheet<void>(
  context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
  builder: (_) => _CollectionSheet(items: items),
);

class _CollectionSheet extends StatelessWidget {
  final List<CollectionItem> items;
  const _CollectionSheet({required this.items});
  static const navy = Color(0xFF0B1F4A), muted = Color(0xFF65718A), bg = Color(0xFFF5F7FC), border = Color(0xFFE3E8F1);
  String _money(double v) => '৳ ${NumberFormat('#,##0').format(v)}';
  @override
  Widget build(BuildContext context) {
    final total = items.fold<double>(0, (sum, item) => sum + item.amount);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .86),
      decoration: const BoxDecoration(color: bg, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(16, 9, 16, 18 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: const Color(0xFFC7CFDD), borderRadius: BorderRadius.circular(5)))),
        const SizedBox(height: 16),
        Row(children: [
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('মোট আদায়', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy)), SizedBox(height: 3), Text('মডিউল অনুযায়ী আদায়ের বিবরণ', style: TextStyle(fontSize: 12, color: muted))])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('সর্বমোট', style: TextStyle(fontSize: 11, color: muted)), Text(_money(total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF1F4E8C)))])
        ]),
        const SizedBox(height: 16),
        Flexible(child: ListView.separated(shrinkWrap: true, itemCount: items.length, separatorBuilder: (_, __) => const SizedBox(height: 9), itemBuilder: (context, index) {
          final item = items[index];
          return Material(color: Colors.white, borderRadius: BorderRadius.circular(17), child: InkWell(
            borderRadius: BorderRadius.circular(17), onTap: item.onTap == null ? null : () { Navigator.pop(context); item.onTap!(); },
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: border)), child: Row(children: [
              Container(width: 43, height: 43, decoration: BoxDecoration(color: item.tint, borderRadius: BorderRadius.circular(13)), child: Icon(item.icon, color: item.color, size: 22)),
              const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy)), const SizedBox(height: 3), Text('সংগৃহীত অর্থ', style: TextStyle(fontSize: 11, color: muted))])),
              Text(_money(item.amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)), const SizedBox(width: 5), const Icon(Icons.chevron_right_rounded, color: Color(0xFF8994A8), size: 20),
            ])),
          ));
        })),
        const SizedBox(height: 13),
        Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFE7EFFB), borderRadius: BorderRadius.circular(14)), child: const Row(children: [Icon(Icons.info_outline_rounded, color: Color(0xFF1F4E8C), size: 18), SizedBox(width: 8), Expanded(child: Text('প্রতিটি খাতের পরিমাণ সফলভাবে সংরক্ষিত আদায়ের ভিত্তিতে দেখানো হয়েছে।', style: TextStyle(fontSize: 11, color: navy)))])),
      ]),
    );
  }
}
