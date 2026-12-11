// pubspec.yaml এ যোগ করুন:
//   dependencies:
//     google_fonts: ^6.2.1
//     intl: ^0.19.0   (ঐচ্ছিক)
//
// ব্যবহার: এই ফাইলের IncomePage() আপনার অ্যাপের যেকোনো রাউটে বসান।

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';
import '../services/report_service.dart';
import '../models/report_model.dart';

// ───────────── রং ও থিম ─────────────
class AppColors {
  static const navy = Color(0xFF0B1F3F);
  static const purple = Color(0xFF2B1A63);
  static const gold = Color(0xFFE6B450);
  static const goldLight = Color(0xFFF5D78A);
  static const bg = Color(0xFFF3F5FA);
  static const muted = Color(0xFF5A6785);
  static const green = Color(0xFF116B38);
  static const greenBg = Color(0xFFDDF3E6);
  static const amberBg = Color(0xFFFFF0CC);
  static const amberText = Color(0xFF8A5A00);
  static const pdfRed = Color(0xFFB3261E);
  static const excelGreen = Color(0xFF117A45);
  static const track = Color(0xFFE4E8F2);
}

const headerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.navy, AppColors.purple],
);

TextStyle ts(double size, {FontWeight w = FontWeight.w400, Color c = AppColors.navy}) =>
    GoogleFonts.hindSiliguri(fontSize: size, fontWeight: w, color: c);

// ───────────── ডেটা মডেল ─────────────
enum Status { ongoing, done }

class Project {
  final String name, dateText, startDate, endDate;
  final int profit;
  final Status status;
  final double progress;
  final List<Installment> installments;
  final DateTime? date;
  const Project(this.name, this.dateText, this.profit, this.status,
      {this.startDate = '', this.endDate = '', this.progress = 1, this.installments = const [], this.date});
}

class Installment {
  final String title, time;
  final int amount;
  const Installment(this.title, this.time, this.amount);
}

class Category {
  final String name, letter;
  final int amount, ongoing, done;
  final Color tileBg, tileFg;
  final List<Project> projects;
  const Category(this.name, this.letter, this.amount, this.ongoing, this.done,
      this.tileBg, this.tileFg, this.projects);
}

int _money(dynamic value) => ReportSummary.number(value).round();
String _value(Map<String, dynamic> row, List<String> keys, [String fallback = '']) {
  for (final key in keys) {
    final v = row[key];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
  }
  return fallback;
}
DateTime? _dateOf(dynamic value) {
  if (value == null) return null;
  final raw = value.toString().trim();
  return DateTime.tryParse(raw) ?? DateFormat('dd/MM/yyyy').tryParse(raw) ?? DateFormat('dd-MM-yyyy').tryParse(raw) ?? DateFormat('yyyy-MM-dd').tryParse(raw);
}

