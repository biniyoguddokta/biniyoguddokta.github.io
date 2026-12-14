// pubspec.yaml এ যোগ করুন:
//   dependencies:
//     google_fonts: ^6.2.1
//     intl: ^0.19.0
//
// ব্যবহার:
//   মেম্বার (শুধু দেখা):  IncomePage()
//   অ্যাডমিন (এডিট/ডিলিট): IncomePage(
//       isAdmin: true,
//       onEditProject: (p, name, profit) async { /* API কল */ return true; },
//       onDeleteProject: (p) async { /* API কল */ return true; },
//   )
//   p.source = 'investment' | 'installment' | 'ledger',  p.id = রেকর্ডের আইডি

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

// ───────────── রং ও থিম (অপরিবর্তিত) ─────────────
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

const goldGradient = LinearGradient(colors: [AppColors.gold, AppColors.goldLight]);

TextStyle ts(double size, {FontWeight w = FontWeight.w400, Color c = AppColors.navy}) =>
    GoogleFonts.hindSiliguri(fontSize: size, fontWeight: w, color: c);

// ───────────── ডেটা মডেল ─────────────
enum Status { ongoing, done }

class Project {
  final String name, dateText, startDate, endDate;
  final String id, source; // অ্যাডমিন এডিট/ডিলিটের জন্য
  final int profit;
  final Status status;
  final double progress;
  final List<Installment> installments;
  final DateTime? date;
  const Project(this.name, this.dateText, this.profit, this.status,
      {this.startDate = '',
      this.endDate = '',
      this.progress = 1,
      this.installments = const [],
      this.date,
      this.id = '',
      this.source = ''});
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

// ───────────── অ্যাডমিন কনফিগ ─────────────
typedef ProjectEdit = Future<bool> Function(Project p, String name, int profit);
typedef ProjectDelete = Future<bool> Function(Project p);

class AdminConfig {
  final bool isAdmin;
  final ProjectEdit? onEdit;
  final ProjectDelete? onDelete;
  const AdminConfig({this.isAdmin = false, this.onEdit, this.onDelete});
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg, style: ts(14, c: Colors.white)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navy,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
}

Future<bool> adminDelete(BuildContext context, Project p, AdminConfig a) async {
  final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppColors.pdfRed.withOpacity(.1), shape: BoxShape.circle),
              child: const Icon(Icons.delete_outline, color: AppColors.pdfRed, size: 22),
            ),
            const SizedBox(width: 10),
            Text('ডিলিট নিশ্চিত করুন', style: ts(17, w: FontWeight.w700)),
          ]),
          content: Text('"${p.name}" স্থায়ীভাবে মুছে যাবে। এটি আর ফেরানো যাবে না।', style: ts(14, c: AppColors.muted)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('বাতিল', style: ts(14, w: FontWeight.w600, c: AppColors.muted))),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.pdfRed, foregroundColor: Colors.white, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text('ডিলিট', style: ts(14, w: FontWeight.w600, c: Colors.white)),
            ),
          ],
        ),
      ) ??
      false;
  if (!ok || !context.mounted) return false;
  if (a.onDelete == null) {
    _snack(context, 'ডিলিট API সংযুক্ত করা হয়নি');
    return false;
  }
  try {
    final done = await a.onDelete!(p);
    if (context.mounted) _snack(context, done ? 'সফলভাবে ডিলিট হয়েছে' : 'ডিলিট করা যায়নি');
    return done;
  } catch (e) {
    if (context.mounted) _snack(context, 'ডিলিট করা যায়নি: $e');
    return false;
  }
}

Future<bool> adminEdit(BuildContext context, Project p, AdminConfig a) async {
  final nameCtrl = TextEditingController(text: p.name);
  final profitCtrl = TextEditingController(text: p.profit.toString());
  InputDecoration deco(String label, IconData icon) => InputDecoration(
        labelText: label,
        labelStyle: ts(13, c: AppColors.muted),
        prefixIcon: Icon(icon, color: AppColors.gold, size: 20),
        filled: true,
        fillColor: AppColors.bg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.gold, width: 1.5)),
      );
  final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppColors.amberBg, shape: BoxShape.circle),
              child: const Icon(Icons.edit_outlined, color: AppColors.amberText, size: 22),
            ),
            const SizedBox(width: 10),
            Text('তথ্য এডিট করুন', style: ts(17, w: FontWeight.w700)),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameCtrl, style: ts(15), decoration: deco('প্রজেক্টের নাম', Icons.title)),
            const SizedBox(height: 12),
            TextField(
              controller: profitCtrl,
              style: ts(15),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: deco('প্রফিট (৳)', Icons.payments_outlined),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('বাতিল', style: ts(14, w: FontWeight.w600, c: AppColors.muted))),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy, foregroundColor: Colors.white, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text('সংরক্ষণ', style: ts(14, w: FontWeight.w600, c: Colors.white)),
            ),
          ],
        ),
      ) ??
      false;
  final newName = nameCtrl.text.trim();
  final newProfit = int.tryParse(profitCtrl.text.trim()) ?? p.profit;
  nameCtrl.dispose();
  profitCtrl.dispose();
  if (!ok || !context.mounted) return false;
  if (newName.isEmpty) {
    _snack(context, 'নাম খালি রাখা যাবে না');
    return false;
  }
  if (a.onEdit == null) {
    _snack(context, 'এডিট API সংযুক্ত করা হয়নি');
    return false;
  }
  try {
    final done = await a.onEdit!(p, newName, newProfit);
    if (context.mounted) _snack(context, done ? 'সফলভাবে আপডেট হয়েছে' : 'আপডেট করা যায়নি');
    return done;
  } catch (e) {
    if (context.mounted) _snack(context, 'আপডেট করা যায়নি: $e');
    return false;
  }
}

