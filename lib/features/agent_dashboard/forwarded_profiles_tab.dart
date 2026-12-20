import 'package:flutter/material.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/utils/photo_helper.dart';
import 'profile_review_card.dart';
import 'services/admin_queue_service.dart';

/// Displays forwarded and approved profiles (old & new) live from Firestore.
class ForwardedProfilesTab extends StatefulWidget {
  final UserProfile? currentUser;
  const ForwardedProfilesTab({super.key, this.currentUser});

  @override
  State<ForwardedProfilesTab> createState() => _ForwardedProfilesTabState();
}

class _ForwardedProfilesTabState extends State<ForwardedProfilesTab> {
  late Stream<List<UserProfile>> _forwardedStream;

  @override
  void initState() {
    super.initState();
    _forwardedStream = _createStream();
  }

  Stream<List<UserProfile>> _createStream() =>
      AdminQueueService.watchForUser(user: widget.currentUser, forwardedOnly: true);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>>(
      stream: _forwardedStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snapshot.data ?? [];
        return RefreshIndicator(
          onRefresh: () async => setState(() => _forwardedStream = _createStream()),
          child: list.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 120),
                  Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല', style: TextStyle(fontSize: 16, color: Colors.grey))),
                ])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, index) {
                    final p = list[index];
                    final displayId = CanonicalIdentity.resolveEmailUid(
                      email: p.email,
                      fallbackUid: p.id,
                      rawData: p.rawProfileData,
                    );
                    final isReview = !p.isApproved;
                    final photo = getSafePhotoUrl(p, rawProfileData: p.rawProfileData);
                    final hasPhoto = photo.startsWith('http');
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(backgroundImage: hasPhoto ? NetworkImage(photo) : null, child: hasPhoto ? null : const Icon(Icons.person)),
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${displayId.isNotEmpty ? "ID: $displayId • " : ""}${isReview ? "പരിശോധനയിൽ" : "അംഗീകരിച്ചു"}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Icon(isReview ? Icons.hourglass_top : Icons.check_circle, color: isReview ? Colors.orange : Colors.green),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileReviewCard(profile: p))).then((_) {
                          if (mounted) setState(() => _forwardedStream = _createStream());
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
