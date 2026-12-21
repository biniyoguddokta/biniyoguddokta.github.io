import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class CommitteeScreen extends StatefulWidget {
  final String userRole;
  const CommitteeScreen({super.key, required this.userRole});

  @override
  State<CommitteeScreen> createState() => _CommitteeScreenState();
}

class _CommitteeScreenState extends State<CommitteeScreen> {
  static const _navy = Color(0xFF142F52);
  static const _gold = Color(0xFFD6B15E);
  static const _ordinary = <String>{
    '', 'সদস্য', 'সাধারণ সদস্য', 'সাধারণ', 'member', 'general member',
    'নাই', 'নেই', '-', '—', 'none', 'null',
  };

  // পূর্বনির্ধারিত কমিটির পদের তালিকা — প্রয়োজনে এখান থেকে যোগ/বিয়োগ করা যাবে।
  static const List<String> _designationOptions = <String>[
    'সভাপতি',
    'সহ-সভাপতি',
    'সাধারণ সম্পাদক',
    'সহ-সাধারণ সম্পাদক',
    'সাংগঠনিক সম্পাদক',
    'কোষাধ্যক্ষ',
    'সহ-কোষাধ্যক্ষ',
    'প্রচার সম্পাদক',
    'দপ্তর সম্পাদক',
    'অর্থ সম্পাদক',
    'ক্রীড়া সম্পাদক',
    'সাংস্কৃতিক সম্পাদক',
    'উপদেষ্টা',
    'পরিচালক',
    'কার্যকরী সদস্য',
  ];
  static const String _otherOptionKey = 'অন্যান্য (নিজে লিখুন)';

  final CollectionReference<Map<String, dynamic>> _members =
      FirebaseFirestore.instance.collection('members');

  bool get _isAdmin => widget.userRole.trim().toLowerCase() == 'admin';

