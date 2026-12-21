import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path/path.dart' as p;
import '../../services/storage_path.dart';

import '../../providers/file_provider.dart';

Future<void> showTransferDestination(
  BuildContext context,
  FileProvider provider, {
  required VoidCallback browseNetwork,
  bool alreadyBrowsingNetwork = false,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(provider.clipboardIsMove ? 'Move to…' : 'Copy to…'),
            subtitle: const Text('Choose where to put the selected items.'),
          ),
          ListTile(
            leading: const Icon(LucideIcons.folder),
            title: const Text('Choose a local folder'),
            onTap: () => Navigator.pop(context, 'local'),
          ),
          ListTile(
            leading: const Icon(LucideIcons.network),
            title: Text(
              alreadyBrowsingNetwork
                  ? 'Browse this FTP folder'
                  : 'Browse network storage',
            ),
            subtitle: const Text('Open a folder and tap Paste here.'),
            onTap: () => Navigator.pop(context, 'network'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'network') {
    browseNetwork();
    return;
  }
  try {
    final folder = await showDialog<String>(
      context: context,
      builder: (_) => _LocalFolderPicker(
        initial: provider.currentPath,
        moving: provider.clipboardIsMove,
      ),
    );
    if (!context.mounted || folder == null) return;
    final issue = await provider.pasteClipboard(localDestination: folder);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(storageMessage(issue ?? 'Transfer complete'))));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open the folder picker. You can browse and paste instead.',
          ),
        ),
      );
    }
  }
}

class _LocalFolderPicker extends StatefulWidget {
  final String initial;
  final bool moving;

  const _LocalFolderPicker({required this.initial, required this.moving});

  @override
  State<_LocalFolderPicker> createState() => _LocalFolderPickerState();
}

class _LocalFolderPickerState extends State<_LocalFolderPicker> {
  late String _path;
  late Future<List<Directory>> _folders;

  @override
  void initState() {
    super.initState();
    _path = widget.initial;
    _folders = _readFolders(_path);
  }

  Future<List<Directory>> _readFolders(String path) async {
    final folders = <Directory>[];
    await for (final entity in Directory(path).list(followLinks: false)) {
      if (entity is Directory) folders.add(entity);
    }
    return folders
      ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
  }

  void _open(String path) => setState(() {
    _path = path;
    _folders = _readFolders(path);
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Directory>>(
    future: _folders,
    builder: (context, folders) {
      final parent = p.dirname(_path);
      return AlertDialog(
        title: Text(widget.moving ? 'Move to folder' : 'Copy to folder'),
        content: SizedBox(
          width: 400,
          height: (MediaQuery.sizeOf(context).height * .45)
              .clamp(100, 280)
              .toDouble(),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Up one folder',
                    onPressed: parent == _path || atStorageRoot(_path) ? null : () => _open(parent),
                    icon: const Icon(LucideIcons.arrowUp),
                  ),
                  Expanded(
                    child: Text(
                      storageLabel(_path),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: switch (folders.connectionState) {
                  ConnectionState.done when folders.hasError => Center(
                    child: TextButton(
                      onPressed: () => _open(widget.initial),
                      child: const Text('Folder unavailable · Return to start'),
                    ),
                  ),
                  ConnectionState.done when folders.data!.isEmpty =>
                    const Center(child: Text('No subfolders')),
                  ConnectionState.done => ListView.builder(
                    itemCount: folders.data!.length,
                    itemBuilder: (_, index) {
                      final folder = folders.data![index];
                      return ListTile(
                        leading: const Icon(LucideIcons.folder),
                        title: Text(
                          p.basename(folder.path),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _open(folder.path),
                      );
                    },
                  ),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed:
                folders.connectionState == ConnectionState.done &&
                    !folders.hasError
                ? () => Navigator.pop(context, _path)
                : null,
            child: Text(widget.moving ? 'Move here' : 'Copy here'),
          ),
        ],
      );
    },
  );
}
