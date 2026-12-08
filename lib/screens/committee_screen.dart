import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/api_service.dart';

class CommitteeScreen extends StatefulWidget {
  final String userRole;

  const CommitteeScreen({super.key, required this.userRole});

  @override
  State<CommitteeScreen> createState() => _CommitteeScreenState();
}

class _CommitteeScreenState extends State<CommitteeScreen> {
  bool get _isAdmin => widget.userRole.trim().toLowerCase() == 'admin';

  final CollectionReference<Map<String, dynamic>> _membersRef =
      FirebaseFirestore.instance.collection('members');

  String _value(Map<String, dynamic> data, String lower, String upper) {
    return (data[lower] ?? data[upper] ?? '').toString().trim();
  }

  bool _hasCommitteePosition(Map<String, dynamic> member) {
    final designation = _value(member, 'designation', 'Designation')
        .toLowerCase();
    const ordinaryMemberLabels = {
      '',
      'সদস্য',
      'সাধারণ সদস্য',
      'general member',
      'member',
      '-',
      'নাই',
    };
    return !ordinaryMemberLabels.contains(designation);
  }

  Future<void> _editDesignation({
    required String phone,
    required String currentDesignation,
  }) async {
    if (!_isAdmin || phone.isEmpty) return;

    final controller = TextEditingController(text: currentDesignation);
    final newDesignation = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('কমিটির পদবি নির্ধারণ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'পদবি',
            hintText: 'যেমন: সভাপতি, কোষাধ্যক্ষ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: const Text('সাধারণ সদস্য করুন'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text.trim(),
            ),
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newDesignation == null || !mounted) return;

    try {
      final result = await ApiService.updateDesignation(
        phone: phone,
        designation: newDesignation,
      );
      if (!mounted) return;
      if (result['status'] == 'success') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('কমিটির পদবি আপডেট হয়েছে')),
        );
      } else {
        throw Exception(result['message'] ?? 'পদবি আপডেট করা যায়নি');
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('কমিটি ও দায়িত্ব'),
        backgroundColor: const Color(0xFF142F52),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _membersRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('কমিটির তথ্য লোড করা যায়নি। Firestore Rules যাচাই করুন।'),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final committeeMembers = snapshot.data!.docs
              .map((doc) => doc.data())
              .where(_hasCommitteePosition)
              .toList()
            ..sort((a, b) => _value(a, 'designation', 'Designation')
                .compareTo(_value(b, 'designation', 'Designation')));

          if (committeeMembers.isEmpty) {
            return const Center(
              child: Text('এখনো কোনো সদস্যকে কমিটির পদ দেওয়া হয়নি।'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(15),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1B2D43) : const Color(0xFF142F52),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.groups_rounded,
                        color: Color(0xFFFFD36A), size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'কমিটির সদস্য',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'মোট ${committeeMembers.length} জন পদধারী সদস্য',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ...committeeMembers.map((member) {
                final name = _value(member, 'name', 'Name');
                final designation =
                    _value(member, 'designation', 'Designation');
                final phone = _value(member, 'phone', 'Phone');
                final photo = _value(member, 'profilePicUrl', 'ProfilePicUrl');

                return Card(
                  color: isDark ? Colors.grey[850] : Colors.white,
                  elevation: 1,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF142F52),
                      backgroundImage: photo.isNotEmpty
                          ? NetworkImage(photo)
                          : null,
                      child: photo.isEmpty
                          ? Text(
                              name.isEmpty ? '?' : name.substring(0, 1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    title: Text(
                      name.isEmpty ? 'নাম উল্লেখ নেই' : name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      designation,
                      style: const TextStyle(
                        color: Color(0xFFB18422),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: _isAdmin
                        ? IconButton(
                            tooltip: 'পদবি পরিবর্তন',
                            icon: const Icon(Icons.edit_rounded,
                                color: Color(0xFF315F91)),
                            onPressed: () => _editDesignation(
                              phone: phone,
                              currentDesignation: designation,
                            ),
                          )
                        : null,
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