Future<List<Category>> _loadIncomeCategories() async {
  final report = await ReportService.load(forceRefresh: true);
  final txs = report.transactions;
  final buckets = <String, List<Project>>{
    'বিনিয়োগ প্রকল্প': [], 'কিস্তি বিক্রয়': [], 'স্টক ব্যবসা': [],
    'ডিলারশিপ': [], 'অনলাইন ব্যবসা': [], 'অন্যান্য আয়': [],
  };
  const colors = <String, List<Color>>{
    'বিনিয়োগ প্রকল্প': [Color(0xFFFFF0CC), Color(0xFF8A5A00)],
    'কিস্তি বিক্রয়': [Color(0xFFDDF3F0), Color(0xFF0B6B63)],
    'স্টক ব্যবসা': [Color(0xFFE7E1FB), Color(0xFF4C2A9A)],
    'ডিলারশিপ': [Color(0xFFFFE3DA), Color(0xFFB23A12)],
    'অনলাইন ব্যবসা': [Color(0xFFDCE9FF), Color(0xFF1E3A8A)],
    'অন্যান্য আয়': [Color(0xFFFBE0F0), Color(0xFF9B1B63)],
  };
  // Completed investment profit is taken from the investment register, not principal.
  for (final row in report.investments) {
    final status = _value(row, ['Status', 'status']);
    final profit = _money(_value(row, ['ProfitAmount', 'profitAmount']));
    if (profit <= 0) continue;
    final date = _dateOf(_value(row, ['CompletionDate', 'completionDate', 'EndDate', 'endDate', 'Date', 'StartDate']));
    final done = status == 'সম্পন্ন' || status.toLowerCase() == 'completed';
    buckets['বিনিয়োগ প্রকল্প']!.add(Project(
      _value(row, ['ProjectName', 'projectName'], 'বিনিয়োগ প্রজেক্ট'),
      date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), profit,
      done ? Status.done : Status.ongoing,
      startDate: _value(row, ['StartDate', 'startDate']),
      endDate: _value(row, ['EndDate', 'endDate', 'CompletionDate', 'completionDate']),
      progress: done ? 1 : .5, date: date,
    ));
  }
  // Installment profit is sale price less product cost; payment history is real collection history.
  final contracts = report.installments['contracts'] is List ? (report.installments['contracts'] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList() : <Map<String,dynamic>>[];
  final payments = report.installments['payments'] is List ? (report.installments['payments'] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList() : <Map<String,dynamic>>[];
  for (final row in contracts) {
    final id = _value(row, ['ContractID', 'contractId', 'id']);
    final related = payments.where((p) => _value(p, ['ContractID', 'contractId']) == id).toList();
    final profit = (_money(_value(row, ['SalePrice', 'salePrice'])) - _money(_value(row, ['CostPrice', 'costPrice']))).clamp(0, 1 << 30).toInt();
    if (profit <= 0) continue;
    final paid = related.fold<int>(0, (sum, p) => sum + _money(p['Amount'] ?? p['amount']));
    final sale = _money(_value(row, ['SalePrice', 'salePrice']));
    final statusText = _value(row, ['Status', 'status']);
    final done = statusText == 'সম্পন্ন' || statusText.toLowerCase() == 'completed' || (sale > 0 && paid + _money(row['DownPayment']) >= sale);
    final history = related.map((p) {
      final dt = _dateOf(p['PaymentDate'] ?? p['paymentDate'] ?? p['date']);
      return Installment(_value(p, ['Note', 'note'], 'কিস্তি আদায়'), dt == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(dt), _money(p['Amount'] ?? p['amount']));
    }).toList();
    final date = _dateOf(_value(row, ['StartDate', 'startDate', 'Date', 'date']));
    buckets['কিস্তি বিক্রয়']!.add(Project(_value(row, ['ProductName', 'productName'], 'কিস্তি প্রজেক্ট'),
      date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), profit,
      done ? Status.done : Status.ongoing, startDate: _value(row, ['StartDate','startDate']),
      endDate: _value(row, ['EndDate','endDate']), progress: sale == 0 ? 0 : ((paid + _money(row['DownPayment'])) / sale).clamp(0.0, 1.0).toDouble(),
      installments: history, date: date));
  }
  // Central ledger rows carry source identifiers for dealership/online-business and other income.
  for (final row in txs) {
    final type = _value(row, ['Type','type','TransactionType']).toLowerCase();
    final status = _value(row, ['Status','status']).toLowerCase();
    if (!(type.contains('আয়') || type.contains('আয়') || type == 'income' || type == 'deposit') ||
        status.contains('due') || status.contains('বকেয়া') || status.contains('unpaid')) continue;
    final source = _value(row, ['source','Source']).toLowerCase();
    final note = _value(row, ['Note','note']);
    String category = 'অন্যান্য আয়';
    if (source.contains('dealership') || note.contains('ডিলারশিপ')) category = 'ডিলারশিপ';
    else if (source.contains('online_business') || note.contains('অনলাইন ব্যবসা')) category = 'অনলাইন ব্যবসা';
    else if (source.contains('stock') || note.contains('স্টক')) category = 'স্টক ব্যবসা';
    // Investment and installment records are already represented by their source registers.
    if (note.contains('কমিশন আয়')) continue;
    final amount = _money(row['Amount'] ?? row['amount']);
    if (amount <= 0) continue;
    final date = _dateOf(row['Date'] ?? row['date']);
    final name = _value(row, ['ProjectName','projectName','Note','note','MemberName','memberName'], category);
    buckets[category]!.add(Project(name, date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), amount,
      Status.done, startDate: date == null ? '' : DateFormat('dd MMM yyyy').format(date),
      endDate: date == null ? '' : DateFormat('dd MMM yyyy').format(date), date: date,
      installments: [Installment('আয় জমা', date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), amount)]));
  }
  final names = buckets.keys.toList();
  const letters = ['বি','কি','স্ট','ডি','অ','আ'];
  return List.generate(names.length, (i) {
    final name = names[i]; final projects = buckets[name]!;
    final amount = projects.fold<int>(0, (sum, p) => sum + p.profit);
    return Category(name, letters[i], amount,
      projects.where((p) => p.status == Status.ongoing).length,
      projects.where((p) => p.status == Status.done).length,
      colors[name]![0], colors[name]![1], projects);
  });
}

