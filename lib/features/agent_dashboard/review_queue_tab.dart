import 'package:flutter/material.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/utils/photo_helper.dart';
import 'profile_review_card.dart';
import 'services/admin_queue_service.dart';

/// Displays real-time pending user profiles (both old and newly submitted) for Admin review.
class ReviewQueueTab extends StatefulWidget {
  final UserProfile? currentUser;
  const ReviewQueueTab({super.key, this.currentUser});

  @override
  State<ReviewQueueTab> createState() => _ReviewQueueTabState();
}

class _ReviewQueueTabState extends State<ReviewQueueTab> {
  late Stream<List<UserProfile>> _queueStream;

  @override
  void initState() {
    super.initState();
    _queueStream = _createStream();
  }

  Stream<List<UserProfile>> _createStream() =>
      AdminQueueService.watchForUser(user: widget.currentUser, forwardedOnly: false);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>>(
      stream: _queueStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final pending = snapshot.data ?? [];
        return RefreshIndicator(
          onRefresh: () async => setState(() => _queueStream = _createStream()),
          child: pending.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 120),
                  Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല', style: TextStyle(fontSize: 16, color: Colors.grey))),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: pending.length,
                  itemBuilder: (_, index) {
                    final p = pending[index];
                    final displayId = CanonicalIdentity.resolveEmailUid(
                      email: p.email,
                      fallbackUid: p.id,
                      rawData: p.rawProfileData,
                    );
                    final photo = getSafePhotoUrl(p, rawProfileData: p.rawProfileData);
                    final hasPhoto = photo.startsWith('http');
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(backgroundImage: hasPhoto ? NetworkImage(photo) : null, child: hasPhoto ? null : const Icon(Icons.person)),
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${displayId.isNotEmpty ? "ID: $displayId • " : ""}${p.accountStatus.name}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileReviewCard(profile: p))).then((_) {
                          if (mounted) setState(() => _queueStream = _createStream());
                        }),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
