import 'package:flutter/material.dart';

class AdminSupportImageViewer extends StatelessWidget {
  const AdminSupportImageViewer({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5,
          child: Image.network(url, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Text('ചിത്രം തുറക്കാനായില്ല',
              style: TextStyle(color: Colors.white))),
        )),
      );
}