const months = ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'];

// ───────────── সাধারণ উইজেট ─────────────
class RoundIconBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const RoundIconBtn(this.icon, this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: Colors.white.withOpacity(.12), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      );
}

class WhiteCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Border? border;
  final VoidCallback? onTap;
  const WhiteCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.border, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: border,
            boxShadow: [BoxShadow(color: AppColors.navy.withOpacity(.07), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  final double size;
  const Pill(this.text, this.bg, this.fg, {super.key, this.size = 12});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: ts(size, w: FontWeight.w600, c: fg)),
      );
}

class IconTile extends StatelessWidget {
  final String letter;
  final Color bg, fg;
  final double size;
  const IconTile(this.letter, this.bg, this.fg, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Text(letter, style: ts(18, w: FontWeight.w700, c: fg)),
      );
}

String bn(int n) {
  const d = '০১২৩৪৫৬৭৮৯';
  final s = n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d$)'), (m) => '${m[1]},');
  return s.split('').map((c) => RegExp(r'\d').hasMatch(c) ? d[int.parse(c)] : c).join();
}

// ───────────── স্ক্রিন ১: আয় (হোম) ─────────────
class IncomePage extends StatefulWidget {
  const IncomePage({super.key});
  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  int selectedMonth = DateTime.now().month - 1;
  DateTimeRange? range;
  List<Category> categories = [];
  bool loading = true;
  String? loadError;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try { final rows = await _loadIncomeCategories(); if (mounted) setState(() { categories = rows; loading = false; }); }
    catch (e) { if (mounted) setState(() { loadError = e.toString(); loading = false; }); }
  }
  List<Category> get filteredCategories => categories.map((c) {
    final rows = c.projects.where((p) {
      final d = p.date;
      if (d == null) return false;
      if (range != null) return !d.isBefore(range!.start) && d.isBefore(range!.end.add(const Duration(days: 1))); 
      return d.year == DateTime.now().year && d.month == selectedMonth + 1;
    }).toList();
    return Category(c.name,c.letter,rows.fold<int>(0,(s,p)=>s+p.profit),rows.where((p)=>p.status==Status.ongoing).length,
      rows.where((p)=>p.status==Status.done).length,c.tileBg,c.tileFg,rows);
  }).toList();
  int get total => filteredCategories.fold(0, (a, c) => a + c.amount);
  int get topIndex { final list=filteredCategories; if(list.isEmpty)return 0; int best=0; for(int i=1;i<list.length;i++){if(list[i].amount>list[best].amount)best=i;} return best; }

  Future<void> pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(DateTime.now().year + 5, 12, 31),
      initialDateRange: range,
    );
    if (r != null) setState(() => range = r);
  }

  String get rangeText => range == null ? '${months[selectedMonth]} ${bn(DateTime.now().year)}' : '${range!.start.day}/${range!.start.month}/${range!.start.year} – ${range!.end.day}/${range!.end.month}/${range!.end.year}';

  void openExport({bool pdf = true}) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ExportSheet(periodText: rangeText, categories: filteredCategories, initialPdf: pdf),
      );

  @override
  Widget build(BuildContext context) {
    final visibleCategories = filteredCategories;
    final share = visibleCategories.map((c) => c.amount).toList();
    const barColors = [AppColors.gold, Color(0xFF6FA8FF), Color(0xFF7ED6A5), Color(0xFFFF9F7A), Color(0xFFC79BFF), Color(0xFF9AA7C2)];
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        Container(
          decoration: const BoxDecoration(gradient: headerGradient),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 28),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.maybePop(context)),
              Column(children: [
                Text('আয়', style: ts(20, w: FontWeight.w700, c: Colors.white)),
                Text('সব খাত থেকে আপনার আয়', style: ts(12, c: Colors.white70)),
              ]),
              RoundIconBtn(Icons.refresh, 'রিফ্রেশ', _load),
            ]),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF4C2A9A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.gold.withOpacity(.35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${range == null ? '${months[selectedMonth]} ${bn(DateTime.now().year)}' : rangeText} এর মোট মুনাফা', style: ts(14, c: Colors.white70)),
                  const Pill('▲ ১২%', AppColors.gold, AppColors.navy),
                ]),
                Text('৳ ${bn(total)}', style: ts(38, w: FontWeight.w700, c: Colors.white)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    height: 6,
                    child: Row(children: [
                      for (int i = 0; i < share.length; i++)
                        Expanded(flex: share[i] <= 0 ? 1 : share[i], child: Container(margin: const EdgeInsets.only(right: 4), color: barColors[i])),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                Text('নির্বাচিত সময়ের প্রকৃত আয়ের সারাংশ', style: ts(12, c: Colors.white70)),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
            // মাস সিলেক্টর
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: months.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => setState(() { selectedMonth = i; range = null; }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selectedMonth ? AppColors.navy : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(months[i], style: ts(13, w: FontWeight.w600, c: i == selectedMonth ? Colors.white : AppColors.navy)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            // তারিখ ফিল্টার
            WhiteCard(
              onTap: pickRange,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('তারিখ অনুযায়ী ফিল্টার', style: ts(13, c: AppColors.muted)),
                  Text(rangeText, style: ts(15, w: FontWeight.w600)),
                ]),
                const IconTile('', Color(0xFFFBF1D9), Color(0xFF8A6410), size: 40)._withIcon(Icons.date_range),
              ]),
            ),
            const SizedBox(height: 14),
            // এক্সপোর্ট বাটন
            Row(children: [
              Expanded(child: _ExportBtn('PDF ডাউনলোড', AppColors.pdfRed, () => openExport(pdf: true))),
              const SizedBox(width: 10),
              Expanded(child: _ExportBtn('Excel ডাউনলোড', AppColors.excelGreen, () => openExport(pdf: false))),
            ]),
            const SizedBox(height: 14),
            if (loading) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
            else if (loadError != null) WhiteCard(child: Column(children: [Text('আয়ের তথ্য লোড করা যায়নি', style: ts(15,w:FontWeight.w700)), Text(loadError!, style: ts(12,c:AppColors.muted)), TextButton(onPressed:_load, child: const Text('আবার চেষ্টা করুন'))]))
            else Text('আয়ের খাত সমূহ', style: ts(16, w: FontWeight.w700)),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleCategories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 160),
              itemBuilder: (_, i) {
                final c = visibleCategories[i];
                final isTop = c.amount > 0 && i == topIndex;
                return WhiteCard(
                  border: isTop ? Border.all(color: AppColors.gold, width: 1.5) : null,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CategoryPage(category: c))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      IconTile(c.letter, c.tileBg, c.tileFg),
                      const Icon(Icons.chevron_right, color: AppColors.gold),
                    ]),
                    const SizedBox(height: 8),
                    Text(c.name, style: ts(13, c: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (isTop)
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [AppColors.gold, AppColors.goldLight]),
                          borderRadius: BorderRadius.circular(99)),
                        child: Text('★ সবচেয়ে লাভজনক', style: ts(11, w: FontWeight.w600, c: const Color(0xFF4A3200))),
                      ),
                    const Spacer(),
                    Text('৳ ${bn(c.amount)}', style: ts(20, w: FontWeight.w700)),
                    Text('${bn(c.ongoing)} চলমান · ${bn(c.done)} সম্পন্ন', style: ts(12, c: AppColors.muted)),
                  ]),
                );
              },
            ),
          ]),
        ),
      ]),
    );
  }
}

