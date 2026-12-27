import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_strings.dart';
import '../../community/models/community_post.dart';
import '../../community/widgets/community_category_helper.dart';

/// Admin-only approval card showing content, dates, photo, private phone + call action.
class AdminCommunityApprovalItem extends StatelessWidget {
  final CommunityPost post;
  const AdminCommunityApprovalItem({super.key, required this.post});

  Future<void> _update(Map<String, dynamic> data) async =>
      await CommunityPost.collectionRef?.doc(post.id).update(data);

  Future<void> _call(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final range = [
      if (post.startAt != null)
        post.category == 'obituary'
            ? CommunityCategoryHelper.formatDay(post.startAt!)
            : CommunityCategoryHelper.formatDate(post.startAt!),
      if (post.category != 'obituary' && post.endAt != null)
        CommunityCategoryHelper.formatDate(post.endAt!),
    ].join(' → ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: post.status == 'pending' ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: post.status == 'pending' ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(post.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)))),
          IconButton(
            tooltip: AppStrings.of(context, 'commPinnedToggle'),
            icon: Icon(post.isPinned ? Icons.push_pin : Icons.push_pin_outlined, color: post.isPinned ? const Color(0xFFB45309) : Colors.grey, size: 18),
            onPressed: () => _update({'is_pinned': !post.isPinned}),
          ),
        ]),
        Text('${CommunityCategoryHelper.label(context, post.category)} • ${post.status}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF000080))),
        if (range.isNotEmpty) Text(range, style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155))),
        if (post.category == 'obituary' && post.tharavad.isNotEmpty)
          Text('${AppStrings.of(context, 'commTharavad')}: ${post.tharavad}'),
        if (post.venue.isNotEmpty) Text(post.venue, style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155))),
        if (post.body.isNotEmpty) ...[const SizedBox(height: 4), Text(post.body, style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)))],
        if (post.allPhotos.isNotEmpty) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: post.allPhotos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(post.allPhotos[i], width: 100, height: 84, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        FutureBuilder(
          future: CommunityPost.privateRef?.doc(post.id).get(),
          builder: (ctx, snap) {
            final phone = snap.data?.data()?['submitter_phone']?.toString().trim() ?? '';
            if (phone.isEmpty) return Text(AppStrings.of(ctx, 'commPrivatePhoneHidden'), style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)));
            return TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: const Color(0xFF000080)),
              onPressed: () => _call(phone), icon: const Icon(Icons.call, size: 16),
              label: Text('${AppStrings.of(ctx, 'commCallSubmitter')}: $phone', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            );
          },
        ),
        Row(children: [
          if (post.category != 'obituary' || post.status != 'approved') ...[
          Expanded(child: ElevatedButton(onPressed: () => _update({'status': 'approved', 'is_active': true}),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
              child: Text(AppStrings.of(context, 'commApprove'), style: const TextStyle(fontSize: 12)))),
          const SizedBox(width: 8),
          ],
          Expanded(child: OutlinedButton(onPressed: () => _update({'status': 'rejected', 'is_active': false}),
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF991B1B), side: const BorderSide(color: Color(0xFF991B1B)), visualDensity: VisualDensity.compact),
              child: Text(AppStrings.of(context, 'commReject'), style: const TextStyle(fontSize: 12)))),
          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20), onPressed: () async {
            await CommunityPost.collectionRef?.doc(post.id).delete();
            await CommunityPost.privateRef?.doc(post.id).delete();
          }),
        ]),
      ]),
    );
  }
}