// ───────────── ডেটা লোড (অপরিবর্তিত লজিক) ─────────────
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
  return DateTime.tryParse(raw) ??
      DateFormat('dd/MM/yyyy').tryParse(raw) ??
      DateFormat('dd-MM-yyyy').tryParse(raw) ??
      DateFormat('yyyy-MM-dd').tryParse(raw);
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
      id: _value(row, ['InvestmentID', 'investmentId', 'ProjectID', 'projectId', 'ID', 'id']),
      source: 'investment',
    ));
  }
  // Installment profit is sale price less product cost; payment history is real collection history.
  final contracts = report.installments['contracts'] is List
      ? (report.installments['contracts'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
  final payments = report.installments['payments'] is List
      ? (report.installments['payments'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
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
        done ? Status.done : Status.ongoing,
        startDate: _value(row, ['StartDate', 'startDate']),
        endDate: _value(row, ['EndDate', 'endDate']),
        progress: sale == 0 ? 0 : ((paid + _money(row['DownPayment'])) / sale).clamp(0.0, 1.0).toDouble(),
        installments: history, date: date, id: id, source: 'installment'));
  }
  // Central ledger rows carry source identifiers for dealership/online-business and other income.
  for (final row in txs) {
    final type = _value(row, ['Type', 'type', 'TransactionType']).toLowerCase();
    final status = _value(row, ['Status', 'status']).toLowerCase();
    if (!(type.contains('আয়') || type.contains('আয়') || type == 'income' || type == 'deposit') ||
        status.contains('due') || status.contains('বকেয়া') || status.contains('unpaid')) continue;
    final source = _value(row, ['source', 'Source']).toLowerCase();
    final note = _value(row, ['Note', 'note']);
    String category = 'অন্যান্য আয়';
    if (source.contains('dealership') || note.contains('ডিলারশিপ')) category = 'ডিলারশিপ';
    else if (source.contains('online_business') || note.contains('অনলাইন ব্যবসা')) category = 'অনলাইন ব্যবসা';
    else if (source.contains('stock') || note.contains('স্টক')) category = 'স্টক ব্যবসা';
    // Investment and installment records are already represented by their source registers.
    if (note.contains('কমিশন আয়')) continue;
    final amount = _money(row['Amount'] ?? row['amount']);
    if (amount <= 0) continue;
    final date = _dateOf(row['Date'] ?? row['date']);
    final name = _value(row, ['ProjectName', 'projectName', 'Note', 'note', 'MemberName', 'memberName'], category);
    buckets[category]!.add(Project(name, date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), amount,
        Status.done,
        startDate: date == null ? '' : DateFormat('dd MMM yyyy').format(date),
        endDate: date == null ? '' : DateFormat('dd MMM yyyy').format(date),
        date: date,
        id: _value(row, ['TransactionID', 'transactionId', 'ID', 'id']),
        source: 'ledger',
        installments: [Installment('আয় জমা', date == null ? 'তারিখ উল্লেখ নেই' : DateFormat('dd MMM yyyy').format(date), amount)]));
  }
  final names = buckets.keys.toList();
  const letters = ['বি', 'কি', 'স্ট', 'ডি', 'অ', 'আ'];
  return List.generate(names.length, (i) {
    final name = names[i];
    final projects = buckets[name]!;
    final amount = projects.fold<int>(0, (sum, p) => sum + p.profit);
    return Category(name, letters[i], amount,
        projects.where((p) => p.status == Status.ongoing).length,
        projects.where((p) => p.status == Status.done).length,
        colors[name]![0], colors[name]![1], projects);
  });
}

const months = ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'];

String bn(int n) {
  const d = '০১২৩৪৫৬৭৮৯';
  final s = n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d$)'), (m) => '${m[1]},');
  return s.split('').map((c) => RegExp(r'\d').hasMatch(c) ? d[int.parse(c)] : c).join();
}

// ───────────── প্রিমিয়াম সাধারণ উইজেট ─────────────
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  const Reveal({super.key, required this.child, this.index = 0});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 380 + (index > 8 ? 8 : index) * 70),
        curve: Curves.easeOutCubic,
        builder: (_, v, ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: ch)),
        child: child,
      );
}

