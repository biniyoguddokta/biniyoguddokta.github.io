
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firebase_migration_service.dart';

class FirebaseLegacyAdminScreen extends StatefulWidget {
  const FirebaseLegacyAdminScreen({super.key});

  @override
  State<FirebaseLegacyAdminScreen> createState() =>
      _FirebaseLegacyAdminScreenState();
}

class _FirebaseLegacyAdminScreenState
    extends State<FirebaseLegacyAdminScreen> {
  final FirebaseMigrationService _service =
      FirebaseMigrationService();

  String _collection = 'legacy_members';

  late Future<List<Map<String, dynamic>>> _recordsFuture;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  void _loadRecords() {
    _recordsFuture =
        _service.getLegacyRecords(_collection);
  }

  Future<void> _refresh() async {
    if (_saving) return;

    setState(_loadRecords);
    await _recordsFuture;
  }

  // Firestore-এর বিশেষ Data JSON-এ রূপান্তর
  dynamic _toJsonSafe(dynamic value) {
    if (value is Timestamp) {
      return {
        '__firestore_type': 'timestamp',
        'millisecondsSinceEpoch':
            value.millisecondsSinceEpoch,
      };
    }

    if (value is GeoPoint) {
      return {
        '__firestore_type': 'geopoint',
        'latitude': value.latitude,
        'longitude': value.longitude,
      };
    }

    if (value is DocumentReference) {
      return {
        '__firestore_type': 'documentReference',
        'path': value.path,
      };
    }

    if (value is DateTime) {
      return {
        '__firestore_type': 'dateTime',
        'value': value.toIso8601String(),
      };
    }

    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(
          key.toString(),
          _toJsonSafe(item),
        ),
      );
    }

    if (value is List) {
      return value.map(_toJsonSafe).toList();
    }

    return value;
  }

  String _formatJson(Map<String, dynamic> data) {
    return const JsonEncoder.withIndent('  ')
        .convert(_toJsonSafe(data));
  }

  Future<void> _editRecord(
    Map<String, dynamic> record,
  ) async {
    if (_saving) return;

    final documentId = record['id'].toString();

    final data = Map<String, dynamic>.from(
      record['data'] as Map,
    );

    final controller = TextEditingController(
      text: _formatJson(data),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('রেকর্ড Edit করুন'),
        content: SizedBox(
          width: 600,
          child: TextField(
            controller: controller,
            maxLines: 18,
            minLines: 8,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'JSON data',
            ),
          ),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      controller.dispose();
      return;
    }

    setState(() => _saving = true);

    try {
      await _service.updateLegacyRecord(
        _collection,
        documentId,
        controller.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('রেকর্ড Update হয়েছে।'),
        ),
      );

      setState(_loadRecords);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update ব্যর্থ: $e'),
        ),
      );
    } finally {
      controller.dispose();

      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _deleteRecord(String documentId) async {
    if (_saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete নিশ্চিত করুন'),
        content: Text(
          'এই রেকর্ডটি স্থায়ীভাবে মুছে ফেলবেন?\n\n'
          'Document ID: $documentId',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);

    try {
      await _service.deleteLegacyRecord(
        _collection,
        documentId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('রেকর্ড Delete হয়েছে।'),
        ),
      );

      setState(_loadRecords);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delete ব্যর্থ: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin: Firestore ডেটা'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _saving
                ? null
                : () => setState(_loadRecords),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              value: _collection,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Collection নির্বাচন করুন',
                border: OutlineInputBorder(),
              ),
              items: FirebaseMigrationService
                  .legacyCollections
                  .map(
                    (name) => DropdownMenuItem<String>(
                      value: name,
                      child: Text(name),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        _collection = value;
                        _loadRecords();
                      });
                    },
            ),
          ),
          if (_saving)
            const LinearProgressIndicator(),
          Expanded(
            child: FutureBuilder<
                List<Map<String, dynamic>>>(
              future: _recordsFuture,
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
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'ডেটা লোড হয়নি:\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final records = snapshot.data ?? [];

                if (records.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(
                          child: Text(
                            'এই Collection-এ কোনো রেকর্ড নেই।',
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final record = records[index];

                      final id = record['id'].toString();

                      final data =
                          Map<String, dynamic>.from(
                        record['data'] as Map,
                      );

                      return Card(
                        child: ListTile(
                          title: Text(
                            id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            _formatJson(data),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          onTap: _saving
                              ? null
                              : () => _editRecord(record),
                          trailing: PopupMenuButton<String>(
                            enabled: !_saving,
                            onSelected: (action) {
                              if (action == 'edit') {
                                _editRecord(record);
                              }

                              if (action == 'delete') {
                                _deleteRecord(id);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(10),
            child: Text(
              'একবারে সর্বোচ্চ ৫০০টি রেকর্ড দেখানো হয়।',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
