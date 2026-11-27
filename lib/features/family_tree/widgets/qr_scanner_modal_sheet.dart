import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// 📷 ക്യാമറ QR സ്കാനർ & ഡാറ്റ നൽകാനുള്ള മോഡൽ ഷീറ്റ്
class QrScannerModalSheet extends StatefulWidget {
  final void Function(String rawData) onDataScanned;

  const QrScannerModalSheet({super.key, required this.onDataScanned});

  @override
  State<QrScannerModalSheet> createState() => _QrScannerModalSheetState();
}

class _QrScannerModalSheetState extends State<QrScannerModalSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _rawInputController = TextEditingController();
  bool _hasScanned = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scannerController.dispose();
    _rawInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.qr_code_scanner, color: Color(0xFFD4AF37)),
              const SizedBox(width: 8),
              const Text(
                'ബന്ധുവിനെ സ്കാൻ ചെയ്യുക',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
              ),
              const Spacer(),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF0F1E36),
            indicatorColor: const Color(0xFFD4AF37),
            tabs: const [
              Tab(icon: Icon(Icons.camera_alt), text: 'ക്യാമറ സ്കാൻ'),
              Tab(icon: Icon(Icons.edit_note), text: 'ഡാറ്റ നൽകുക'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 250,
            child: TabBarView(
              controller: _tabController,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      MobileScanner(
                        controller: _scannerController,
                        onDetect: (capture) {
                          if (_hasScanned) return;
                          for (final barcode in capture.barcodes) {
                            if (barcode.rawValue != null && barcode.rawValue!.trim().isNotEmpty) {
                              _hasScanned = true;
                              widget.onDataScanned(barcode.rawValue!);
                              break;
                            }
                          }
                        },
                      ),
                      Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFD4AF37), width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    TextField(
                      controller: _rawInputController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF9F7F1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                        ),
                        hintText: 'സ്കാൻ കോഡ് അല്ലെങ്കിൽ JSON നൽകുക...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F1E36),
                        foregroundColor: const Color(0xFFF7D070),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                      icon: const Icon(Icons.search),
                      label: const Text('കണ്ടെത്തുക / ബന്ധിപ്പിക്കുക'),
                      onPressed: () {
                        final val = _rawInputController.text.trim();
                        if (val.isNotEmpty) {
                          widget.onDataScanned(val);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
