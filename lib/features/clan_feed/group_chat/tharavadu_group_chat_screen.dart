import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/models/user_profile.dart';
import 'tharavadu_group_access.dart';
import 'tharavadu_group_info_screen.dart';
import 'tharavadu_group_message_service.dart';
import 'tharavadu_group_moderation_service.dart';
import 'tharavadu_group_repository.dart';
import 'tharavadu_group_upload_service.dart';
import 'widgets/group_composer.dart';
import 'widgets/group_message_actions.dart';
import 'widgets/group_message_list.dart';
import 'widgets/group_notice.dart';

class TharavaduGroupChatScreen extends StatefulWidget {
  const TharavaduGroupChatScreen({super.key, required this.profile, required this.currentUser});
  final UserProfile profile;
  final UserProfile currentUser;
  @override
  State<TharavaduGroupChatScreen> createState() => _TharavaduGroupChatScreenState();
}

class _TharavaduGroupChatScreenState extends State<TharavaduGroupChatScreen> {
  late final String _name = TharavaduGroupAccess.nameOf(widget.profile);
  late final String _slug = TharavaduGroupAccess.slug(_name);
  late final String _uid = CanonicalIdentity.resolveEmailUid(email: widget.currentUser.email, fallbackUid: widget.currentUser.id, rawData: widget.currentUser.rawProfileData);
  late final TharavaduGroupRepository _repo = TharavaduGroupRepository(_slug);
  late final TharavaduGroupMessageService _messages = TharavaduGroupMessageService(_repo, widget.currentUser);
  late final TharavaduGroupModerationService _moderation = TharavaduGroupModerationService(_repo.group);
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = _repo.watchMessages();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _groupStream = _repo.watchGroup();
  Map<String, dynamic>? _reply;
  String? _error;
  String? _retryText;
  ({File file, String type, String name, int? duration})? _retryMedia;
  double? _progress;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareGroup());
  }

  Future<void> _prepareGroup() async {
    if (!TharavaduGroupAccess.canOpen(widget.currentUser, widget.profile)) return;
    await _repo.ensureGroup(_name, TharavaduGroupAccess.groupType(widget.profile), tharavaduId: widget.profile.tharavaduId);
    final raw = widget.currentUser.rawProfileData ?? const <String, dynamic>{};
    await _repo.ensureMember(_uid, {'uid': _uid, 'name': widget.currentUser.name, 'photo_url': widget.currentUser.photoUrl, 'tharavadu_name': _name, 'is_blocked': raw['is_blocked'] == true, 'visibility_mode': raw['visibility_mode']?.toString() ?? 'public'});
  }

  Future<void> _sendText(String text) async {
    setState(() { _sending = true; _error = null; _retryText = text; });
    try { await _messages.send(type: 'text', text: text, replyTo: _reply); if (mounted) setState(() => _reply = null); }
    catch (e) { if (mounted) setState(() => _error = e.toString()); rethrow; }
    finally { if (mounted) setState(() => _sending = false); }
  }

  Future<void> _sendMedia(File file, String type, String name, int? duration) async {
    _retryMedia = (file: file, type: type, name: name, duration: duration);
    final source = type == 'image' ? await TharavaduGroupUploadService.compressImage(file) : file;
    final id = _repo.messages.doc().id;
    try {
      final url = await TharavaduGroupUploadService.upload(slug: _slug, type: type, messageId: id, file: source, fileName: name, durationSec: duration, onProgress: (v) { if (mounted) setState(() => _progress = v); });
      await _messages.send(type: type, mediaUrl: url, fileName: name, durationSec: duration, fileSizeBytes: await source.length(), replyTo: _reply, messageId: id);
      if (mounted) setState(() { _progress = null; _reply = null; _error = null; _retryMedia = null; });
    } catch (e) { if (mounted) setState(() { _progress = null; _error = e.toString(); }); }
  }

  @override
  Widget build(BuildContext context) {
    if (!TharavaduGroupAccess.canOpen(widget.currentUser, widget.profile)) return const Scaffold(body: Center(child: Text('ഈ തറവാട് ഗ്രൂപ്പിൽ പ്രവേശിക്കാൻ അനുമതിയില്ല.', style: TextStyle(color: Color(0xFF172033)))));
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(stream: _groupStream, builder: (context, groupSnap) {
      final group = groupSnap.data?.data() ?? const <String, dynamic>{};
      final announce = group['announcement_only'] == true && !widget.currentUser.isAdmin;
      final muted = Set<String>.from(group['muted_uids'] ?? const []);
      final disabled = announce || muted.contains(_uid);
      return Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        appBar: AppBar(title: Text(_name, style: const TextStyle(color: Colors.white, fontSize: 17)), backgroundColor: const Color(0xFF12336B), actions: [IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TharavaduGroupInfoScreen(repo: _repo, user: widget.currentUser))), icon: const Icon(Icons.info_outline, color: Colors.white))]),
        body: Column(children: [
          if (announce) const GroupNotice('അറിയിപ്പ് മാത്രം: അഡ്മിൻമാർക്ക് മാത്രമേ സന്ദേശം അയയ്ക്കാനാകൂ.'),
          if (muted.contains(_uid)) const GroupNotice('നിങ്ങളുടെ സന്ദേശം അയയ്ക്കൽ താൽക്കാലികമായി നിർത്തിയിരിക്കുന്നു.'),
          if (_error != null) GroupNotice(_error!.replaceFirst('Bad state: ', ''), onRetry: _retryMedia != null ? () => _sendMedia(_retryMedia!.file, _retryMedia!.type, _retryMedia!.name, _retryMedia!.duration) : (_retryText == null ? null : () => _sendText(_retryText!))),
          if (_sending) const LinearProgressIndicator(),
          Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _stream, builder: (context, snap) => GroupMessageList(snapshot: snap, uid: _uid, onActions: (id, data) => GroupMessageActions.show(context, id: id, data: data, uid: _uid, admin: widget.currentUser.isAdmin, service: _moderation, onReply: (r) => setState(() => _reply = r))))),
          GroupComposer(onText: _sendText, onMedia: _sendMedia, replyTo: _reply, uploadProgress: _progress, disabled: disabled),
        ]),
      );
    });
  }
}
