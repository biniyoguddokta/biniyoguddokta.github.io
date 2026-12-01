import 'package:flutter/material.dart';
import '../services/firebase_migration_service.dart';

class MigrationPreviewScreen extends StatefulWidget {
  const MigrationPreviewScreen({super.key});

  @override
  State<MigrationPreviewScreen> createState() =>
      _MigrationPreviewScreenState();
}

class _MigrationPreviewScreenState extends State<MigrationPreviewScreen> {
  late Future<Map<String, int>> _previewFuture;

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
  };

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  void _loadPreview() {
    _previewFuture = FirebaseMigrationService().previewLegacyData();
  }

  Future<void> _refresh() async {
    setState(_loadPreview);
    await _previewFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ডেটা Migration Preview'),
        actions: [
          IconButton(
            tooltip: 'আবার যাচাই করুন',
            onPressed: () => setState(_loadPreview),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, int>>(
        future: _previewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'ডেটা Preview করা যায়নি',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => setState(_loadPreview),
                      icon: const Icon(Icons.refresh),
                      label: const Text('আবার চেষ্টা করুন'),
                    ),
                  ],
                ),
              ),
            );
          }

          final counts = snapshot.data ?? const <String, int>{};
          final total = counts.values.fold<int>(0, (sum, value) => sum + value);
          final entries = counts.entries.toList()
            ..sort((a, b) {
              final aLabel = _labels[a.key] ?? a.key;
              final bLabel = _labels[b.key] ?? b.key;
              return aLabel.compareTo(bLabel);
            });

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                          'এটি শুধু Preview। কোনো ডেটা Firestore-এ Import করা হয়নি।',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (entries.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('কোনো রেকর্ড পাওয়া যায়নি।'),
                    ),
                  ),
                ...entries.map(
                  (entry) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.table_chart_outlined),
                      title: Text(_labels[entry.key] ?? entry.key),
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
                const SizedBox(height: 16),
                const Text(
                  'পরবর্তী অনুমতি ছাড়া Import শুরু হবে না। এই পাতা শুধু রেকর্ডের সংখ্যা দেখায়।',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
