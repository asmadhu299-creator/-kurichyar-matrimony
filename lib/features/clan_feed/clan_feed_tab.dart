import 'package:flutter/material.dart';
import 'widgets/tharavad_horizontal_circles.dart';
import 'widgets/global_feed_header.dart';
import 'widgets/global_feed_posts_list.dart';
import 'widgets/create_feed_post_dialog.dart';
import 'package:kurichiyar_matrimony/core/services/guest_permission_service.dart';

class ClanFeedTab extends StatefulWidget {
  const ClanFeedTab({super.key});

  @override
  State<ClanFeedTab> createState() => _ClanFeedTabState();
}

class _ClanFeedTabState extends State<ClanFeedTab> {
  String _selectedFilter = 'all'; // 'all', 'panthi', 'bandhu', 'guest_hub'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: TharavadHorizontalCircles()),
          SliverToBoxAdapter(
            child: GlobalFeedHeader(
              selectedFilter: _selectedFilter,
              onFilterChanged: (filter) {
                setState(() => _selectedFilter = filter);
              },
            ),
          ),
          GlobalFeedPostsList(selectedFilter: _selectedFilter),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF000080),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () {
          if (GuestPermissionService.isGuest) {
            GuestPermissionService.showUploadRestrictedDialog(context);
            return;
          }
          showDialog(
            context: context,
            builder: (context) => const CreateFeedPostDialog(),
          );
        },
      ),
    );
  }
}
