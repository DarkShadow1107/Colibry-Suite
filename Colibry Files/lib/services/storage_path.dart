/// Display labels only. File operations always use the original absolute path.
final _internal = RegExp(
  r'^/(?:storage/(?:emulated/\d+|self/primary)|sdcard)(?=/|$)',
);
final _volume = RegExp(r'^/storage/[^/]+(?=/|$)');

String? storageRoot(String path) =>
    _internal.firstMatch(path)?[0] ?? _volume.firstMatch(path)?[0];

bool atStorageRoot(String path) =>
    storageRoot(path) == path.replaceFirst(RegExp(r'/+$'), '');

String storageLabel(String path) {
  final root = storageRoot(path);
  if (root == null) return path;
  final label = _internal.hasMatch(root)
      ? 'Internal storage'
      : root.split('/').last;
  return '$label${path.substring(root.length)}';
}

String storageMessage(String message) =>
    message.replaceAll(RegExp(r'/storage/emulated/\d+\b'), 'Internal storage');
