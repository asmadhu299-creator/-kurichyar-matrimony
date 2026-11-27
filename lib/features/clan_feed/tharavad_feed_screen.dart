import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../widgets/tharavadu/in_chat_poll.dart';

class TharavadFeedScreen extends StatefulWidget {
  final UserProfile? currentUser;
  final String? tharavaduId;
  final String? tharavaduName;

  const TharavadFeedScreen({
    super.key,
    this.currentUser,
    this.tharavaduId,
    this.tharavaduName,
  });

  @override
  State<TharavadFeedScreen> createState() => _TharavadFeedScreenState();
}

class _TharavadFeedScreenState extends State<TharavadFeedScreen> {
  String? _selectedCategory;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _feedPostsStream;

  @override
  void initState() {
    super.initState();
    try {
      if (Firebase.apps.isNotEmpty) {
        _feedPostsStream = FirebaseFirestore.instance
            .collection('tharavadu_posts')
            .orderBy('created_at', descending: true)
            .limit(30)
            .snapshots();
      }
    } catch (_) {}
  }

  // 10 ഫീച്ചറുകളുടെ ലിസ്റ്റും ഐക്കണുകളും
  final List<Map<String, dynamic>> feedOptions = const [
    {'title': 'പോളിംഗ് & വോട്ടെടുപ്പ്', 'icon': Icons.poll, 'type': 'poll'},
    {'title': 'തറവാട് ക്വിസ്', 'icon': Icons.quiz, 'type': 'quiz'},
    {'title': 'പ്രതിഭകൾ (Talent)', 'icon': Icons.star, 'type': 'talent'},
    {'title': 'നാടൻപാട്ട് കോർണർ', 'icon': Icons.music_note, 'type': 'music'},
    {'title': 'പഴയ ഓർമ്മകൾ', 'icon': Icons.photo_album, 'type': 'memory'},
    {'title': 'ആശംസകൾ & കാർഡുകൾ', 'icon': Icons.card_giftcard, 'type': 'wish'},
    {'title': 'ചോദ്യോത്തരങ്ങൾ (Q&A)', 'icon': Icons.question_answer, 'type': 'qa'},
    {'title': 'നാടൻ സ്റ്റിക്കറുകൾ', 'icon': Icons.emoji_emotions, 'type': 'sticker'},
    {'title': 'പാചകക്കുറിപ്പുകൾ', 'icon': Icons.restaurant_menu, 'type': 'recipe'},
    {'title': 'തറവാട്ട് വിശേഷങ്ങൾ', 'icon': Icons.article, 'type': 'newsletter'},
  ];

  @override
  Widget build(BuildContext context) {
    final title = widget.tharavaduName != null && widget.tharavaduName!.isNotEmpty
        ? '${widget.tharavaduName} തറവാട് വിശേഷങ്ങൾ'
        : 'തറവാട് ഫീഡ് & വിശേഷങ്ങൾ';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        elevation: 1,
        actions: [
          if (_selectedCategory != null)
            IconButton(
              tooltip: 'ഫിൽട്ടർ മാറ്റുക',
              icon: const Icon(Icons.filter_alt_off),
              onPressed: () {
                setState(() => _selectedCategory = null);
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // മുകളിൽ കാണുന്ന 10 ഫീച്ചറുകളുടെ ഹോറിസോണ്ടൽ മെനു
          Container(
            height: 110,
            padding: const EdgeInsets.symmetric(vertical: 8),
            color: Colors.white,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: feedOptions.length,
              itemBuilder: (context, index) {
                final item = feedOptions[index];
                final isSelected = _selectedCategory == item['type'];

                return GestureDetector(
                  onTap: () {
                    _onFeatureSelected(item['type'] as String, item['title'] as String);
                  },
                  child: Container(
                    width: 90,
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.indigo.shade50 : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? Colors.indigo : Colors.indigo.shade100,
                        width: isSelected ? 2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.12),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          item['icon'] as IconData,
                          color: isSelected ? Colors.indigo.shade800 : Colors.indigo,
                          size: 28,
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: Text(
                            item['title'] as String,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.bold,
                              color: isSelected ? Colors.indigo.shade900 : Colors.black87,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1, thickness: 1),

          // തറവാട് ഫീഡ് പോസ്റ്റുകൾ കാണിക്കുന്ന ലിസ്റ്റ്
          Expanded(
            child: _buildFeedList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreatePostModal,
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('വിശേഷം പങ്കുവെക്കുക', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildFeedList() {
    final tharavaduId = widget.tharavaduId ??
        widget.currentUser?.motherClanId.toString() ??
        MockData().currentUser?.motherClanId.toString() ??
        'all';

    // Firestore തറവാട് പോസ്റ്റുകളുടെ സ്ട്രീം
    bool hasFirebase = false;
    try {
      hasFirebase = Firebase.apps.isNotEmpty;
    } catch (_) {}

    if (!hasFirebase) {
      return _buildSampleFeedList();
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _feedPostsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Colors.indigo));
        }

        final docs = snapshot.data?.docs ?? [];
        final filteredDocs = docs.where((doc) {
          final data = doc.data();
          if (_selectedCategory != null) {
            final category = (data['category'] ?? data['type'])?.toString();
            if (category != _selectedCategory) return false;
          }
          if (tharavaduId != 'all' && tharavaduId.isNotEmpty) {
            final clanId = data['clan_id']?.toString();
            if (clanId != null && clanId != '0' && clanId != tharavaduId) {
              return false;
            }
          }
          return true;
        }).toList();

        if (filteredDocs.isEmpty) {
          return _buildSampleFeedList();
        }

        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 80),
          itemCount: filteredDocs.length,
          itemBuilder: (context, index) {
            final post = filteredDocs[index].data();
            return _buildPostCard(
              authorName: post['author_name']?.toString() ?? 'കുടുംബാംഗം',
              text: post['text']?.toString() ?? post['message']?.toString() ?? '',
              category: post['category']?.toString(),
              pollData: post['message_type'] == 'POLL' ? post : null,
              index: index,
            );
          },
        );
      },
    );
  }

  // സാമ്പിൾ പോസ്റ്റുകൾ (ഡാറ്റ ലഭ്യമല്ലെങ്കിൽ)
  Widget _buildSampleFeedList() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 80),
      itemCount: 5,
      itemBuilder: (context, index) {
        return _buildPostCard(
          authorName: 'കുടുംബാംഗം',
          text: 'ഇത് തറവാട് ഫീഡിലെ പോസ്റ്റ് നം #${index + 1} ആണ്. ഇവിടെ പുതിയ വിശേഷങ്ങളോ പാചകക്കുറിപ്പുകളോ പങ്കുവെക്കാം.',
          index: index,
        );
      },
    );
  }