class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String prefix;
  const CountUp(this.value, {super.key, required this.style, this.prefix = '৳ '});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('$prefix${bn(v.round())}', style: style),
      );
}

class PremiumHeader extends StatelessWidget {
  final Widget child;
  final double bottomPad;
  const PremiumHeader({super.key, required this.child, this.bottomPad = 26});
  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(bottom: Radius.circular(32));
    Widget circle(double size, Color color) => Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: AppColors.navy.withOpacity(.25), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          decoration: const BoxDecoration(gradient: headerGradient),
          child: Stack(children: [
            Positioned(top: -50, right: -40, child: circle(170, AppColors.gold.withOpacity(.10))),
            Positioned(top: 60, right: 50, child: circle(40, AppColors.gold.withOpacity(.08))),
            Positioned(bottom: -40, left: -30, child: circle(120, Colors.white.withOpacity(.05))),
            Padding(
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, bottomPad),
              child: child,
            ),
          ]),
        ),
      ),
    );
  }
}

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
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.12),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withOpacity(.16)),
            ),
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
            borderRadius: BorderRadius.circular(22),
            border: border ?? Border.all(color: AppColors.navy.withOpacity(.05)),
            boxShadow: [
              BoxShadow(color: AppColors.navy.withOpacity(.06), blurRadius: 22, offset: const Offset(0, 8)),
              BoxShadow(color: AppColors.navy.withOpacity(.03), blurRadius: 4, offset: const Offset(0, 1)),
            ],
          ),
          child: InkWell(borderRadius: BorderRadius.circular(22), onTap: onTap, child: Padding(padding: padding, child: child)),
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
  final IconData? icon;
  final Color bg, fg;
  final double size;
  const IconTile(this.letter, this.bg, this.fg, {super.key, this.size = 44, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [bg, Color.alphaBlend(fg.withOpacity(.14), bg)]),
          borderRadius: BorderRadius.circular(size * .32),
          border: Border.all(color: fg.withOpacity(.18)),
        ),
        child: icon != null ? Icon(icon, color: fg, size: size * .46) : Text(letter, style: ts(size * .4, w: FontWeight.w700, c: fg)),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 4, height: 18, decoration: BoxDecoration(gradient: goldGradient, borderRadius: BorderRadius.circular(9))),
        const SizedBox(width: 8),
        Text(text, style: ts(17, w: FontWeight.w700)),
        const Spacer(),
        if (trailing != null) trailing!,
      ]);
}

class EmptyState extends StatelessWidget {
  final String text;
  const EmptyState(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(color: AppColors.amberBg, shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withOpacity(.4))),
            child: const Icon(Icons.inbox_outlined, color: AppColors.amberText, size: 32),
          ),
          const SizedBox(height: 12),
          Text(text, style: ts(14, c: AppColors.muted)),
        ]),
      );
}

class ModeBadge extends StatelessWidget {
  final bool isAdmin;
  const ModeBadge(this.isAdmin, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.gold.withOpacity(.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(isAdmin ? Icons.verified_user : Icons.visibility_outlined, size: 12, color: AppColors.goldLight),
          const SizedBox(width: 4),
          Text(isAdmin ? 'অ্যাডমিন' : 'শুধু দেখার মোড', style: ts(11, w: FontWeight.w600, c: AppColors.goldLight)),
        ]),
      );
}

// ───────────── স্ক্রিন ১: আয় (হোম) ─────────────
class IncomePage extends StatefulWidget {
  final bool isAdmin;
  final ProjectEdit? onEditProject;
  final ProjectDelete? onDeleteProject;
  const IncomePage({super.key, this.isAdmin = false, this.onEditProject, this.onDeleteProject});
  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  int selectedMonth = DateTime.now().month - 1;
  DateTimeRange? range;
  List<Category> categories = [];
  bool loading = true;
  String? loadError;
  late final ScrollController _monthCtrl;

  AdminConfig get admin => AdminConfig(isAdmin: widget.isAdmin, onEdit: widget.onEditProject, onDelete: widget.onDeleteProject);

  @override
  void initState() {
    super.initState();
    _monthCtrl = ScrollController(initialScrollOffset: selectedMonth > 1 ? (selectedMonth - 1) * 96.0 : 0);
    _load();
  }