// IconTile এ আইকন বসানোর ছোট এক্সটেনশন
extension on IconTile {
  Widget _withIcon(IconData icon) => Container(
        width: size, height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: fg, size: 20),
      );
}

class _ExportBtn extends StatelessWidget {
  final String text;
  final Color color;
  final VoidCallback onTap;
  const _ExportBtn(this.text, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 46,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.download, size: 18),
          label: Text(text, style: ts(14, w: FontWeight.w600, c: Colors.white)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color, foregroundColor: Colors.white, elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        ),
      );
}

// ───────────── স্ক্রিন ২: খাতের ভেতর ─────────────
class CategoryPage extends StatefulWidget {
  final Category category;
  const CategoryPage({super.key, required this.category});
  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  int tab = 0; // 0 সব, 1 চলমান, 2 সম্পন্ন
  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final list = c.projects.where((p) => tab == 0 || (tab == 1 ? p.status == Status.ongoing : p.status == Status.done)).toList();
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        Container(
          decoration: const BoxDecoration(gradient: headerGradient),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.pop(context)),
              Flexible(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(18, w: FontWeight.w700, c: Colors.white))),
              RoundIconBtn(Icons.tune, 'ফিল্টার', () {}),
            ]),
            const SizedBox(height: 14),
            Text('নির্বাচিত সময় · মোট আয়', style: ts(13, c: Colors.white70)),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('৳ ${bn(c.amount)}', style: ts(36, w: FontWeight.w700, c: Colors.white)),
              const SizedBox(width: 8),
              Text('▲ ৮%', style: ts(14, c: AppColors.gold)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _Stat('চলমান', '${bn(c.ongoing)}টি'),
              const SizedBox(width: 10),
              _Stat('সম্পন্ন', '${bn(c.done)}টি'),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Row(children: [
            for (final e in ['সব', 'চলমান', 'সম্পন্ন'].asMap().entries) ...[
              GestureDetector(
                onTap: () => setState(() => tab = e.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: tab == e.key ? AppColors.navy : Colors.white,
                    borderRadius: BorderRadius.circular(99)),
                  child: Text(e.value, style: ts(13, w: FontWeight.w600, c: tab == e.key ? Colors.white : AppColors.navy)),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ]),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final p = list[i];
              final done = p.status == Status.done;
              return WhiteCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailPage(project: p))),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(child: Row(children: [
                    IconTile(p.name.characters.isNotEmpty ? 'প্র' : '', c.tileBg, c.tileFg),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w600)),
                      Text(p.dateText, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, c: AppColors.muted)),
                    ])),
                  ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('+৳ ${bn(p.profit)}', style: ts(15, w: FontWeight.w700, c: AppColors.green)),
                    const SizedBox(height: 4),
                    done
                        ? const Pill('সম্পন্ন', AppColors.greenBg, AppColors.green)
                        : const Pill('চলমান', AppColors.amberBg, AppColors.amberText),
                  ]),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.1), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ts(12, c: Colors.white70)),
            Text(value, style: ts(15, w: FontWeight.w700, c: Colors.white)),
          ]),
        ),
      );
}

