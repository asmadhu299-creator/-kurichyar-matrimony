import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Section 9: New Tharavadu / Correction Request form (പുതിയ തറവാട് / തിരുത്തൽ അഭ്യർത്ഥന).
class SamudayamTharavaduRequestSection extends StatefulWidget {
  const SamudayamTharavaduRequestSection({super.key});

  @override
  State<SamudayamTharavaduRequestSection> createState() => _SamudayamTharavaduRequestSectionState();
}

class _SamudayamTharavaduRequestSectionState extends State<SamudayamTharavaduRequestSection> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String _groupType = 'PANTHI';
  bool _isSubmitting = false;

  @override
  void dispose() { _nameCtrl.dispose(); _phoneCtrl.dispose(); super.dispose(); }

  Future<void> _submitRequest() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('തറവാട്ടുപേര് നൽകുക')));
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance.collection('tharavadu_add_requests').add({
          'tharavadu_name': name,
          'group': _groupType,
          'phone': _phoneCtrl.text.trim(),
          'status': 'PENDING',
          'created_at': FieldValue.serverTimestamp(),
        });
      }
      if (mounted) {
        _nameCtrl.clear(); _phoneCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('അപേക്ഷ അഡ്മിൻ പരിശോധനയ്ക്കായി നൽകി! ✅'), backgroundColor: Color(0xFF166534)),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('പിശക്: $e'), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFF4338CA).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.add_business_rounded, color: Color(0xFF4338CA), size: 22)),
              const SizedBox(width: 10),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('9. പുതിയ തറവാട് / തിരുത്തൽ അഭ്യർത്ഥന', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                Text('അഡ്മിൻ അനുമതിക്കായി പുതിയ തറവാട് വിവരങ്ങൾ അയയ്ക്കൂ', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              ])),
            ],
          ),
          const SizedBox(height: 12),
          TextField(controller: _nameCtrl, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)), decoration: const InputDecoration(labelText: 'തറവാട്ടുപേര് (ഉദാ: പൂച്ചേരി ചായമിൽ)', isDense: true, border: OutlineInputBorder())),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)), decoration: const InputDecoration(labelText: 'ബന്ധപ്പെടേണ്ട ഫോൺ നമ്പർ', isDense: true, border: OutlineInputBorder()))),
              const SizedBox(width: 10),
              DropdownButton<String>(
                value: _groupType,
                items: const [DropdownMenuItem(value: 'PANTHI', child: Text('പന്തി')), DropdownMenuItem(value: 'BANDHU', child: Text('ബന്ധു'))],
                onChanged: (v) => setState(() => _groupType = v ?? 'PANTHI'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4338CA), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
              onPressed: _isSubmitting ? null : _submitRequest,
              icon: _isSubmitting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 18),
              label: const Text('അഭ്യർത്ഥന സമർപ്പിക്കുക (Submit Request)'),
            ),
          ),
        ],
      ),
    );
  }
}
