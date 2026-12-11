import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

void showQrShareSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String url,
  required bool darkMode,
}) {
  final bg = darkMode ? const Color(0xFF121212) : Colors.white;
  final border = darkMode ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
  final fg = darkMode ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
  final muted = darkMode ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        border: Border(top: BorderSide(color: border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'QR Kod ile Paylaş',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
              ),
              IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: Icon(Icons.close, size: 20, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: QrImageView(
              data: url,
              version: QrVersions.auto,
              size: 190,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
          ),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: url));
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Bağlantı kopyalandı'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Bağlantıyı Kopyala', style: TextStyle(color: Colors.white)),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
            ),
          ),
        ],
      ),
    ),
  );
}