// ───────────── স্ক্রিন ৩: প্রজেক্ট হিস্ট্রি ─────────────
class ProjectDetailPage extends StatelessWidget {
  final Project project;
  const ProjectDetailPage({super.key, required this.project});
  @override
  Widget build(BuildContext context) {
    final done = project.status == Status.done;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        Container(
          decoration: const BoxDecoration(gradient: headerGradient),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.pop(context)),
              Flexible(child: Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(18, w: FontWeight.w700, c: Colors.white))),
              done
                  ? const Pill('সম্পন্ন', AppColors.greenBg, AppColors.green)
                  : const Pill('চলমান', AppColors.amberBg, AppColors.amberText),
            ]),
            const SizedBox(height: 14),
            Text(done ? 'মোট প্রফিট' : 'এখন পর্যন্ত প্রফিট', style: ts(13, c: Colors.white70)),
            Text('৳ ${bn(project.profit)}', style: ts(36, w: FontWeight.w700, c: Colors.white)),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            WhiteCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('শুরুর তারিখ', style: ts(13, c: AppColors.muted)),
                    Text(project.startDate, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700)),
                  ])),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('শেষের তারিখ', style: ts(13, c: AppColors.muted)),
                    Text(project.endDate, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700)),
                  ])),
                ]),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: LinearProgressIndicator(
                    value: done ? 1 : project.progress, minHeight: 8,
                    backgroundColor: AppColors.track,
                    valueColor: const AlwaysStoppedAnimation(AppColors.gold)),
                ),
                const SizedBox(height: 8),
                Text(done ? '১০০% সম্পন্ন' : '${bn((project.progress * 100).round())}% সম্পন্ন · ১১ দিন পার',
                    style: ts(13, c: AppColors.muted)),
              ]),
            ),
            const SizedBox(height: 14),
            Text('আয়ের ইতিহাস', style: ts(16, w: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final i in project.installments) ...[
              WhiteCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.title, style: ts(15, w: FontWeight.w700)),
                    Text(i.time, style: ts(13, c: AppColors.muted)),
                  ]),
                  Text('+৳ ${bn(i.amount)}', style: ts(15, w: FontWeight.w700, c: AppColors.green)),
                ]),
              ),
              const SizedBox(height: 12),
            ],
          ]),
        ),
      ]),
    );
  }
}

