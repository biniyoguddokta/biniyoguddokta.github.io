import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'member_profile_screen.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  List<dynamic> members = [];
  List<dynamic> filteredMembers = [];
  bool isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchMembers();
  }

  ImageProvider? _memberPhoto(Map member) {
    final raw = (member['profilePic'] ?? member['ProfilePicUrl'] ?? member['profilePicUrl'] ?? member['ProfilePic'] ?? '').toString().trim();
    if (raw.isEmpty) return null;
    if (raw.startsWith('data:image/')) {
      final comma = raw.indexOf(',');
      if (comma > 0) {
        try { return MemoryImage(base64Decode(raw.substring(comma + 1))); } catch (_) { return null; }
      }
    }
    if (raw.startsWith('http://') || raw.startsWith('https://')) return NetworkImage(raw);
    if (raw.length > 100) {
      try { return MemoryImage(base64Decode(raw)); } catch (_) { return null; }
    }
    return null;
  }

  void _fetchMembers() async {
    setState(() => isLoading = true);
    var response = await ApiService.getAllMembers();
    
    if (response is Map && response.containsKey('error')) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response['error']), backgroundColor: Colors.red),
        );
      }
      return;
    }

    if (response is List) {
      setState(() {
        members = response;
        filteredMembers = response;
        isLoading = false;
      });
    } else {
      setState(() => isLoading = false);
    }
  }

  void _filterMembers(String query) {
    setState(() {
      filteredMembers = members.where((member) {
        String name = member['Name'].toString().toLowerCase();
        String phone = member['Phone'].toString();
        return name.contains(query.toLowerCase()) || phone.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // ব্যাকগ্রাউন্ড কালার
      appBar: AppBar(
        title: const Text("সদস্য তালিকা"),
        backgroundColor: const Color(0xFF142F52),
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchMembers)
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: TextField(
              controller: _searchController,
              onChanged: _filterMembers,
              decoration: InputDecoration(
                hintText: "সদস্য খুঁজুন...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredMembers.isEmpty
                    ? const Center(child: Text("কোনো সদস্য পাওয়া যায়নি!"))
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(), // ধূসর জায়গা ফিক্স
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        itemCount: filteredMembers.length,
                        itemBuilder: (context, index) {
                          var member = filteredMembers[index];
                          bool isAdmin = member['Role'].toString() == 'Admin';
                          String name = member['Name'].toString();
                          String designation = member['Designation']?.toString() ?? (isAdmin ? "প্রতিষ্ঠাতা / অ্যাডমিন" : "সদস্য");
                          final photo = _memberPhoto(member);

                          return Card(
                            color: Colors.white,
                            elevation: 1,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: Colors.grey.shade200)),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                              leading: CircleAvatar(
                                radius: 25,
                                backgroundColor: const Color(0xFF142F52),
                                child: photo == null
                                    ? Text(
                                        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                      )
                                    : ClipOval(
                                        child: SizedBox(
                                          width: 50,
                                          height: 50,
                                          child: Image(
                                            image: photo,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Center(
                                              child: Text(
                                                name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                              title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              subtitle: Text(designation, style: TextStyle(color: isAdmin ? const Color(0xFF142F52) : Colors.grey, fontWeight: isAdmin ? FontWeight.bold : FontWeight.normal)),
                              trailing: isAdmin ? const Icon(Icons.workspace_premium, color: Colors.amber) : const Icon(Icons.circle, color: Colors.green, size: 12),
                              onTap: () async {
                                await Navigator.push(context, MaterialPageRoute(builder: (c) => MemberProfileScreen(member: member)));
                                if (mounted) _fetchMembers();
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