  String _text(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  String _designation(Map<String, dynamic> data) {
    const keys = [
      'designation', 'Designation', 'committeePosition', 'CommitteePosition',
      'committeeDesignation', 'CommitteeDesignation', 'position', 'Position',
      'পদবি', 'কমিটির পদ', 'দায়িত্ব',
    ];
    var ordinaryValue = '';
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isEmpty) continue;
      if (!_ordinary.contains(value.toLowerCase())) return value;
      ordinaryValue = value;
    }
    return ordinaryValue;
  }

  bool _hasPosition(Map<String, dynamic> data) {
    final value = _designation(data).trim().toLowerCase();
    return value.isNotEmpty && !_ordinary.contains(value);
  }

  String _name(Map<String, dynamic> data) => _text(data, [
        'name', 'Name', 'memberName', 'MemberName', 'সদস্যের নাম',
      ]);

  String _phone(Map<String, dynamic> data) => _text(data, [
        'phone', 'Phone', 'phoneNumber', 'PhoneNumber', 'mobile', 'Mobile',
      ]);

  String _photo(Map<String, dynamic> data) => _text(data, [
        'profilePicUrl', 'ProfilePicUrl', 'photoUrl', 'PhotoURL',
      ]);

  // পদ নির্বাচন/লেখার জন্য ডায়ালগ — "রোল থেকে পদ নির্ধারণ" ফ্লো-তে ব্যবহৃত হয়।
  // নিচের তালিকার চিপ-গুলো শুধু সহজ-সাজেশন হিসেবে কাজ করে; অ্যাডমিন চাইলে
  // টেক্সট বক্সে নিজের ইচ্ছামতো যেকোনো পদবি নিজ হাতে লিখেও দিতে পারবে।
  Future<String?> _pickRole() async {
    final controller = TextEditingController();

    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: const Text('পদবি লিখুন বা তালিকা থেকে বাছাই করুন'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'পদবি / দায়িত্ব',
                        hintText: 'যেমন: সভাপতি, কোষাধ্যক্ষ, প্রচার সম্পাদক',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'দ্রুত বাছাইয়ের জন্য (ঐচ্ছিক):',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _designationOptions.map((option) {
                        final selected =
                            controller.text.trim() == option;
                        return ChoiceChip(
                          label: Text(option),
                          selected: selected,
                          selectedColor: _navy.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: selected ? _navy : Colors.black87,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: selected ? _navy : Colors.grey.shade400,
                          ),
                          onSelected: (_) {
                            setDialogState(() {
                              controller.text = option;
                              controller.selection = TextSelection.collapsed(
                                  offset: controller.text.length);
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: controller.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, controller.text.trim()),
                child: const Text('পরবর্তী'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  // রোল আগে বাছাই করে, তারপর সেই রোলের জন্য একাধিক সদস্যের নাম বাছাই করে
  // একসাথে পদবি নির্ধারণ করার ফ্লো।
  Future<void> _assignByRole() async {
    if (!_isAdmin) return;
    final role = await _pickRole();
    if (role == null || !mounted) return;

    QuerySnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await _members.get();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('সদস্যদের তালিকা আনা যায়নি: $error'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final docs = snapshot.docs.toList()
      ..sort((a, b) => _name(a.data()).compareTo(_name(b.data())));
    if (!mounted) return;
    if (docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('কোনো সদস্য পাওয়া যায়নি — আগে সদস্য যোগ করুন।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final selected = <String>{
      for (final d in docs)
        if (_designation(d.data()) == role) d.id,
    };
    String search = '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final query = search.trim().toLowerCase();
          final filtered = query.isEmpty
              ? docs
              : docs.where((d) {
                  final data = d.data();
                  return _name(data).toLowerCase().contains(query) ||
                      _phone(data).toLowerCase().contains(query);
                }).toList();

          return AlertDialog(
            title: Text('"$role" পদের জন্য সদস্য নির্বাচন করুন'),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'নাম বা ফোন নম্বর দিয়ে খুঁজুন',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setDialogState(() => search = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('কোনো সদস্য পাওয়া যায়নি।'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final doc = filtered[index];
                              final data = doc.data();
                              final name = _name(data);
                              final currentRole = _designation(data);
                              return CheckboxListTile(
                                dense: true,
                                value: selected.contains(doc.id),
                                title: Text(
                                    name.isEmpty ? 'নাম পাওয়া যায়নি' : name),
                                subtitle: (currentRole.isNotEmpty &&
                                        currentRole != role)
                                    ? Text('বর্তমান পদ: $currentRole',
                                        style: const TextStyle(fontSize: 12))
                                    : null,
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(doc.id);
                                    } else {
                                      selected.remove(doc.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('নির্ধারণ করুন'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final id in selected) {
        batch.set(
          _members.doc(id),
          {
            'designation': role,
            'Designation': role,
            'position': role,
            'Position': role,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${selected.length} জন সদস্যকে "$role" পদে নির্ধারণ করা হয়েছে।'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('পদবি আপডেট হয়নি: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _editDesignation(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    if (!_isAdmin) return;
    final current = _designation(doc.data());
    final currentHasPosition = _hasPosition(doc.data());

    // বর্তমান পদবি পূর্বনির্ধারিত তালিকায় থাকলে সেটি বাছাই করা থাকবে,
    // না থাকলে "অন্যান্য" নির্বাচিত হয়ে টেক্সট ফিল্ডে বর্তমান মান বসবে।
    String? selectedOption;
    if (currentHasPosition) {
      selectedOption =
          _designationOptions.contains(current) ? current : _otherOptionKey;
    }
    final controller = TextEditingController(
      text: (currentHasPosition && selectedOption == _otherOptionKey)
          ? current
          : '',
    );

    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final showCustomField = selectedOption == _otherOptionKey;
          return AlertDialog(
            title: const Text('কমিটির পদ নির্ধারণ'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'তালিকা থেকে একটি পদ নির্বাচন করুন:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ..._designationOptions.map((option) {
                          final selected = selectedOption == option;
                          return ChoiceChip(
                            label: Text(option),
                            selected: selected,
                            selectedColor: _navy.withValues(alpha: 0.15),
                            labelStyle: TextStyle(
                              color: selected ? _navy : Colors.black87,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w400,
                            ),
                            side: BorderSide(
                              color: selected ? _navy : Colors.grey.shade400,
                            ),
                            onSelected: (_) {
                              setDialogState(() {
                                selectedOption = option;
                              });
                            },
                          );
                        }),
                        ChoiceChip(
                          label: const Text(_otherOptionKey),
                          selected: selectedOption == _otherOptionKey,
                          selectedColor: _gold.withValues(alpha: 0.2),
                          labelStyle: TextStyle(
                            color: selectedOption == _otherOptionKey
                                ? const Color(0xFF9A741E)
                                : Colors.black87,
                            fontWeight: selectedOption == _otherOptionKey
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: selectedOption == _otherOptionKey
                                ? const Color(0xFF9A741E)
                                : Colors.grey.shade400,
                          ),
                          onSelected: (_) {
                            setDialogState(() {
                              selectedOption = _otherOptionKey;
                            });
                          },
                        ),
                      ],
                    ),
                    if (showCustomField) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: controller,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'পদবি / দায়িত্ব লিখুন',
                          hintText: 'যেমন: সভাপতি, কোষাধ্যক্ষ, প্রচার সম্পাদক',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('বাতিল'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'সদস্য'),
                child: const Text('সাধারণ সদস্য করুন'),
              ),
              FilledButton(
                onPressed: () {
                  final result = selectedOption == _otherOptionKey
                      ? controller.text.trim()
                      : (selectedOption ?? '').trim();
                  Navigator.pop(dialogContext, result);
                },
                child: const Text('সংরক্ষণ'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    if (value.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('পদবি নির্বাচন করুন অথবা সাধারণ সদস্য নির্বাচন করুন।')),
      );
      return;
    }

    try {
      await doc.reference.set({
        'designation': value.trim(),
        'Designation': value.trim(),
        'position': value.trim(),
        'Position': value.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('কমিটির পদবি আপডেট হয়েছে।')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('পদবি আপডেট হয়নি: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _memberTile(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    required bool committeeMember,
  }) {
    final data = doc.data();
    final name = _name(data);
    final phone = _phone(data);
    final designation = _designation(data);
    final photo = _photo(data);
    final initial = name.isEmpty ? '?' : name.characters.first;

    return Card(
      elevation: 0.7,
      margin: const EdgeInsets.only(bottom: 9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: _navy,
          backgroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
          child: !photo.startsWith('http')
              ? Text(initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ))
              : null,
        ),
        title: Text(
          name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          committeeMember
              ? designation
              : (phone.isEmpty ? 'এখনো পদ নির্ধারণ করা হয়নি' : phone),
          style: TextStyle(
            color: committeeMember ? const Color(0xFF9A741E) : Colors.grey[600],
            fontWeight: committeeMember ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        trailing: _isAdmin
            ? IconButton(
                tooltip: committeeMember ? 'পদবি পরিবর্তন' : 'কমিটির পদ দিন',
                onPressed: () => _editDesignation(doc),
                icon: Icon(
                  committeeMember ? Icons.edit_rounded : Icons.add_circle_outline,
                  color: _navy,
                ),
              )
            : null,
      ),
    );
  }

  Widget _sectionLabel(String title, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  )),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$count জন',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  )),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF101820) : const Color(0xFFF3F5F8),
      appBar: AppBar(
        title: const Text('কমিটি ও দায়িত্ব'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'ভূমিকা অনুযায়ী পদ দিন',
              onPressed: _assignByRole,
              icon: const Icon(Icons.assignment_ind_outlined),
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _members.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'সদস্যদের তথ্য লোড করা যায়নি।\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          final committee = docs.where((d) => _hasPosition(d.data())).toList()
            ..sort((a, b) => _designation(a.data()).compareTo(_designation(b.data())));
          final unassigned = docs.where((d) => !_hasPosition(d.data())).toList()
            ..sort((a, b) => _name(a.data()).compareTo(_name(b.data())));

          return RefreshIndicator(
            onRefresh: () async {
              await _members.get(const GetOptions(source: Source.server));
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(15, 15, 15, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(19),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_navy, Color(0xFF244D78)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x22243F5E),
                        blurRadius: 16,
                        offset: Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: 52,
                        width: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _gold.withValues(alpha: 0.7)),
                        ),
                        child: const Icon(Icons.groups_rounded,
                            color: _gold, size: 29),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('পরিচালনা কমিটি',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                )),
                            const SizedBox(height: 4),
                            Text('${committee.length} জন দায়িত্বপ্রাপ্ত সদস্য',
                                style: const TextStyle(color: Colors.white70)),
                          ],
                        ),
                      ),
                      const Icon(Icons.verified_user_rounded,
                          color: _gold, size: 25),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? _gold.withValues(alpha: 0.12)
                        : _gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.55),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _gold.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.history_toggle_off_rounded,
                            color: Color(0xFF9A741E), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'পরিচালনা কমিটির মেয়াদ: ২ বছর',
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFFE8C97A)
                                : const Color(0xFF9A741E),
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isAdmin)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _assignByRole,
                      icon: const Icon(Icons.assignment_ind_outlined),
                      label: const Text(
                        'পদবি লিখে সদস্য নির্বাচন করুন',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        elevation: 2,
                      ),
                    ),
                  ),
                if (committee.isEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1B2936) : Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      _isAdmin
                          ? 'এখনো কমিটির কোনো পদ নির্ধারণ করা হয়নি। উপরের "পদবি লিখে সদস্য নির্বাচন করুন" বাটনে চাপ দিয়ে পদবি লিখুন এবং যেসব সদস্যকে এই পদ দেবেন তাদের নাম সিলেক্ট করুন।'
                          : 'এখনো কোনো সদস্যকে কমিটির পদ দেওয়া হয়নি।',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54,
                        height: 1.5,
                      ),
                    ),
                  ),
                if (committee.isNotEmpty) ...[
                  _sectionLabel('কমিটির দায়িত্বপ্রাপ্ত সদস্য', committee.length),
                  ...committee.map((doc) => _memberTile(doc, committeeMember: true)),
                ],
                if (_isAdmin) ...[
                  _sectionLabel('সাধারণ সদস্য — পদ নির্ধারণ করুন', unassigned.length),
                  if (unassigned.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('সব সদস্যের পদ নির্ধারণ করা হয়েছে।'),
                    )
                  else
                    ...unassigned.map((doc) => _memberTile(doc, committeeMember: false)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
