import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import 'widgets/tharavad_feed_body.dart';
import 'widgets/tharavad_feed_category_bar.dart';
import 'widgets/tharavad_feed_create_sheet.dart';
import 'widgets/tharavad_feed_modals.dart';

class TharavadFeedScreen extends StatefulWidget {
  final UserProfile? currentUser;
  final String? tharavaduId;
  final String? tharavaduName;
  const TharavadFeedScreen({super.key, this.currentUser, this.tharavaduId, this.tharavaduName});

  @override
  State<TharavadFeedScreen> createState() => _TharavadFeedScreenState();
}

class _TharavadFeedScreenState extends State<TharavadFeedScreen> {
  String? _selectedCategory;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _feedStream;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _feedStream = FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .orderBy('created_at', descending: true)
          .limit(30)
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (widget.tharavaduName?.isNotEmpty ?? false)
        ? '${widget.tharavaduName} തറവാട് വിശേഷങ്ങൾ'
        : 'തറവാട് ഫീഡ് & വിശേഷങ്ങൾ';
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          if (_selectedCategory != null)
            IconButton(icon: const Icon(Icons.filter_alt_off), onPressed: () => setState(() => _selectedCategory = null)),
        ],
      ),
      body: Column(
        children: [
          TharavadFeedCategoryBar(
            selectedCategory: _selectedCategory,
            onSelect: (type, catTitle) {
              setState(() => _selectedCategory = _selectedCategory == type ? null : type);
              TharavadFeedModals.showCategorySheet(
                context,
                type: type,
                title: catTitle,
                onAddTap: () => TharavadFeedCreateSheet.show(
                  context, currentUser: widget.currentUser, preselectedCategory: type,
                ),
              );
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: TharavadFeedBody(
              stream: _feedStream,
              selectedCategory: _selectedCategory,
              tharavaduId: widget.tharavaduId,
              currentUser: widget.currentUser,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => TharavadFeedCreateSheet.show(context, currentUser: widget.currentUser),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('വിശേഷം പങ്കുവെക്കുക'),
      ),
    );
  }
}
