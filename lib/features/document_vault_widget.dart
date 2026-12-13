import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

class DocumentVaultWidget extends StatefulWidget {
  final String userId;

  const DocumentVaultWidget({super.key, required this.userId});

  @override
  State<DocumentVaultWidget> createState() => _DocumentVaultWidgetState();
}

class _DocumentVaultWidgetState extends State<DocumentVaultWidget> {
  final Map<String, PlatformFile?> _selectedFiles = {
    "Groom's SSLC / Age Proof": null,
    "Bride's SSLC / Age Proof": null,
    "Groom's Identity Document": null,
    "Bride's Identity Document": null,
  };

  final Map<String, bool> _uploadingStatus = {};

  Future<void> _pickAndUploadFile(String documentType) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        allowMultiple: false,
        withData: kIsWeb,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.single;

        if (file.size > 5 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ഫയൽ സൈസ് 5MB-ൽ താഴെയായിരിക്കണം!'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
          return;
        }

        setState(() {
          _uploadingStatus[documentType] = true;
        });

        await _uploadToFirebase(file, documentType);

        setState(() {
          _selectedFiles[documentType] = file;
          _uploadingStatus[documentType] = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${file.name} ഫയർബേസിലേക്ക് സമർപ്പിച്ചു'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _uploadingStatus[documentType] = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ഫയൽ തെരഞ്ഞെടുക്കുന്നതിൽ തടസ്സം: $e')),
        );
      }
    }
  }

  Future<void> _uploadToFirebase(PlatformFile file, String docType) async {
    final safeDocName =
        docType.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_').toLowerCase();
    final fileExt = file.extension ?? 'jpg';

    final ref = FirebaseStorage.instance
        .ref()
        .child('verification_documents')
        .child(widget.userId)
        .child('${safeDocName}_${DateTime.now().millisecondsSinceEpoch}.$fileExt');

    if (kIsWeb) {
      if (file.bytes != null) {
        await ref.putData(file.bytes!);
      }
    } else {
      if (file.path != null) {
        final localFile = File(file.path!);
        await ref.putFile(localFile);
      }
    }
  }

  void _removeFile(String documentType) {
    setState(() {
      _selectedFiles[documentType] = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.brown.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: _selectedFiles.entries.map((entry) {
            final file = entry.value;
            final isUploaded = file != null;
            final isUploading = _uploadingStatus[entry.key] == true;

            return Padding(
              padding: const EdgeInsets.only(bottom: 14.0),
              child: Row(
                children: [
                  Icon(
                    isUploaded ? Icons.check_circle : Icons.upload_file,
                    color: isUploaded ? Colors.green : Colors.brown.shade300,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        if (isUploaded)
                          Text(
                            file.name,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        else
                          Text(
                            'JPG, PNG അല്ലെങ്കിൽ PDF (Max 5MB)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isUploading)
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  else if (isUploaded)
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                      onPressed: () => _removeFile(entry.key),
                    )
                  else
                    ElevatedButton(
                      onPressed: () => _pickAndUploadFile(entry.key),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade50,
                        foregroundColor: Colors.brown.shade900,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: Colors.brown.shade200),
                        ),
                      ),
                      child: const Text('Upload'),
                    ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