  Widget _buildPostCard({
    required String authorName,
    required String text,
    String? category,
    Map<String, dynamic>? pollData,
    required int index,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.indigo.shade700,
                  radius: 18,
                  child: Text(
                    authorName.isNotEmpty ? authorName[0] : 'ത',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        authorName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        'തറവാട് അംഗം • ഇപ്പോൾ',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                if (category != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.indigo.shade200),
                    ),
                    child: Text(
                      category,
                      style: TextStyle(fontSize: 10, color: Colors.indigo.shade900, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (pollData != null)
              InChatPollWidget(
                msg: pollData,
                isClanMember: true,
                onVote: (idx) {},
              )
            else
              Text(
                text,
                style: const TextStyle(fontSize: 13.5, color: Colors.black87, height: 1.4),
              ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('👍 ലൈക്ക് ചെയ്തു!'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  icon: const Icon(Icons.thumb_up_alt_outlined, size: 18, color: Colors.indigo),
                  label: const Text('ലൈക്ക്', style: TextStyle(color: Colors.indigo)),
                ),
                TextButton.icon(
                  onPressed: () => _openCommentsSheet(authorName),
                  icon: const Icon(Icons.comment_outlined, size: 18, color: Colors.indigo),
                  label: const Text('കമന്റ്', style: TextStyle(color: Colors.indigo)),
                ),
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('🔗 പോസ്റ്റ് ലിങ്ക് പകർത്തി'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_outlined, size: 18, color: Colors.indigo),
                  label: const Text('പങ്കുവെക്കുക', style: TextStyle(color: Colors.indigo)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ഓരോ ഫീച്ചർ ക്ലിക്ക് ചെയ്യുമ്പോഴും പ്രവർത്തിക്കേണ്ട ഫങ്ഷൻ
  void _onFeatureSelected(String type, String title) {
    setState(() {
      _selectedCategory = (_selectedCategory == type) ? null : type;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  feedOptions.firstWhere((e) => e['type'] == type)['icon'] as IconData,
                  color: Colors.indigo,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$title വിഭാഗത്തിലെ പുതിയ പോസ്റ്റുകൾ താഴെ ഫിൽട്ടർ ചെയ്തിട്ടുണ്ട്. പുതിയത് ചേർക്കാൻ താഴെയുള്ള ബട്ടൺ ഉപയോഗിക്കാം.',
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openCreatePostModal(preselectedCategory: type);
                },
                icon: const Icon(Icons.add, color: Colors.white),
                label: Text(
                  '$title ചേർക്കുക',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCreatePostModal({String? preselectedCategory}) {
    final textController = TextEditingController();
    String? selectedType = preselectedCategory ?? 'newsletter';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'പുതിയ തറവാട്ട് വിശേഷം പങ്കുവെക്കുക',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: InputDecoration(
                    labelText: 'വിഭാഗം തിരഞ്ഞെടുക്കുക',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: feedOptions.map((opt) {
                    return DropdownMenuItem<String>(
                      value: opt['type'] as String,
                      child: Row(
                        children: [
                          Icon(opt['icon'] as IconData, size: 18, color: Colors.indigo),
                          const SizedBox(width: 8),
                          Text(opt['title'] as String, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setModalState(() => selectedType = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: textController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'നിങ്ങളുടെ കുറിപ്പ് അല്ലെങ്കിൽ വിവരങ്ങൾ ഇവിടെ എഴുതുക...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      final content = textController.text.trim();
                      if (content.isEmpty) return;
                      Navigator.pop(ctx);

                      final me = widget.currentUser ?? MockData().currentUser;
                      try {
                        await FirebaseFirestore.instance.collection('tharavadu_posts').add({
                          'text': content,
                          'message': content,
                          'category': selectedType,
                          'author_name': me?.name.isNotEmpty == true ? me!.name : 'അംഗം',
                          'author_id': me?.id ?? 'guest',
                          'clan_id': me?.motherClanId ?? 0,
                          'created_at': FieldValue.serverTimestamp(),
                        });

                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('✅ വിശേഷം വിജയകരമായി പങ്കുവെച്ചു!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('പോസ്റ്റ് ചെയ്യാൻ കഴിഞ്ഞില്ല: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('പോസ്റ്റ് ചെയ്യുക', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCommentsSheet(String postAuthor) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.6,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              '$postAuthor-ന്റെ പോസ്റ്റിലെ കമന്റുകൾ',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const Divider(),
            const Expanded(
              child: Center(
                child: Text('ഇതുവരെ കമന്റുകൾ ഒന്നുമില്ല. ആദ്യത്തെ കമന്റ് രേഖപ്പെടുത്തൂ!'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
