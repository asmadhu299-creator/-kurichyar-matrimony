import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import 'admin_support_app_bar.dart';
import 'admin_support_composer.dart';
import 'admin_support_message_list.dart';
import 'admin_support_repository.dart';
import 'admin_support_upload_service.dart';

class AdminSupportChatScreen extends StatefulWidget {
  const AdminSupportChatScreen({super.key});
  @override
  State<AdminSupportChatScreen> createState() => _AdminSupportChatScreenState();
}

class _AdminSupportChatScreenState extends State<AdminSupportChatScreen> {
  late final String _uid;
  late final String _email;
  late final AdminSupportRepository _repo;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _messages;
  String _name = '';
  String? _errorKey;
  Future<void> Function()? _retry;
  double? _progress;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    _email = CanonicalIdentity.normalizeEmail(user?.email);
    _uid = CanonicalIdentity.resolveEmailUid(email: user?.email);
    _repo = AdminSupportRepository(_uid, _email);
    _messages = _repo.watchMessages();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || _uid.isEmpty) return _setError('supportNoAccount', _open);
      final name = await _repo.open(user, defaultName: AppStrings.byLang(activeAppLang(), 'member'));
      if (mounted) setState(() { _name = name; _ready = true; _errorKey = null; _retry = null; });
    } catch (_) { _setError('supportLoadFailed', _open); }
  }

  void _setError(String key, Future<void> Function() retry) {
    if (mounted) setState(() { _errorKey = key; _retry = retry; });
  }

  Future<void> _sendText(String text) async {
    try { await _repo.send(_name, text: text); if (mounted) setState(() => _errorKey = null); }
    catch (_) { _setError('supportSendFailed', () => _sendText(text)); rethrow; }
  }

  Future<void> _sendImage(File input) async {
    try {
      final file = await AdminSupportUploadService.compress(input);
      final id = _repo.messages.doc().id;
      if (mounted) setState(() => _progress = 0);
      final url = await AdminSupportUploadService.upload(
        uid: _uid, messageId: id, file: file,
        onProgress: (v) { if (mounted) setState(() => _progress = v); },
      );
      await _repo.send(_name, imageUrl: url, messageId: id);
      if (mounted) setState(() { _progress = null; _errorKey = null; });
    } catch (e) {
      if (!mounted) return;
      final tooLarge = e is StateError && e.message == 'supportImageTooLarge';
      setState(() { _progress = null; _errorKey = tooLarge ? 'supportImageTooLarge' : 'supportImageSendFailed'; _retry = () => _sendImage(input); });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF1F5F9),
    appBar: AdminSupportAppBar(thread: _repo.thread),
    body: Column(children: [
      if (_errorKey != null) Container(
        width: double.infinity, color: const Color(0xFFFEE2E2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Expanded(child: Text(AppStrings.of(context, _errorKey!), style: const TextStyle(color: Color(0xFF7F1D1D), fontSize: 12))),
          if (_retry != null) TextButton(onPressed: _retry, child: Text(AppStrings.of(context, 'retry'))),
        ]),
      ),
      Expanded(child: AdminSupportMessageList(stream: _messages, uid: _uid, onRetry: () => setState(() => _messages = _repo.watchMessages()))),
      AdminSupportComposer(enabled: _ready, progress: _progress, onSend: _sendText, onImage: _sendImage),
    ]),
  );
}
