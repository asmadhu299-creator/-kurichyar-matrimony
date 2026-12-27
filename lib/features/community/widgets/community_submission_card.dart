import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_strings.dart';
import '../models/community_post.dart';
import '../services/community_post_service.dart';
import 'community_category_helper.dart';
import 'community_photo_uploader.dart';
import 'community_section_card.dart';
import 'community_tharavad_selector.dart';

/// Submission form: 5 categories, description, startAt/endAt date+time,
/// place/area, optional Firebase Storage photos, and admin-only phone.
class CommunitySubmissionCard extends StatefulWidget {
  const CommunitySubmissionCard({super.key});
  @override
  State<CommunitySubmissionCard> createState() =>
      _CommunitySubmissionCardState();
}

class _CommunitySubmissionCardState extends State<CommunitySubmissionCard> {
  String _category = 'community_events';
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  DateTime _startAt = DateTime.now();
  DateTime _endAt = DateTime.now().add(const Duration(days: 7));
  DateTime _noticeDate = DateTime.now();
  String? _tharavad;
  bool get _isObituary => _category == 'obituary';
  List<XFile> _photos = [];
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _venueCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime(bool isStart) async {
    final base = isStart ? _startAt : _endAt;
    final date = await showDatePicker(
        context: context,
        initialDate: base,
        firstDate: DateTime(2024),
        lastDate: DateTime(2035));
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (!mounted) return;
    final combined = DateTime(
        date.year, date.month, date.day, time?.hour ?? 0, time?.minute ?? 0);
    setState(() {
      if (isStart) {
        _startAt = combined;
        if (_endAt.isBefore(_startAt)) _endAt = _startAt;
      } else {
        _endAt = combined;
      }
    });
  }

  Future<void> _pickNoticeDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _noticeDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _noticeDate = date);
  }

  void _snack(String msg, [Color? color]) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return _snack(AppStrings.of(context, 'commTitleLabel'));
    if (_phoneCtrl.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      return _snack(AppStrings.of(context, 'commPrivatePhoneError'));
    }
    if (_isObituary && _tharavad == null) {
      return _snack(AppStrings.of(context, 'commSelectTharavad'));
    }
    if (!_isObituary && _endAt.isBefore(_startAt)) {
      return _snack(AppStrings.of(context, 'commDateRangeError'));
    }
    final noticeStart =
        DateTime(_noticeDate.year, _noticeDate.month, _noticeDate.day);
    final today = DateTime.now();
    final expiryBase = noticeStart.isAfter(today) ? noticeStart : today;
    setState(() => _saving = true);
    try {
      await const CommunityPostService().submit(
        category: _category,
        title: title,
        body: _bodyCtrl.text.trim(),
        venue: _venueCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        startAt: _isObituary ? noticeStart : _startAt,
        endAt: _isObituary ? expiryBase.add(const Duration(days: 7)) : _endAt,
        tharavad: _tharavad,
        photos: List.of(_photos),
      );
      _titleCtrl.clear();
      _bodyCtrl.clear();
      _venueCtrl.clear();
      _phoneCtrl.clear();
      if (mounted) {
        setState(() {
          _photos = [];
          _tharavad = null;
        });
        _snack(
            AppStrings.of(context,
                _isObituary ? 'commPublished' : 'commSubmittedPending'),
            const Color(0xFF166534));
      }
    } catch (_) {
      if (mounted) {
        _snack(AppStrings.of(context, 'commSubmitFailed'),
            const Color(0xFF991B1B));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => CommunitySectionCard(
        icon: Icons.post_add_rounded,
        title: AppStrings.of(context, 'commSubmitCardTitle'),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              AppStrings.of(context,
                  _isObituary ? 'commObituaryHelper' : 'commSubmitCardSub'),
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            decoration: const InputDecoration(
                border: OutlineInputBorder(), isDense: true),
            items: [
              for (final c in kCommunityCategories)
                DropdownMenuItem(
                    value: c,
                    child: Text(
                      CommunityCategoryHelper.label(context, c),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ))
            ],
            onChanged: (v) =>
                setState(() => _category = v ?? 'community_events'),
          ),
          const SizedBox(height: 8),
          if (_isObituary) ...[
            CommunityTharavadSelector(
              value: _tharavad,
              onSelected: (value) => setState(() => _tharavad = value),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                  labelText: AppStrings.of(context, 'commTitleLabel'),
                  border: const OutlineInputBorder(),
                  isDense: true)),
          const SizedBox(height: 8),
          TextField(
              controller: _bodyCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                  labelText: AppStrings.of(context, 'commBodyLabel'),
                  border: const OutlineInputBorder(),
                  isDense: true)),
          const SizedBox(height: 8),
          TextField(
              controller: _venueCtrl,
              decoration: InputDecoration(
                  labelText: AppStrings.of(context, 'commVenueLabel'),
                  border: const OutlineInputBorder(),
                  isDense: true)),
          const SizedBox(height: 8),
          if (_isObituary)
            OutlinedButton(
                onPressed: _pickNoticeDate,
                child: Text(
                    '${AppStrings.of(context, 'commNoticeDate')}: ${CommunityCategoryHelper.formatDay(_noticeDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12)))
          else ...[
            OutlinedButton(
                onPressed: () => _pickDateTime(true),
                child: Text(
                    '${AppStrings.of(context, 'commStartDate')}: ${CommunityCategoryHelper.formatDate(_startAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12))),
            const SizedBox(height: 6),
            OutlinedButton(
                onPressed: () => _pickDateTime(false),
                child: Text(
                    '${AppStrings.of(context, 'commEndDate')}: ${CommunityCategoryHelper.formatDate(_endAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12))),
          ],
          const SizedBox(height: 6),
          OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              onPressed: () async {
                final p = await CommunityPhotoUploader.pickPhotos();
                if (mounted && p.isNotEmpty) setState(() => _photos = p);
              },
              label: Text(
                  _photos.isEmpty
                      ? AppStrings.of(context, 'commAddPhotos')
                      : AppStrings.of(context, 'commPhotosSelected',
                          args: {'count': '${_photos.length}'}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12))),
          const SizedBox(height: 8),
          TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                  labelText: AppStrings.of(context, 'commPrivatePhoneLabel'),
                  border: const OutlineInputBorder(),
                  isDense: true)),
          const SizedBox(height: 10),
          ElevatedButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                AppStrings.of(context,
                    _isObituary ? 'commPublishNotice' : 'commSubmitForApproval'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white)),
        ]),
      );
}
