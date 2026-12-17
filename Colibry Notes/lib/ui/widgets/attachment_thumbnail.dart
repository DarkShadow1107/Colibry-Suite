import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Decodes an attachment once per mounted thumbnail, rather than on each
/// editor rebuild. The image codec is constrained to the displayed size.
class AttachmentThumbnail extends StatefulWidget {
  const AttachmentThumbnail({super.key, required this.dataBase64});

  final String dataBase64;

  @override
  State<AttachmentThumbnail> createState() => _AttachmentThumbnailState();
}

class _AttachmentThumbnailState extends State<AttachmentThumbnail> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(AttachmentThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataBase64 != widget.dataBase64) _decode();
  }

  void _decode() {
    try {
      _bytes = base64Decode(widget.dataBase64);
    } on FormatException {
      _bytes = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return const Icon(Icons.broken_image_outlined);
    final target = (80 * MediaQuery.devicePixelRatioOf(context)).ceil();
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      cacheWidth: target,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    );
  }
}