  @override
  void dispose() {
    _monthCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      final rows = await _loadIncomeCategories();
      if (mounted) setState(() { categories = rows; loading = false; });
    } catch (e) {
      if (mounted) setState(() { loadError = e.toString(); loading = false; });
    }
  }

  List<Category> get filteredCategories => categories.map((c) {
        final rows = c.projects.where((p) {
          final d = p.date;
          if (d == null) return false;
          if (range != null) return !d.isBefore(range!.start) && d.isBefore(range!.end.add(const Duration(days: 1)));
          return d.year == DateTime.now().year && d.month == selectedMonth + 1;
        }).toList();
        return Category(c.name, c.letter, rows.fold<int>(0, (s, p) => s + p.profit), rows.where((p) => p.status == Status.ongoing).length,
            rows.where((p) => p.status == Status.done).length, c.tileBg, c.tileFg, rows);
      }).toList();
  int get total => filteredCategories.fold(0, (a, c) => a + c.amount);
  int get topIndex {
    final list = filteredCategories;
    if (list.isEmpty) return 0;
    int best = 0;
    for (int i = 1; i < list.length; i++) {
      if (list[i].amount > list[best].amount) best = i;
    }
    return best;
  }

  Future<void> pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(DateTime.now().year + 5, 12, 31),
      initialDateRange: range,
    );
    if (r != null) setState(() => range = r);
  }

  String get rangeText => range == null
      ? '${months[selectedMonth]} ${bn(DateTime.now().year)}'
      : '${range!.start.day}/${range!.start.month}/${range!.start.year} – ${range!.end.day}/${range!.end.month}/${range!.end.year}';

  void openExport({bool pdf = true}) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ExportSheet(periodText: rangeText, categories: filteredCategories, initialPdf: pdf),
      );

  @override
  Widget build(BuildContext context) {
    final visibleCategories = filteredCategories;
    final totalAmount = visibleCategories.fold<int>(0, (a, c) => a + c.amount);
    final entryCount = visibleCategories.fold<int>(0, (a, c) => a + c.projects.length);
    const barColors = [AppColors.gold, Color(0xFF6FA8FF), Color(0xFF7ED6A5), Color(0xFFFF9F7A), Color(0xFFC79BFF), Color(0xFF9AA7C2)];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        PremiumHeader(
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.maybePop(context)),
              Column(children: [
                Text('আয়', style: ts(21, w: FontWeight.w700, c: Colors.white)),
                const SizedBox(height: 2),
                ModeBadge(widget.isAdmin),
              ]),
              RoundIconBtn(Icons.refresh, 'রিফ্রেশ', _load),
            ]),
            const SizedBox(height: 18),
            // হিরো ব্যালেন্স কার্ড
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF4C2A9A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.gold.withOpacity(.4)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(.25), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(child: Text('$rangeText এর মোট মুনাফা', style: ts(14, c: Colors.white70), overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  Pill('${bn(entryCount)}টি এন্ট্রি', AppColors.gold, AppColors.navy),
                ]),
                const SizedBox(height: 4),
                CountUp(totalAmount, style: ts(40, w: FontWeight.w700, c: Colors.white)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    height: 8,
                    child: totalAmount <= 0
                        ? Container(color: Colors.white.withOpacity(.12))
                        : Row(children: [
                            for (int i = 0; i < visibleCategories.length; i++)
                              if (visibleCategories[i].amount > 0)
                                Expanded(flex: visibleCategories[i].amount, child: Container(margin: const EdgeInsets.only(right: 3), color: barColors[i])),
                          ]),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 12, runSpacing: 4, children: [
                  for (int i = 0; i < visibleCategories.length; i++)
                    if (visibleCategories[i].amount > 0)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: barColors[i], shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Text(visibleCategories[i].name, style: ts(11, c: Colors.white70)),
                      ]),
                ]),
                if (totalAmount <= 0) Text('নির্বাচিত সময়ে কোনো আয় নেই', style: ts(12, c: Colors.white70)),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 28), children: [
            // মাস সিলেক্টর
            SizedBox(
              height: 42,
              child: ListView.separated(
                controller: _monthCtrl,
                scrollDirection: Axis.horizontal,
                itemCount: months.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final sel = i == selectedMonth && range == null;
                  return GestureDetector(
                    onTap: () => setState(() { selectedMonth = i; range = null; }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: sel ? headerGradient : null,
                        color: sel ? null : Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: sel ? AppColors.gold.withOpacity(.6) : AppColors.navy.withOpacity(.06)),
                        boxShadow: sel ? [BoxShadow(color: AppColors.navy.withOpacity(.25), blurRadius: 10, offset: const Offset(0, 4))] : null,
                      ),
                      child: Text(months[i], style: ts(13, w: FontWeight.w600, c: sel ? Colors.white : AppColors.navy)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            // তারিখ ফিল্টার
            WhiteCard(
              onTap: pickRange,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                const IconTile('', Color(0xFFFBF1D9), Color(0xFF8A6410), size: 42, icon: Icons.date_range),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('তারিখ অনুযায়ী ফিল্টার', style: ts(12, c: AppColors.muted)),
                    Text(rangeText, style: ts(15, w: FontWeight.w700)),
                  ]),
                ),
                if (range != null)
                  IconButton(
                    onPressed: () => setState(() => range = null),
                    icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                    tooltip: 'ফিল্টার মুছুন',
                  )
                else
                  const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.gold),
              ]),
            ),
            const SizedBox(height: 14),
            // এক্সপোর্ট বাটন
            Row(children: [
              Expanded(child: _ExportBtn('PDF ডাউনলোড', Icons.picture_as_pdf_outlined, AppColors.pdfRed, () => openExport(pdf: true))),
              const SizedBox(width: 10),
              Expanded(child: _ExportBtn('Excel ডাউনলোড', Icons.table_chart_outlined, AppColors.excelGreen, () => openExport(pdf: false))),
            ]),
            const SizedBox(height: 22),
            if (loading)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: AppColors.gold)))
            else if (loadError != null)
              WhiteCard(
                child: Column(children: [
                  const Icon(Icons.error_outline, color: AppColors.pdfRed, size: 34),
                  const SizedBox(height: 6),
                  Text('আয়ের তথ্য লোড করা যায়নি', style: ts(15, w: FontWeight.w700)),
                  Text(loadError!, style: ts(12, c: AppColors.muted), textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: Text('আবার চেষ্টা করুন', style: ts(14, w: FontWeight.w600, c: AppColors.amberText))),
                ]),
              )
            else ...[
              const SectionTitle('আয়ের খাত সমূহ'),
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visibleCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 186),
                itemBuilder: (_, i) {
                  final c = visibleCategories[i];
                  final isTop = c.amount > 0 && i == topIndex;
                  final shareValue = totalAmount == 0 ? 0.0 : c.amount / totalAmount;
                  return Reveal(
                    index: i,
                    child: WhiteCard(
                      border: isTop ? Border.all(color: AppColors.gold, width: 1.5) : null,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => CategoryPage(category: c, admin: admin, onChanged: _load))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          IconTile(c.letter, c.tileBg, c.tileFg),
                          Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(color: AppColors.bg, shape: BoxShape.circle),
                            child: const Icon(Icons.chevron_right, color: AppColors.gold, size: 20),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Text(c.name, style: ts(13, c: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (isTop)
                          Container(
                            margin: const EdgeInsets.only(top: 3),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(gradient: goldGradient, borderRadius: BorderRadius.circular(99)),
                            child: Text('★ সবচেয়ে লাভজনক', style: ts(11, w: FontWeight.w600, c: const Color(0xFF4A3200))),
                          ),
                        const Spacer(),
                        Text('৳ ${bn(c.amount)}', style: ts(20, w: FontWeight.w700)),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: LinearProgressIndicator(
                              value: shareValue, minHeight: 5, backgroundColor: AppColors.track, valueColor: AlwaysStoppedAnimation(c.tileFg)),
                        ),
                        const SizedBox(height: 6),
                        Text('${bn(c.ongoing)} চলমান · ${bn(c.done)} সম্পন্ন', style: ts(12, c: AppColors.muted)),
                      ]),
                    ),
                  );
                },
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _ExportBtn extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ExportBtn(this.text, this.icon, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color, Color.alphaBlend(Colors.black.withOpacity(.18), color)]),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [BoxShadow(color: color.withOpacity(.3), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: onTap,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Text(text, style: ts(14, w: FontWeight.w600, c: Colors.white)),
            ]),
          ),
        ),
      );
}

