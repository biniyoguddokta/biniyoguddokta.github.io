import 'package:flutter/material.dart';

import '../services/api_service.dart';

class CommitteeScreen extends StatefulWidget {
  final String userRole;
  const CommitteeScreen({super.key, required this.userRole});

  @override
  State<CommitteeScreen> createState() => _CommitteeScreenState();
}

class _CommitteeScreenState extends State<CommitteeScreen> {
  static const _navy = Color(0xFF142F52);
  static const _gold = Color(0xFFD6B15E);

  /// সাধারণ সদস্য হিসেবে গণ্য — কমিটি পেজে দেখাবে না
  static const _ordinary = <String>{
    '',
    'সদস্য',
    'সাধারণ সদস্য',
    'সাধারণ',
    'member',
    'general member',
    'নাই',
    'নেই',
    '-',
    '—',
    'none',
    'null',
  };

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

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _allMembers = [];

  bool get _isAdmin {
    final r = widget.userRole.trim().toLowerCase();
    return r == 'admin' || r == 'administrator';
  }

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ApiService.getAllMembers();
      final list = <Map<String, dynamic>>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            list.add(Map<String, dynamic>.from(item));
          }
        }
      }
      // নাম অনুযায়ী সাজানো
      list.sort((a, b) => _name(a).compareTo(_name(b)));
      if (!mounted) return;
      setState(() {
        _allMembers = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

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
      'designation',
      'Designation',
      'committeePosition',
      'CommitteePosition',
      'committeeDesignation',
      'CommitteeDesignation',
      'position',
      'Position',
      'পদবি',
      'কমিটির পদ',
      'দায়িত্ব',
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
        'name',
        'Name',
        'memberName',
        'MemberName',
        'সদস্যের নাম',
      ]);

  String _phone(Map<String, dynamic> data) => _text(data, [
        'phone',
        'Phone',
        'mobile',
        'Mobile',
        'মোবাইল',
      ]);

  String _memberKey(Map<String, dynamic> data) {
    final phone = _phone(data);
    if (phone.isNotEmpty) return 'p_$phone';
    final id = (data['id'] ?? data['ID'] ?? data['MemberID'] ?? data['memberId'] ?? '')
        .toString();
    if (id.isNotEmpty) return 'i_$id';
    return 'n_${_name(data)}';
  }

  List<Map<String, dynamic>> get _committee =>
      _allMembers.where(_hasPosition).toList();

  List<Map<String, dynamic>> get _unassigned =>
      _allMembers.where((m) => !_hasPosition(m)).toList();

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
                        final selected = controller.text.trim() == option;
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
                    : () => Navigator.pop(
                          dialogContext,
                          controller.text.trim(),
                        ),
                child: const Text('পরবর্তী'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    return value;
  }

  /// অ্যাডমিন: পদ বাছাই → সব সদস্যের তালিকা থেকে মাল্টি-সিলেক্ট
  Future<void> _assignByRole() async {
    if (!_isAdmin) return;
    final role = await _pickRole();
    if (role == null || !mounted) return;

    if (_allMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('কোনো সদস্য পাওয়া যায়নি। রিফ্রেশ করে আবার চেষ্টা করুন।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final selected = <String>{};
    // আগে থেকে এই পদে থাকাদের প্রি-সিলেক্ট
    for (final m in _allMembers) {
      if (_designation(m) == role) {
        selected.add(_memberKey(m));
      }
    }

    String query = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final filtered = _allMembers.where((m) {
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return _name(m).toLowerCase().contains(q) ||
                _phone(m).toLowerCase().contains(q) ||
                _designation(m).toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: Text('"$role" পদের জন্য সদস্য নির্বাচন করুন'),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                children: [
                  Text(
                    'মোট ${_allMembers.length} জন সদস্য — যতজনকে এই পদ দিতে চান সিলেক্ট করুন',
                    style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'নাম বা ফোন দিয়ে খুঁজুন',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setDialogState(() => query = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'নির্বাচিত: ${selected.length} জন',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('কোনো সদস্য মেলেনি'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, index) {
                              final data = filtered[index];
                              final key = _memberKey(data);
                              final name = _name(data);
                              final phone = _phone(data);
                              final currentRole = _designation(data);
                              return CheckboxListTile(
                                value: selected.contains(key),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(
                                  name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
                                ),
                                subtitle: Text(
                                  [
                                    if (phone.isNotEmpty) phone,
                                    if (currentRole.isNotEmpty &&
                                        currentRole != role)
                                      'বর্তমান: $currentRole',
                                  ].join(' · '),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(key);
                                    } else {
                                      selected.remove(key);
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
      var ok = 0;
      var fail = 0;
      for (final m in _allMembers) {
        final key = _memberKey(m);
        if (!selected.contains(key)) continue;
        final phone = _phone(m);
        if (phone.isEmpty) {
          fail++;
          continue;
        }
        try {
          final result = await ApiService.updateDesignation(
            phone: phone,
            designation: role,
          );
          final status = (result['status'] ?? '').toString().toLowerCase();
          if (status == 'success') {
            ok++;
            // লোকাল আপডেট
            m['designation'] = role;
            m['Designation'] = role;
            m['position'] = role;
            m['Position'] = role;
          } else {
            fail++;
          }
        } catch (_) {
          fail++;
        }
      }
      if (!mounted) return;
      setState(() {}); // UI রিফ্রেশ
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fail == 0
                ? '$ok জন সদস্যকে "$role" পদে নির্ধারণ করা হয়েছে।'
                : '$ok জন সফল, $fail জন ব্যর্থ।',
          ),
          backgroundColor: fail == 0 ? null : Colors.orange,
        ),
      );
      await _loadMembers();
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

  Future<void> _editDesignation(Map<String, dynamic> member) async {
    if (!_isAdmin) return;
    final current = _designation(member);
    final controller = TextEditingController(
      text: _designationOptions.contains(current) ? '' : current,
    );
    String selectedOption =
        _designationOptions.contains(current) ? current : _otherOptionKey;

    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: Text(
              _name(member).isEmpty
                  ? 'পদবি নির্ধারণ'
                  : '${_name(member)} — পদবি',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ..._designationOptions.map((option) {
                      return RadioListTile<String>(
                        dense: true,
                        title: Text(option),
                        value: option,
                        groupValue: selectedOption,
                        onChanged: (v) {
                          if (v == null) return;
                          setDialogState(() {
                            selectedOption = v;
                            controller.clear();
                          });
                        },
                      );
                    }),
                    RadioListTile<String>(
                      dense: true,
                      title: const Text('অন্যান্য (নিজে লিখুন)'),
                      value: _otherOptionKey,
                      groupValue: selectedOption,
                      onChanged: (v) {
                        if (v == null) return;
                        setDialogState(() => selectedOption = v);
                      },
                    ),
                    if (selectedOption == _otherOptionKey)
                      TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          labelText: 'পদবি লিখুন',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, ''),
                      child: const Text(
                        'পদবি মুছুন (সাধারণ সদস্য)',
                        style: TextStyle(color: Colors.red),
                      ),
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
                onPressed: () {
                  final result = selectedOption == _otherOptionKey
                      ? controller.text.trim()
                      : selectedOption;
                  Navigator.pop(dialogContext, result);
                },
                child: const Text('সেভ'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;

    final phone = _phone(member);
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সদস্যের ফোন নম্বর নেই — আপডেট করা যায়নি।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      await ApiService.updateDesignation(
        phone: phone,
        designation: value.trim(),
      );
      if (!mounted) return;
      await _loadMembers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value.trim().isEmpty
                ? 'পদবি মুছে সাধারণ সদস্য করা হয়েছে।'
                : 'পদবি আপডেট হয়েছে: ${value.trim()}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('পদবি আপডেট হয়নি: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _memberTile(
    Map<String, dynamic> data, {
    required bool committeeMember,
  }) {
    final name = _name(data);
    final designation = _designation(data);
    final phone = _phone(data);
    final initial = name.isEmpty ? '?' : name.characters.first;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: committeeMember
              ? _gold.withValues(alpha: 0.45)
              : Colors.grey.shade200,
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: committeeMember ? _navy : Colors.grey.shade400,
          child: Text(
            initial,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          committeeMember
              ? designation
              : (phone.isNotEmpty ? phone : 'পদ নির্ধারণ হয়নি'),
          style: TextStyle(
            color: committeeMember ? const Color(0xFF9A741E) : Colors.grey[600],
            fontWeight: committeeMember ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        trailing: _isAdmin
            ? IconButton(
                tooltip:
                    committeeMember ? 'পদবি পরিবর্তন' : 'কমিটির পদ দিন',
                onPressed: () => _editDesignation(data),
                icon: Icon(
                  committeeMember
                      ? Icons.edit_rounded
                      : Icons.add_circle_outline,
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
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count জন',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final committee = _committee;
    final unassigned = _unassigned;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF101820) : const Color(0xFFF3F5F8),
      appBar: AppBar(
        title: const Text('কমিটি ও দায়িত্ব'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'রিফ্রেশ',
            onPressed: _loading ? null : _loadMembers,
            icon: const Icon(Icons.refresh),
          ),
          if (_isAdmin)
            IconButton(
              tooltip: 'পদবি দিয়ে সদস্য নির্বাচন',
              onPressed: _loading ? null : _assignByRole,
              icon: const Icon(Icons.assignment_ind_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'সদস্যদের তথ্য লোড করা যায়নি।\n$_error',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadMembers,
                          child: const Text('আবার চেষ্টা'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMembers,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    children: [
                      if (_isAdmin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                elevation: 2,
                              ),
                            ),
                          ),
                        ),
                      if (_allMembers.isEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 16),
                          padding: const EdgeInsets.all(17),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1B2936)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Text(
                            'কোনো সদস্য পাওয়া যায়নি। সদস্য তালিকা খালি বা লোড হয়নি।',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      if (committee.isEmpty && _allMembers.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(17),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1B2936)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            _isAdmin
                                ? 'এখনো কমিটির কোনো পদ নির্ধারণ করা হয়নি। উপরের বাটনে চাপ দিয়ে পদবি লিখুন এবং সদস্য সিলেক্ট করুন।'
                                : 'এখনো কোনো সদস্যকে কমিটির পদ দেওয়া হয়নি।',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color:
                                  isDark ? Colors.white70 : Colors.black54,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (committee.isNotEmpty) ...[
                        _sectionLabel(
                          'কমিটির দায়িত্বপ্রাপ্ত সদস্য',
                          committee.length,
                        ),
                        ...committee.map(
                          (m) =>
                              _memberTile(m, committeeMember: true),
                        ),
                      ],
                      // অ্যাডমিন: সব সদস্য দেখে পদ দিতে পারবে
                      if (_isAdmin) ...[
                        _sectionLabel(
                          'সাধারণ সদস্য — পদ নির্ধারণ করুন',
                          unassigned.length,
                        ),
                        if (unassigned.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'সব সদস্যের পদ নির্ধারণ করা হয়েছে।',
                            ),
                          )
                        else
                          ...unassigned.map(
                            (m) =>
                                _memberTile(m, committeeMember: false),
                          ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
