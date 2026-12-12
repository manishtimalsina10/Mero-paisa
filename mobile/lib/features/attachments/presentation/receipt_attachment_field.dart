import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../l10n/app_localizations.dart';

/// Optional receipt/screenshot attachment picker for a transaction. Shows a
/// thumbnail with replace/remove once an image is picked or already
/// attached, otherwise a single "Add receipt photo" action that offers
/// camera or gallery. Upload timing is owned by the parent screen (a new
/// transaction doesn't have an id to attach to until it's saved), so this
/// widget only ever hands back raw bytes -- it never calls the API itself.
class ReceiptAttachmentField extends StatelessWidget {
  final Uint8List? imageBytes;
  final bool isLoading;
  final void Function(Uint8List bytes, String filename, String mimeType) onPick;
  final VoidCallback onRemove;

  const ReceiptAttachmentField({
    super.key,
    required this.imageBytes,
    required this.isLoading,
    required this.onPick,
    required this.onRemove,
  });

  Future<void> _pickFrom(BuildContext context, ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final mimeType = switch (file.name.toLowerCase()) {
      final n when n.endsWith('.png') => 'image/png',
      final n when n.endsWith('.webp') => 'image/webp',
      _ => 'image/jpeg',
    };
    onPick(bytes, file.name, mimeType);
  }

  Future<void> _showSourcePicker(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.takePhoto),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickFrom(context, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chooseFromGallery),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickFrom(context, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (isLoading) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator());
    }

    if (imageBytes != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.receiptPhoto, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Image.memory(imageBytes!, height: 160, width: double.infinity, fit: BoxFit.cover),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Row(
                    children: [
                      _OverlayButton(icon: Icons.edit_outlined, onTap: () => _showSourcePicker(context)),
                      const SizedBox(width: 6),
                      _OverlayButton(icon: Icons.delete_outline, onTap: onRemove),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return OutlinedButton.icon(
      onPressed: () => _showSourcePicker(context),
      icon: const Icon(Icons.add_a_photo_outlined),
      label: Text(l10n.addReceiptPhoto),
    );
  }
}

class _OverlayButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _OverlayButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, size: 18, color: Colors.white)),
      ),
    );
  }
}
