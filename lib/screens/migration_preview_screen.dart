
import 'package:flutter/material.dart';

import '../services/firebase_migration_service.dart';
import 'firebase_legacy_admin_screen.dart';

class MigrationPreviewScreen extends StatefulWidget {
  const MigrationPreviewScreen({super.key});

  @override
  State<MigrationPreviewScreen> createState() =>
      _MigrationPreviewScreenState();
}

class _MigrationPreviewScreenState
    extends State<MigrationPreviewScreen> {
  final FirebaseMigrationService _service =
      FirebaseMigrationService();

  late Future<Map<String, int>> _previewFuture;

  bool _importing = false;

  Map<String, int>? _importResults;

  static const Map<String, String> _labels = {
    'members': 'সদস্য',
    'transactions': 'লেনদেন',
    'investments': 'বিনিয়োগ',
    'meetings': 'মিটিং',
    'constitution': 'গঠনতন্ত্র',
    'late_fees': 'বিলম্ব ফি',
    'installment_data': 'কিস্তির অন্যান্য তথ্য',
    'installment_data_contracts': 'কিস্তির চুক্তি',
    'installment_data_payments': 'কিস্তির পেমেন্ট',
    'installment_data_products': 'কিস্তির পণ্য',
    'installment_data_expenses': 'কিস্তির ব্যয়',
    'installment_data_linkedMembers': 'কিস্তির সংযুক্ত সদস্য',
    'installment_data_members': 'কিস্তির সদস্য',
    'stock_items': 'স্টক পণ্য',
    'stock_transactions': 'স্টক লেনদেন',
    'stock_payments': 'স্টক পেমেন্ট',
    'stock_expenses': 'স্টক ব্যয়',
    'stock_locations': 'স্টক গুদাম/লোকেশন',
    'stock_parties': 'স্টক পার্টি',
    'stock_movements': 'স্টক স্থানান্তর',
    'stock_adjustments': 'স্টক সমন্বয়',
    'stock_auditLogs': 'স্টক অডিট লগ',
    'stock_reservations': 'স্টক রিজার্ভেশন',
  };

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  void _loadPreview() {
    _previewFuture = _service.previewLegacyData();
  }

  Future<void> _refresh() async {
    setState(() {
      _importResults = null;
      _loadPreview();
    });

    await _previewFuture;
  }

  Future<void> _startImport() async {
    if (_importing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import নিশ্চিত করুন'),
        content: const Text(
          'Google Sheets থেকে পাওয়া ডেটা Firestore-এর '
          'legacy_ Collection-এ Import করা হবে।\n\n'
          'আগে থেকে থাকা একই Document ID-এর ডেটা '
          'Merge হবে। Import শুরু করবেন?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Import শুরু করুন'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _importing = true;
      _importResults = null;
    });

    try {
      final results = await _service.importLegacyData();

      if (!mounted) return;

      setState(() {
        _importResults = results;
        _loadPreview();
      });

      final total = results.values.fold<int>(
        0,
        (sum, value) => sum + value,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Import সম্পন্ন। মোট $total টি রেকর্ড প্রক্রিয়া হয়েছে।',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Import ব্যর্থ: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<void> _openAdminScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FirebaseLegacyAdminScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ডেটা Migration Preview'),
        actions: [
          IconButton(
            tooltip: 'আবার যাচাই করুন',
            onPressed: _importing
                ? null
                : () => setState(_loadPreview),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, int>>(
        future: _previewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'ডেটা Preview করা যায়নি',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () =>
                          setState(_loadPreview),
                      icon: const Icon(Icons.refresh),
                      label: const Text('আবার চেষ্টা করুন'),
                    ),
                  ],
                ),
              ),
            );
          }

          final counts =
              snapshot.data ?? const <String, int>{};

          final total = counts.values.fold<int>(
            0,
            (sum, value) => sum + value,
          );

          final entries = counts.entries.toList()
            ..sort((a, b) {
              final aLabel = _labels[a.key] ?? a.key;
              final bLabel = _labels[b.key] ?? b.key;
              return aLabel.compareTo(bLabel);
            });

          final importedTotal =
              _importResults?.values.fold<int>(
                    0,
                    (sum, value) => sum + value,
                  ) ??
                  0;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Google Sheets থেকে পাওয়া রেকর্ড',
                          style: TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$total',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'এটি Google Sheets-এর বর্তমান Preview সংখ্যা।',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_importResults != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Import ফলাফল',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'মোট প্রক্রিয়া করা রেকর্ড: $importedTotal টি',
                          ),
                          ..._importResults!.entries.map(
                            (entry) => ListTile(
                              dense: true,
                              title: Text(
                                _labels[entry.key] ?? entry.key,
                              ),
                              trailing: Text('${entry.value} টি'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                ...entries.map(
                  (entry) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.table_chart_outlined,
                      ),
                      title: Text(
                        _labels[entry.key] ?? entry.key,
                      ),
                      trailing: Text(
                        '${entry.value} টি',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                if (_importing) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 10),
                  const Center(
                    child: Text('Firestore-এ Import হচ্ছে...'),
                  ),
                  const SizedBox(height: 16),
                ],

                FilledButton.icon(
                  onPressed: _importing || entries.isEmpty
                      ? null
                      : _startImport,
                  icon: const Icon(Icons.cloud_upload),
                  label: const Text('Firestore-এ Import করুন'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),

                const SizedBox(height: 12),

                OutlinedButton.icon(
                  onPressed: _importing
                      ? null
                      : _openAdminScreen,
                  icon: const Icon(Icons.admin_panel_settings),
                  label: const Text(
                    'Admin: Edit / Delete ডেটা',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'সতর্কতা: Import করলে Firestore-এর '
                  'আগের ডেটা স্বয়ংক্রিয়ভাবে Delete হবে না। '
                  'Import-এর আগে Google Sheets-এর ডেটা যাচাই করুন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