// ───────────── স্ক্রিন ৪: ডাউনলোড বটম-শিট ─────────────
class ExportSheet extends StatefulWidget {
  final String periodText;
  final List<Category> categories;
  final bool initialPdf;
  const ExportSheet({super.key, required this.periodText, required this.categories, this.initialPdf = true});
  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  bool isPdf = true;
  bool summary = true, history = true, sheets = true;
  @override
  void initState() { super.initState(); isPdf = widget.initialPdf; }

  Widget _format(String label, String sub, Color color, bool selected, VoidCallback onTap) => Expanded(
        child: WhiteCard(
          onTap: onTap,
          border: selected ? Border.all(color: color, width: 2) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ts(18, w: FontWeight.w700, c: color)),
            Text(sub, style: ts(13, c: AppColors.muted)),
          ]),
        ),
      );

  Widget _toggle(String text, bool v, ValueChanged<bool> on) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(text, style: ts(15)),
          Switch(value: v, onChanged: on, activeColor: AppColors.gold),
        ],
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(20, 22, 20, 28 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFC9D0E0), borderRadius: BorderRadius.circular(9)))),
          const SizedBox(height: 16),
          Text('রিপোর্ট ডাউনলোড', style: ts(20, w: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(children: [
            _format('PDF', 'প্রিন্ট ও শেয়ারের জন্য', AppColors.pdfRed, isPdf, () => setState(() => isPdf = true)),
            const SizedBox(width: 10),
            _format('Excel', 'হিসাব ও বিশ্লেষণের জন্য', AppColors.excelGreen, !isPdf, () => setState(() => isPdf = false)),
          ]),
          const SizedBox(height: 14),
          WhiteCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('সময়কাল', style: ts(13, c: AppColors.muted)),
              Text(widget.periodText, style: ts(15, w: FontWeight.w700)),
            ]),
          ),
          const SizedBox(height: 14),
          WhiteCard(
            child: Column(children: [
              _toggle('খাতভিত্তিক সারাংশ', summary, (v) => setState(() => summary = v)),
              _toggle('প্রজেক্টের পূর্ণ হিস্ট্রি', history, (v) => setState(() => history = v)),
              _toggle('চলমান ও সম্পন্ন আলাদা শীট', sheets, (v) => setState(() => sheets = v)),
            ]),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity, height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.gold, AppColors.goldLight]),
                borderRadius: BorderRadius.circular(16)),
              child: TextButton(
                onPressed: () async {
                  if (!summary && !history && !sheets) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কমপক্ষে একটি রিপোর্ট অংশ নির্বাচন করুন।'))); return;
                  }
                  try {
                    final bytes = isPdf ? await _makePdf(categories, periodText, summary, history, sheets) : _makeExcel(categories, periodText, summary, history, sheets);
                    final name = 'income_report_${DateTime.now().millisecondsSinceEpoch}.${isPdf ? 'pdf' : 'xlsx'}';
                    final mime = isPdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
                    await Share.shareXFiles([XFile.fromData(bytes, name: name, mimeType: mime)], text: 'আয় রিপোর্ট');
                    if (mounted) Navigator.pop(context);
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('রিপোর্ট তৈরি করা যায়নি: $e')));
                  }
                },
                child: Text('ডাউনলোড করুন', style: ts(16, w: FontWeight.w700, c: const Color(0xFF3A2800))),
              ),
            ),
          ),
        ]))));
}