// ───────────── স্ক্রিন ২: খাতের ভেতর ─────────────
class CategoryPage extends StatefulWidget {
  final Category category;
  final AdminConfig admin;
  final VoidCallback? onChanged;
  const CategoryPage({super.key, required this.category, this.admin = const AdminConfig(), this.onChanged});
  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  int tab = 0; // 0 সব, 1 চলমান, 2 সম্পন্ন

  Future<void> _handle(String action, Project p) async {
    final changed = action == 'edit' ? await adminEdit(context, p, widget.admin) : await adminDelete(context, p, widget.admin);
    if (changed && mounted) {
      widget.onChanged?.call();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final list = c.projects.where((p) => tab == 0 || (tab == 1 ? p.status == Status.ongoing : p.status == Status.done)).toList();
    const tabs = ['সব', 'চলমান', 'সম্পন্ন'];
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        PremiumHeader(
          bottomPad: 22,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.pop(context)),
              Flexible(
                child: Column(children: [
                  Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(19, w: FontWeight.w700, c: Colors.white)),
                  const SizedBox(height: 2),
                  ModeBadge(widget.admin.isAdmin),
                ]),
              ),
              IconTile(c.letter, c.tileBg, c.tileFg, size: 44),
            ]),
            const SizedBox(height: 16),
            Text('নির্বাচিত সময় · মোট আয়', style: ts(13, c: Colors.white70)),
            CountUp(c.amount, style: ts(38, w: FontWeight.w700, c: Colors.white)),
            const SizedBox(height: 12),
            Row(children: [
              _Stat('চলমান', '${bn(c.ongoing)}টি', Icons.timelapse),
              const SizedBox(width: 10),
              _Stat('সম্পন্ন', '${bn(c.done)}টি', Icons.check_circle_outline),
            ]),
          ]),
        ),
        // সেগমেন্টেড ট্যাব
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: AppColors.navy.withOpacity(.06))),
            child: Row(children: [
              for (int i = 0; i < tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: tab == i ? headerGradient : null,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(tabs[i], style: ts(13, w: FontWeight.w600, c: tab == i ? Colors.white : AppColors.navy)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? ListView(children: const [EmptyState('এই সময়ে কোনো এন্ট্রি নেই')])
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final p = list[i];
                    final done = p.status == Status.done;
                    final first = p.name.characters.isNotEmpty ? p.name.characters.first : 'প্র';
                    return Reveal(
                      index: i,
                      child: WhiteCard(
                        padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => ProjectDetailPage(project: p, category: c, admin: widget.admin, onChanged: widget.onChanged))),
                        child: Column(children: [
                          Row(children: [
                            IconTile(first, c.tileBg, c.tileFg),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Row(children: [
                                  const Icon(Icons.calendar_today_outlined, size: 12, color: AppColors.muted),
                                  const SizedBox(width: 4),
                                  Flexible(child: Text(p.dateText, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, c: AppColors.muted))),
                                ]),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('+৳ ${bn(p.profit)}', style: ts(15, w: FontWeight.w700, c: AppColors.green)),
                              const SizedBox(height: 4),
                              done
                                  ? const Pill('সম্পন্ন', AppColors.greenBg, AppColors.green)
                                  : const Pill('চলমান', AppColors.amberBg, AppColors.amberText),
                            ]),
                            if (widget.admin.isAdmin)
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, color: AppColors.muted, size: 20),
                                color: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                onSelected: (v) => _handle(v, p),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                      value: 'edit',
                                      child: Row(children: [
                                        const Icon(Icons.edit_outlined, size: 18, color: AppColors.amberText),
                                        const SizedBox(width: 10),
                                        Text('এডিট', style: ts(14, w: FontWeight.w600)),
                                      ])),
                                  PopupMenuItem(
                                      value: 'delete',
                                      child: Row(children: [
                                        const Icon(Icons.delete_outline, size: 18, color: AppColors.pdfRed),
                                        const SizedBox(width: 10),
                                        Text('ডিলিট', style: ts(14, w: FontWeight.w600, c: AppColors.pdfRed)),
                                      ])),
                                ],
                              )
                            else
                              const SizedBox(width: 6),
                          ]),
                          if (!done) ...[
                            const SizedBox(height: 10),
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: LinearProgressIndicator(
                                    value: p.progress, minHeight: 5, backgroundColor: AppColors.track, valueColor: const AlwaysStoppedAnimation(AppColors.gold)),
                              ),
                            ),
                          ],
                        ]),
                      ),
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
  final IconData icon;
  const _Stat(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(.12)),
          ),
          child: Row(children: [
            Icon(icon, color: AppColors.goldLight, size: 20),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ts(12, c: Colors.white70)),
              Text(value, style: ts(15, w: FontWeight.w700, c: Colors.white)),
            ]),
          ]),
        ),
      );
}