Future<Uint8List> _makePdf(List<Category> categories, String period, bool summary, bool history, bool split) async {
  final doc = pw.Document();
  final fontData = await rootBundle.load('assets/fonts/NotoSansBengali-Regular.ttf');
  final font = pw.Font.ttf(fontData);
  final bold = font;
  final styles = pw.TextStyle(font: font, fontSize: 10);
  pw.Widget txt(String value, {bool isBold = false, double size = 10}) => pw.Text(value, style: pw.TextStyle(font: isBold ? bold : font, fontSize: size));
  final all = categories.expand((c) => c.projects.map((p) => MapEntry(c.name, p))).toList();
  doc.addPage(pw.MultiPage(build: (_) => [
    txt('আয় রিপোর্ট', isBold: true, size: 20), txt('সময়কাল: $period'), pw.SizedBox(height: 12),
    if (summary) ...[
      txt('খাতভিত্তিক সারাংশ', isBold: true, size: 14),
      pw.Table.fromTextArray(headers: ['খাত','মোট আয়','চলমান','সম্পন্ন'], data: categories.map((c)=>[c.name,'৳ ${c.amount}', '${c.ongoing}', '${c.done}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles), pw.SizedBox(height: 12),
    ],
    if (history) ...[
      txt('প্রজেক্টের পূর্ণ হিস্ট্রি', isBold: true, size: 14),
      pw.Table.fromTextArray(headers: ['খাত','প্রজেক্ট','তারিখ','অবস্থা','প্রফিট'], data: all.map((e)=>[e.key,e.value.name,e.value.dateText,e.value.status==Status.done?'সম্পন্ন':'চলমান','৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles), pw.SizedBox(height: 12),
      for (final entry in all.where((e)=>e.value.installments.isNotEmpty)) ...[
        txt(entry.value.name, isBold: true),
        pw.Table.fromTextArray(headers: ['আয়ের বিবরণ','তারিখ','পরিমাণ'], data: entry.value.installments.map((i)=>[i.title,i.time,'৳ ${i.amount}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
      ],
    ],
    if (split) ...[
      txt('চলমান প্রজেক্ট', isBold: true, size: 14),
      pw.Table.fromTextArray(headers: ['খাত','প্রজেক্ট','প্রফিট'], data: all.where((e)=>e.value.status==Status.ongoing).map((e)=>[e.key,e.value.name,'৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
      txt('সম্পন্ন প্রজেক্ট', isBold: true, size: 14),
      pw.Table.fromTextArray(headers: ['খাত','প্রজেক্ট','প্রফিট'], data: all.where((e)=>e.value.status==Status.done).map((e)=>[e.key,e.value.name,'৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
    ],
  ]));
  return Uint8List.fromList(await doc.save());
}

Uint8List _makeExcel(List<Category> categories, String period, bool summary, bool history, bool split) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet();
  if (defaultSheet != null) excel.delete(defaultSheet);
  void addSheet(String name, List<List<String>> rows) {
    final sheet = excel[name];
    for (var r=0; r<rows.length; r++) {
      for (var c=0; c<rows[r].length; c++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex:c,rowIndex:r)).value = TextCellValue(rows[r][c]);
      }
    }
  }
  if (summary) addSheet('খাতভিত্তিক সারাংশ', [['সময়কাল',period],['খাত','মোট আয়','চলমান','সম্পন্ন'], ...categories.map((c)=>[c.name,'${c.amount}','${c.ongoing}','${c.done}'])]);
  final all = categories.expand((c)=>c.projects.map((p)=>MapEntry(c.name,p))).toList();
  if (history) addSheet('প্রজেক্ট হিস্ট্রি', [['খাত','প্রজেক্ট','তারিখ','শুরুর তারিখ','শেষের তারিখ','অবস্থা','প্রফিট','আয়ের বিবরণ','আয়ের তারিখ','পরিমাণ'], ...all.expand((e)=> e.value.installments.isEmpty ? [[e.key,e.value.name,e.value.dateText,e.value.startDate,e.value.endDate,e.value.status==Status.done?'সম্পন্ন':'চলমান','${e.value.profit}','','','']] : e.value.installments.map((i)=>[e.key,e.value.name,e.value.dateText,e.value.startDate,e.value.endDate,e.value.status==Status.done?'সম্পন্ন':'চলমান','${e.value.profit}',i.title,i.time,'${i.amount}']))]);
  if (split) {
    for (final status in Status.values) {
      final name = status==Status.ongoing ? 'চলমান' : 'সম্পন্ন';
      addSheet(name, [['খাত','প্রজেক্ট','তারিখ','প্রফিট'], ...all.where((e)=>e.value.status==status).map((e)=>[e.key,e.value.name,e.value.dateText,'${e.value.profit}'])]);
    }
  }
  return Uint8List.fromList(excel.encode()!);
}