// ───────────── স্ক্রিন ৩: প্রজেক্ট হিস্ট্রি ─────────────
class ProjectDetailPage extends StatelessWidget {
  final Project project;
  final Category? category;
  final AdminConfig admin;
  final VoidCallback? onChanged;
  const ProjectDetailPage({super.key, required this.project, this.category, this.admin = const AdminConfig(), this.onChanged});

  String _progressText() {
    if (project.status == Status.done) return '${bn(100)}% সম্পন্ন';
    final base = '${bn((project.progress * 100).round())}% সম্পন্ন';
    final s = _dateOf(project.startDate);
    if (s != null) {
      final d = DateTime.now().difference(s).inDays;
      if (d >= 0) return '$base · ${bn(d)} দিন পার';
    }
    return base;
  }

  Future<void> _handle(BuildContext context, String action) async {
    final changed = action == 'edit' ? await adminEdit(context, project, admin) : await adminDelete(context, project, admin);
    if (changed && context.mounted) {
      onChanged?.call();
      Navigator.pop(context); // প্রজেক্ট পেজ
      Navigator.pop(context); // খাতের পেজ (তালিকা নতুন করে লোড হবে)
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = project.status == Status.done;
    final tileBg = category?.tileBg ?? AppColors.amberBg;
    final tileFg = category?.tileFg ?? AppColors.amberText;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        PremiumHeader(
          bottomPad: 24,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconBtn(Icons.arrow_back, 'পিছনে', () => Navigator.pop(context)),
              Flexible(
                child: Column(children: [
                  Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(18, w: FontWeight.w700, c: Colors.white)),
                  const SizedBox(height: 2),
                  ModeBadge(admin.isAdmin),
                ]),
              ),
              if (admin.isAdmin)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  RoundIconBtn(Icons.edit_outlined, 'এডিট', () => _handle(context, 'edit')),
                  const SizedBox(width: 6),
                  RoundIconBtn(Icons.delete_outline, 'ডিলিট', () => _handle(context, 'delete')),
                ])
              else
                IconTile(project.name.characters.isNotEmpty ? project.name.characters.first : 'প্র', tileBg, tileFg),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Text(done ? 'মোট প্রফিট' : 'এখন পর্যন্ত প্রফিট', style: ts(13, c: Colors.white70)),
              const SizedBox(width: 8),
              done ? const Pill('সম্পন্ন', AppColors.greenBg, AppColors.green) : const Pill('চলমান', AppColors.amberBg, AppColors.amberText),
            ]),
            CountUp(project.profit, style: ts(38, w: FontWeight.w700, c: Colors.white)),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), children: [
            Reveal(
              child: WhiteCard(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('শুরুর তারিখ', style: ts(12, c: AppColors.muted)),
                        Text(project.startDate.isEmpty ? '—' : project.startDate, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700)),
                      ]),
                    ),
                    Container(width: 1, height: 32, color: AppColors.track),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('শেষের তারিখ', style: ts(12, c: AppColors.muted)),
                        Text(project.endDate.isEmpty ? '—' : project.endDate, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: LinearProgressIndicator(
                        value: done ? 1 : project.progress, minHeight: 9, backgroundColor: AppColors.track, valueColor: const AlwaysStoppedAnimation(AppColors.gold)),
                  ),
                  const SizedBox(height: 8),
                  Text(_progressText(), style: ts(13, c: AppColors.muted)),
                ]),
              ),
            ),
            const SizedBox(height: 22),
            const SectionTitle('আয়ের ইতিহাস'),
            const SizedBox(height: 14),
            if (project.installments.isEmpty)
              const EmptyState('কোনো আয়ের ইতিহাস নেই')
            else
              for (int idx = 0; idx < project.installments.length; idx++)
                Reveal(
                  index: idx,
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        width: 24,
                        child: Column(children: [
                          const SizedBox(height: 18),
                          Container(
                            width: 14, height: 14,
                            decoration: BoxDecoration(
                              gradient: goldGradient,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [BoxShadow(color: AppColors.gold.withOpacity(.5), blurRadius: 6)],
                            ),
                          ),
                          if (idx != project.installments.length - 1)
                            Expanded(child: Container(width: 2, margin: const EdgeInsets.only(top: 4), color: AppColors.gold.withOpacity(.35))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: WhiteCard(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(project.installments[idx].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w700)),
                                  Text(project.installments[idx].time, style: ts(13, c: AppColors.muted)),
                                ]),
                              ),
                              Text('+৳ ${bn(project.installments[idx].amount)}', style: ts(15, w: FontWeight.w700, c: AppColors.green)),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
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
  bool busy = false;
  @override
  void initState() {
    super.initState();
    isPdf = widget.initialPdf;
  }

  Widget _format(String label, String sub, IconData icon, Color color, bool selected, VoidCallback onTap) => Expanded(
        child: WhiteCard(
          onTap: onTap,
          border: Border.all(color: selected ? color : AppColors.navy.withOpacity(.06), width: selected ? 2 : 1),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 22),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: Icon(Icons.check_circle, color: color, size: 22),
              ),
            ]),
            const SizedBox(height: 10),
            Text(label, style: ts(18, w: FontWeight.w700, c: color)),
            Text(sub, style: ts(12, c: AppColors.muted)),
          ]),
        ),
      );

  Widget _toggle(String text, IconData icon, bool v, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.gold),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ts(15))),
          Switch(value: v, onChanged: on, activeColor: AppColors.gold),
        ]),
      );

  Future<void> _download() async {
    if (!summary && !history && !sheets) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কমপক্ষে একটি রিপোর্ট অংশ নির্বাচন করুন।')));
      return;
    }
    setState(() => busy = true);
    try {
      final bytes = isPdf
          ? await _makePdf(widget.categories, widget.periodText, summary, history, sheets)
          : _makeExcel(widget.categories, widget.periodText, summary, history, sheets);
      final name = 'income_report_${DateTime.now().millisecondsSinceEpoch}.${isPdf ? 'pdf' : 'xlsx'}';
      final mime = isPdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      await Share.shareXFiles([XFile.fromData(bytes, name: name, mimeType: mime)], text: 'আয় রিপোর্ট');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('রিপোর্ট তৈরি করা যায়নি: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFC9D0E0), borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 18),
              const SectionTitle('রিপোর্ট ডাউনলোড'),
              const SizedBox(height: 16),
              Row(children: [
                _format('PDF', 'প্রিন্ট ও শেয়ারের জন্য', Icons.picture_as_pdf_outlined, AppColors.pdfRed, isPdf, () => setState(() => isPdf = true)),
                const SizedBox(width: 10),
                _format('Excel', 'হিসাব ও বিশ্লেষণের জন্য', Icons.table_chart_outlined, AppColors.excelGreen, !isPdf, () => setState(() => isPdf = false)),
              ]),
              const SizedBox(height: 14),
              WhiteCard(
                child: Row(children: [
                  const IconTile('', Color(0xFFFBF1D9), Color(0xFF8A6410), size: 40, icon: Icons.event_note),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('সময়কাল', style: ts(12, c: AppColors.muted)),
                    Text(widget.periodText, style: ts(15, w: FontWeight.w700)),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              WhiteCard(
                child: Column(children: [
                  _toggle('খাতভিত্তিক সারাংশ', Icons.pie_chart_outline, summary, (v) => setState(() => summary = v)),
                  _toggle('প্রজেক্টের পূর্ণ হিস্ট্রি', Icons.history, history, (v) => setState(() => history = v)),
                  _toggle('চলমান ও সম্পন্ন আলাদা শীট', Icons.splitscreen_outlined, sheets, (v) => setState(() => sheets = v)),
                ]),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: goldGradient,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: AppColors.gold.withOpacity(.4), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: busy ? null : _download,
                    child: Center(
                      child: busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF3A2800)))
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.download_rounded, color: Color(0xFF3A2800)),
                              const SizedBox(width: 8),
                              Text('ডাউনলোড করুন', style: ts(16, w: FontWeight.w700, c: const Color(0xFF3A2800))),
                            ]),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

// ───────────── PDF / Excel (অপরিবর্তিত) ─────────────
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
          pw.Table.fromTextArray(headers: ['খাত', 'মোট আয়', 'চলমান', 'সম্পন্ন'], data: categories.map((c) => [c.name, '৳ ${c.amount}', '${c.ongoing}', '${c.done}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles), pw.SizedBox(height: 12),
        ],
        if (history) ...[
          txt('প্রজেক্টের পূর্ণ হিস্ট্রি', isBold: true, size: 14),
          pw.Table.fromTextArray(headers: ['খাত', 'প্রজেক্ট', 'তারিখ', 'অবস্থা', 'প্রফিট'], data: all.map((e) => [e.key, e.value.name, e.value.dateText, e.value.status == Status.done ? 'সম্পন্ন' : 'চলমান', '৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles), pw.SizedBox(height: 12),
          for (final entry in all.where((e) => e.value.installments.isNotEmpty)) ...[
            txt(entry.value.name, isBold: true),
            pw.Table.fromTextArray(headers: ['আয়ের বিবরণ', 'তারিখ', 'পরিমাণ'], data: entry.value.installments.map((i) => [i.title, i.time, '৳ ${i.amount}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
          ],
        ],
        if (split) ...[
          txt('চলমান প্রজেক্ট', isBold: true, size: 14),
          pw.Table.fromTextArray(headers: ['খাত', 'প্রজেক্ট', 'প্রফিট'], data: all.where((e) => e.value.status == Status.ongoing).map((e) => [e.key, e.value.name, '৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
          txt('সম্পন্ন প্রজেক্ট', isBold: true, size: 14),
          pw.Table.fromTextArray(headers: ['খাত', 'প্রজেক্ট', 'প্রফিট'], data: all.where((e) => e.value.status == Status.done).map((e) => [e.key, e.value.name, '৳ ${e.value.profit}']).toList(), headerStyle: pw.TextStyle(font: bold), cellStyle: styles),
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
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < rows[r].length; c++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r)).value = TextCellValue(rows[r][c]);
      }
    }
  }

  if (summary) addSheet('খাতভিত্তিক সারাংশ', [['সময়কাল', period], ['খাত', 'মোট আয়', 'চলমান', 'সম্পন্ন'], ...categories.map((c) => [c.name, '${c.amount}', '${c.ongoing}', '${c.done}'])]);
  final all = categories.expand((c) => c.projects.map((p) => MapEntry(c.name, p))).toList();
  if (history) addSheet('প্রজেক্ট হিস্ট্রি', [['খাত', 'প্রজেক্ট', 'তারিখ', 'শুরুর তারিখ', 'শেষের তারিখ', 'অবস্থা', 'প্রফিট', 'আয়ের বিবরণ', 'আয়ের তারিখ', 'পরিমাণ'], ...all.expand((e) => e.value.installments.isEmpty ? [[e.key, e.value.name, e.value.dateText, e.value.startDate, e.value.endDate, e.value.status == Status.done ? 'সম্পন্ন' : 'চলমান', '${e.value.profit}', '', '', '']] : e.value.installments.map((i) => [e.key, e.value.name, e.value.dateText, e.value.startDate, e.value.endDate, e.value.status == Status.done ? 'সম্পন্ন' : 'চলমান', '${e.value.profit}', i.title, i.time, '${i.amount}']))]);
  if (split) {
    for (final status in Status.values) {
      final name = status == Status.ongoing ? 'চলমান' : 'সম্পন্ন';
      addSheet(name, [['খাত', 'প্রজেক্ট', 'তারিখ', 'প্রফিট'], ...all.where((e) => e.value.status == status).map((e) => [e.key, e.value.name, e.value.dateText, '${e.value.profit}'])]);
    }
  }
  return Uint8List.fromList(excel.encode()!);
}
