import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../../services/storage_path.dart';
import 'package:provider/provider.dart';

import '../../models/network_location.dart';
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/file_service.dart';
import '../../services/network_ftp_session.dart';
import '../../services/network_location_store.dart';
import '../../services/network_transfer.dart';
import '../../services/temp_files.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../widgets/animated_gradient_bg.dart';
import '../widgets/transfer_destination.dart';

void openNetworkStorage(BuildContext context) {
  final theme = context.read<ThemeSettings>().currentTheme;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AnimatedGradientBg(
        theme: theme,
        child: const NetworkLocationsScreen(),
      ),
    ),
  );
}

class NetworkLocationsScreen extends StatefulWidget {
  const NetworkLocationsScreen({super.key});

  @override
  State<NetworkLocationsScreen> createState() => _NetworkLocationsScreenState();
}

class _NetworkLocationsScreenState extends State<NetworkLocationsScreen> {
  final NetworkLocationStore _store = NetworkLocationStore();
  List<NetworkLocation> _locations = const [];
  NetworkFtpSession? _session;
  NetworkLocation? _activeLocation;
  String? _connectionPassword;
  List<RemoteFileEntry> _entries = const [];
  final Set<String> _selectedEntries = {};
  String _remotePath = '';
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _transferLabel;
  double? _transferProgress;
  bool _transferCancelled = false;
  DateTime _lastProgressPaint = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  @override
  void dispose() {
    _session?.abort();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    try {
      final locations = await _store.loadLocations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load saved network locations: $error';
      });
    }
  }

  Future<void> _saveLocation(NetworkLocation location) async {
    final next = [
      ..._locations.where((item) => item.id != location.id),
      location,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    await _store.saveLocations(next);
    if (!mounted) return;
    setState(() => _locations = next);
  }

  Future<void> _forgetLocation(NetworkLocation location) async {
    final next = _locations.where((item) => item.id != location.id).toList();
    await _store.saveLocations(next);
    await _store.deletePassword(location.id);
    if (!mounted) return;
    setState(() {
      _locations = next;
      if (_activeLocation?.id == location.id) {
        _activeLocation = null;
        _entries = const [];
        _selectedEntries.clear();
        _remotePath = '';
        final session = _session;
        _session = null;
        unawaited(session?.close());
      }
    });
  }

  Future<void> _showConnectDialog({NetworkLocation? existing}) async {
    final savedPassword = existing == null
        ? null
        : await _store.readPassword(existing.id);
    if (!mounted) return;

    final nameController = TextEditingController(text: existing?.name ?? '');
    final hostController = TextEditingController(text: existing?.host ?? '');
    final portController = TextEditingController(
      text: '${existing?.port ?? 21}',
    );
    final usernameController = TextEditingController(
      text: existing?.username ?? 'anonymous',
    );
    final passwordController = TextEditingController(text: savedPassword ?? '');
    final directoryController = TextEditingController(
      text: existing?.startDirectory ?? '',
    );
    final urlController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var protocol = existing?.protocol ?? NetworkProtocol.ftps;
    var rememberPassword = savedPassword != null;
    String? urlError;

    bool applyUrl(StateSetter update) {
      try {
        final parsed = parseNetworkUrl(urlController.text);
        final location = parsed.location;
        update(() {
          nameController.text = location.name;
          hostController.text = location.host;
          portController.text = '${location.port}';
          usernameController.text = location.username;
          passwordController.text = parsed.password ?? '';
          directoryController.text = location.startDirectory;
          protocol = location.protocol;
          urlError = null;
          urlController.clear();
        });
        return true;
      } on FormatException catch (error) {
        update(() => urlError = error.message);
        return false;
      }
    }

    final draft = await showDialog<_NetworkLocationDraft>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF171329),
          title: Text(
            existing == null ? 'Add network location' : 'Connect to server',
            style: GlassTextStyles.titleSmall,
          ),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (existing == null) ...[
                      TextField(
                        controller: urlController,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'FTP or FTPS URL',
                          hintText: 'ftps://server.example/folder',
                          errorText: urlError,
                          suffixIcon: IconButton(
                            tooltip: 'Use server URL',
                            icon: const Icon(LucideIcons.arrowDown),
                            onPressed: () => applyUrl(setDialogState),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    _input(nameController, 'Location name', required: true),
                    const SizedBox(height: 10),
                    _input(
                      hostController,
                      'Server (hostname or IP)',
                      required: true,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<NetworkProtocol>(
                            key: ValueKey(protocol),
                            initialValue: protocol,
                            decoration: const InputDecoration(
                              labelText: 'Protocol',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: NetworkProtocol.ftps,
                                child: Text('FTPS · explicit TLS'),
                              ),
                              DropdownMenuItem(
                                value: NetworkProtocol.ftp,
                                child: Text('FTP · unencrypted'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setDialogState(() {
                                protocol = value;
                                if (portController.text == '21' ||
                                    portController.text == '990') {
                                  // Both modes use the standard control port;
                                  // FTPS here means explicit AUTH TLS.
                                  portController.text = '21';
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _input(
                            portController,
                            'Port',
                            required: true,
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              final port = int.tryParse(value ?? '');
                              return port != null && port > 0 && port <= 65535
                                  ? null
                                  : 'Invalid port';
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _input(usernameController, 'Username', required: true),
                    const SizedBox(height: 10),
                    _input(
                      passwordController,
                      'Password (leave blank for anonymous)',
                      obscureText: true,
                      required: false,
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: rememberPassword,
                      onChanged: (value) => setDialogState(
                        () => rememberPassword = value ?? false,
                      ),
                      title: const Text('Remember password securely'),
                      subtitle: const Text('Stored with Android Keystore.'),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 10),
                    _input(
                      directoryController,
                      'Starting folder (optional)',
                      required: false,
                    ),
                    if (protocol == NetworkProtocol.ftp) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'FTP does not encrypt your password or files. Use only on a trusted network; FTPS is recommended.',
                        style: TextStyle(
                          color: Color(0xFFFFB4A9),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (urlController.text.trim().isNotEmpty &&
                    !applyUrl(setDialogState)) {
                  return;
                }
                if (!(formKey.currentState?.validate() ?? false)) return;
                final host = hostController.text.trim();
                if (!NetworkLocation(
                  id: existing?.id ?? 'draft',
                  name: nameController.text.trim(),
                  host: host,
                  port: int.parse(portController.text.trim()),
                  username: usernameController.text.trim(),
                  protocol: protocol,
                  startDirectory: directoryController.text.trim(),
                ).isValid) {
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  _NetworkLocationDraft(
                    location: NetworkLocation(
                      id:
                          existing?.id ??
                          DateTime.now().microsecondsSinceEpoch.toString(),
                      name: nameController.text.trim(),
                      host: host,
                      port: int.parse(portController.text.trim()),
                      username: usernameController.text.trim(),
                      protocol: protocol,
                      startDirectory: directoryController.text.trim(),
                    ),
                    password: passwordController.text,
                    rememberPassword: rememberPassword,
                  ),
                );
              },
              icon: const Icon(LucideIcons.wifi, size: 16),
              label: const Text('Connect'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    hostController.dispose();
    portController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    directoryController.dispose();
    urlController.dispose();
    if (draft == null || !mounted) return;
    await _saveLocation(draft.location);
    await _store.writePassword(
      draft.location.id,
      draft.rememberPassword ? draft.password : '',
    );
    await _connect(draft.location, draft.password);
  }

  Future<void> _pasteHere() async {
    final session = _session;
    final location = _activeLocation;
    final provider = context.read<FileProvider>();
    if (_busy ||
        session == null ||
        location == null ||
        provider.clipboardBusy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final issue = await provider.pasteClipboard(
        remoteDestination: session,
        destinationLocation: location,
        remotePath: _remotePath,
      );
      if (!mounted) return;
      _showMessage(issue ?? 'Transfer complete');
      await _reloadAfterAction(session);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _queueEntry(RemoteFileEntry entry, {required bool move}) {
    _queueEntries([entry], move: move);
  }

  void _queueEntries(List<RemoteFileEntry> entries, {required bool move}) {
    final location = _activeLocation;
    final password = _connectionPassword;
    final provider = context.read<FileProvider>();
    if (location == null ||
        password == null ||
        _busy ||
        provider.clipboardBusy) {
      return;
    }
    if (entries.isEmpty) return;
    provider.queueRemoteItems(
      entries.map(
        (entry) => RemoteTransferItem(location, _remotePath, entry, password),
      ),
      move: move,
    );
    setState(() => _selectedEntries.clear());
    if (move) {
      unawaited(
        showTransferDestination(
          context,
          provider,
          browseNetwork: () {},
          alreadyBrowsingNetwork: true,
        ),
      );
    } else {
      _showMessage('Copied. Open a destination folder and tap Paste here.');
    }
  }

  Future<void> _connect(
    NetworkLocation location,
    String password, {
    String? resumeAt,
  }) async {
    if (_busy) return;
    final previous = _session;
    NetworkFtpSession? openedSession;
    setState(() {
      _busy = true;
      _loading = true;
      _error = null;
      _session = null;
      _activeLocation = resumeAt == null ? null : location;
      _connectionPassword = password;
      _entries = const [];
      _selectedEntries.clear();
    });
    await previous?.close();
    try {
      openedSession = await NetworkFtpSession.connect(
        location,
        password,
        resumeAt: resumeAt,
      );
      final entries = await openedSession.listDirectory();
      final path = await openedSession.currentDirectory();
      if (!mounted) return;
      setState(() {
        _session = openedSession;
        _activeLocation = location;
        _entries = entries;
        _remotePath = path;
        _error = null;
      });
      openedSession = null;
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      await openedSession?.close();
      if (mounted) {
        setState(() {
          _busy = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _refreshDirectory() async {
    final session = _session;
    if (_busy) return;
    if (session == null) {
      final profile = _activeLocation;
      final password = _connectionPassword;
      if (profile != null && password != null) {
        await _connect(profile, password, resumeAt: _remotePath);
      }
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _reloadAfterAction(session);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reloadAfterAction(NetworkFtpSession session) async {
    final entries = await session.listDirectory();
    final path = await session.currentDirectory();
    if (mounted) {
      setState(() {
        _entries = entries;
        _selectedEntries.retainAll(entries.map((entry) => entry.name).toSet());
        _remotePath = path;
      });
    }
  }

  Future<void> _enterDirectory(RemoteFileEntry entry) async {
    final session = _session;
    if (session == null || _busy || !entry.isDirectory) return;
    setState(() {
      _busy = true;
      _error = null;
      _selectedEntries.clear();
    });
    try {
      await session.enterDirectory(entry.name);
      final entries = await session.listDirectory();
      final path = await session.currentDirectory();
      if (mounted) {
        setState(() {
          _entries = entries;
          _remotePath = path;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _goToParent() async {
    final session = _session;
    if (session == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _selectedEntries.clear();
    });
    try {
      await session.goToParent();
      final entries = await session.listDirectory();
      final path = await session.currentDirectory();
      if (mounted) {
        setState(() {
          _entries = entries;
          _remotePath = path;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(RemoteFileEntry entry) async {
    final session = _session;
    if (session == null || _busy || entry.isDirectory) return;
    setState(() {
      _busy = true;
      _transferLabel = 'Downloading ${entry.name}';
      _transferProgress = 0;
      _transferCancelled = false;
      _error = null;
    });
    File? partial;
    try {
      final root = p.join(
        await FileService.getInternalStoragePath(),
        'Download',
        'Colibry Files',
      );
      await Directory(root).create(recursive: true);
      final staging = await Directory(root).createTemp('.colibry-part-');
      partial = File(p.join(staging.path, 'download'));
      final success = await session.download(
        entry.name,
        partial,
        onProgress: _onTransferProgress,
      );
      if (!success) throw const FileSystemException('The download failed.');
      if (_transferCancelled || !mounted) return;
      final destination = await _reserveDownloadPath(root, entry.name);
      try {
        if (_transferCancelled || !mounted) {
          await destination.delete();
          return;
        }
        await partial.rename(destination.path);
      } catch (_) {
        await destination.delete();
        rethrow;
      }
      await FileService.invalidateDirectoryCache(root);
      if (mounted) {
        final files = context.read<FileProvider>();
        files.invalidateCache(root);
        if (files.currentPath == root) await files.refresh();
      }
      _showMessage(
        'Saved to Download/Colibry Files/${p.basename(destination.path)}',
      );
    } catch (error) {
      _handleTransferFailure(session, error);
    } finally {
      if (partial != null) {
        try {
          await partial.parent.delete(recursive: true);
        } catch (_) {
          // Preserve the primary transfer error; a stale .part file is safe.
        }
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _transferLabel = null;
          _transferProgress = null;
        });
      }
    }
  }

  /// Downloads a remote file into the app cache and opens it, or hands an
  /// installer to Android. Nothing is left in the user's visible storage:
  /// installs delete the APK after Android copies it into its session, and
  /// opened files are purged from the cache on the next launch.
  Future<void> _open(RemoteFileEntry entry) async {
    final session = _session;
    if (session == null || _busy || entry.isDirectory) return;
    final localName = p.basename(entry.name);
    if (localName.isEmpty || localName == '.' || localName == '..') {
      _showMessage('This file has an unusable name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _transferLabel = 'Preparing ${entry.name}';
      _transferProgress = 0;
      _transferCancelled = false;
    });
    Directory? staging;
    try {
      staging = await TempFiles.staging();
      final file = File(p.join(staging.path, localName));
      final success = await session.download(
        entry.name,
        file,
        onProgress: _onTransferProgress,
      );
      if (!success) throw const FileSystemException('The download failed.');
      if (_transferCancelled || !mounted) return;

      if (FileService.isInstallerName(entry.name) && Platform.isAndroid) {
        final allowed = await FileService.canRequestPackageInstalls();
        if (!allowed) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Allow "Install unknown apps" for Files to install this APK.',
                ),
                action: SnackBarAction(
                  label: 'Settings',
                  onPressed: FileService.openInstallSettings,
                ),
              ),
            );
          return;
        }
        final started = await FileService.installApkTemporarily(file.path);
        if (!started) {
          throw const FileSystemException(
            'Android could not start the installer.',
          );
        }
        _showMessage('Installing ${entry.name}…');
      } else {
        final result = await OpenFile.open(file.path);
        if (result.type != ResultType.done) {
          throw FileSystemException(
            result.message.isNotEmpty
                ? result.message
                : 'No app can open this file.',
          );
        }
        // A viewer may still be reading it after this returns; keep the
        // staging folder until the startup purge.
        staging = null;
      }
    } catch (error) {
      if (!mounted) return;
      final message = _friendlyError(error);
      setState(() => _error = message);
      _showMessage(message);
    } finally {
      await TempFiles.cleanup(staging);
      if (mounted) {
        setState(() {
          _busy = false;
          _transferLabel = null;
          _transferProgress = null;
        });
      }
    }
  }

  Future<File> _reserveDownloadPath(String directory, String name) async {    final extension = p.extension(name);
    final stem = name.substring(0, name.length - extension.length);
    for (var index = 0; index < 10000; index++) {
      final candidate = File(
        p.join(directory, index == 0 ? name : '$stem ($index)$extension'),
      );
      try {
        return await candidate.create(exclusive: true);
      } on FileSystemException {
        if (await FileSystemEntity.type(candidate.path, followLinks: false) ==
            FileSystemEntityType.notFound) {
          rethrow;
        }
      }
    }
    throw const FileSystemException(
      'Could not choose a safe download filename.',
    );
  }

  void _onTransferProgress(double percent, int transferred, int total) {
    if (!mounted || _transferCancelled) return;
    final now = DateTime.now();
    if (percent < 100 &&
        now.difference(_lastProgressPaint).inMilliseconds < 120) {
      return;
    }
    _lastProgressPaint = now;
    setState(() => _transferProgress = (percent / 100).clamp(0.0, 1.0));
  }

  Future<void> _upload() async {
    final session = _session;
    if (session == null || _busy) return;
    final picked = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (!mounted ||
        picked == null ||
        picked.files.isEmpty ||
        _busy ||
        _session != session) {
      return;
    }
    final path = picked.files.single.path;
    if (path == null) {
      _showMessage('The selected file is not available to upload.');
      return;
    }
    final fileName = p.basename(path);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF171329),
        title: const Text('Upload file?'),
        content: Text(
          'Upload "$fileName" to $_remotePath? FTP servers may replace an existing file with the same name.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Upload'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy || _session != session) return;
    final file = File(path);
    setState(() {
      _busy = true;
      _transferLabel = 'Uploading $fileName';
      _transferProgress = 0;
      _transferCancelled = false;
      _error = null;
    });
    try {
      if (!await session.upload(file, onProgress: _onTransferProgress)) {
        throw const FileSystemException('The upload failed.');
      }
      if (!_transferCancelled && _session == session) {
        _showMessage('Uploaded $fileName');
        await _reloadAfterAction(session);
      }
    } catch (error) {
      _handleTransferFailure(session, error);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _transferLabel = null;
          _transferProgress = null;
        });
      }
    }
  }

  void _handleTransferFailure(NetworkFtpSession session, Object error) {
    if (!mounted || _session != session) return;
    session.abort();
    setState(() {
      _session = null;
      _entries = const [];
      _selectedEntries.clear();
      _error = '${_friendlyError(error)} Reconnect to try again.';
    });
  }

  void _cancelTransfer() {
    if (_session == null || _transferLabel == null) return;
    _session?.abort();
    setState(() {
      _session = null;
      _entries = const [];
      _transferCancelled = true;
      _error = 'Transfer cancelled. Reconnect to continue.';
    });
  }

  Future<void> _createFolder() async {
    final session = _session;
    if (session == null || _busy) return;
    final name = await _askForName('New remote folder', 'Folder name');
    if (name == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await session.makeDirectory(name)) {
        throw const FileSystemException('Could not create the remote folder.');
      }
      await _reloadAfterAction(session);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askForName(
    String title,
    String hint, {
    String initial = '',
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF171329),
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = result?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed == '.' ||
        trimmed == '..' ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains('\u0000') ||
        trimmed.contains('\r') ||
        trimmed.contains('\n')) {
      _showMessage('Use a single safe file or folder name.');
      return null;
    }
    return trimmed;
  }

  Future<void> _rename(RemoteFileEntry entry) async {
    final session = _session;
    if (session == null || _busy) return;
    final name = await _askForName(
      'Rename ${entry.isDirectory ? 'folder' : 'file'}',
      'New name',
      initial: entry.name,
    );
    if (name == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await session.rename(entry.name, name)) {
        throw const FileSystemException('Could not rename this remote item.');
      }
      await _reloadAfterAction(session);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(RemoteFileEntry entry) async {
    final session = _session;
    if (session == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF171329),
        title: Text('Delete ${entry.isDirectory ? 'empty folder' : 'file'}?'),
        content: Text(
          entry.isDirectory
              ? 'Only empty remote folders can be deleted. “${entry.name}” will not be recursively erased.'
              : 'This permanently deletes “${entry.name}” from the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final deleted = entry.isDirectory
          ? await session.deleteEmptyDirectory(entry.name)
          : await session.deleteFile(entry.name);
      if (!deleted) {
        throw FileSystemException(
          entry.isDirectory
              ? 'Folder is not empty or cannot be deleted.'
              : 'Could not delete this remote file.',
          entry.name,
        );
      }
      await _reloadAfterAction(session);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSelected(List<RemoteFileEntry> entries) async {
    final session = _session;
    if (session == null || _busy || entries.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF171329),
        title: Text('Delete ${entries.length} remote items?'),
        content: const Text(
          'Files are permanently deleted. Only empty folders can be deleted; '
          'folders are never recursively erased.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _session != session || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failed = <String>{};
    try {
      for (final entry in entries) {
        try {
          final deleted = entry.isDirectory
              ? await session.deleteEmptyDirectory(entry.name)
              : await session.deleteFile(entry.name);
          if (!deleted) failed.add(entry.name);
        } catch (_) {
          failed.add(entry.name);
        }
      }
      if (!mounted) return;
      setState(() {
        _selectedEntries
          ..clear()
          ..addAll(failed);
      });
      await _reloadAfterAction(session);
      if (mounted && failed.isNotEmpty) {
        setState(
          () => _error =
              '${failed.length} item(s) could not be deleted. Folders must be empty.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final session = _session;
    setState(() {
      _session = null;
      _activeLocation = null;
      _connectionPassword = null;
      _entries = const [];
      _selectedEntries.clear();
      _remotePath = '';
      _error = null;
    });
    await session?.close();
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    if (message.contains('SocketException')) {
      return 'Could not reach the server. Check the address, port, network, and firewall.';
    }
    if (message.contains('HandshakeException') ||
        message.contains('CERTIFICATE_VERIFY_FAILED')) {
      return 'The FTPS certificate could not be verified. Check the server certificate and device date.';
    }
    return message.length > 220 ? '${message.substring(0, 217)}…' : message;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(storageMessage(message))));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final active = _activeLocation;
    return PopScope(
      canPop: active == null && _selectedEntries.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        if (_selectedEntries.isNotEmpty) {
          setState(() => _selectedEntries.clear());
        } else if (_remotePath.isNotEmpty && _remotePath != '/') {
          _goToParent();
        } else {
          _disconnect();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            tooltip: active == null ? 'Back' : 'Disconnect',
            onPressed: active == null
                ? () => Navigator.maybePop(context)
                : (_busy ? null : _disconnect),
            icon: Icon(
              active == null ? LucideIcons.arrowLeft : LucideIcons.plugZap,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                active?.name ?? 'Network locations',
                style: GlassTextStyles.titleSmall,
              ),
              if (active != null)
                Text(
                  '${active.isSecure ? 'FTPS' : 'FTP · unencrypted'} · ${active.host}',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: active.isSecure
                        ? theme.secondary
                        : const Color(0xFFFFB4A9),
                  ),
                ),
            ],
          ),
          actions: active == null
              ? [
                  IconButton(
                    tooltip: 'Add server',
                    onPressed: _loading ? null : () => _showConnectDialog(),
                    icon: const Icon(LucideIcons.plus),
                  ),
                ]
              : [
                  IconButton(
                    tooltip: 'Upload file',
                    onPressed: _busy || _session == null ? null : _upload,
                    icon: const Icon(LucideIcons.upload),
                  ),
                  PopupMenuButton<String>(
                    enabled: !_busy,
                    onSelected: (value) {
                      if (value == 'folder') _createFolder();
                      if (value == 'refresh') _refreshDirectory();
                      if (value == 'disconnect') _disconnect();
                      if (value == 'edit') _showConnectDialog(existing: active);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'folder', child: Text('New folder')),
                      PopupMenuItem(value: 'refresh', child: Text('Refresh')),
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Connection settings'),
                      ),
                      PopupMenuItem(
                        value: 'disconnect',
                        child: Text('Disconnect'),
                      ),
                    ],
                  ),
                ],
        ),
        body: SafeArea(
          top: false,
          child: _loading && active == null
              ? const Center(child: CircularProgressIndicator())
              : active == null
              ? _buildLocations(theme)
              : _buildRemoteBrowser(theme),
        ),
      ),
    );
  }

  Widget _buildLocations(ZenithThemeColors theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _infoPanel(
          icon: LucideIcons.network,
          title: 'Browse files on your network',
          message:
              'Connect to FTP or encrypted explicit FTPS servers. Files and folders can be browsed, uploaded, downloaded, renamed, and deleted.',
          theme: theme,
        ),
        const SizedBox(height: 12),
        _infoPanel(
          icon: LucideIcons.shieldAlert,
          title: 'Prefer FTPS',
          message:
              'Standard FTP sends credentials and file contents without encryption. Saved passwords are protected with Android Keystore; use FTPS on networks you do not fully trust.',
          theme: theme,
          warning: true,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'SAVED SERVERS',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _showConnectDialog(),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add'),
            ),
          ],
        ),
        if (_error != null) _errorCard(theme),
        if (_locations.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Column(
              children: [
                Icon(
                  LucideIcons.folderClosed,
                  size: 44,
                  color: theme.secondary,
                ),
                const SizedBox(height: 12),
                Text('No saved servers yet', style: GlassTextStyles.bodyMedium),
                const SizedBox(height: 6),
                Text(
                  'Add an FTP or FTPS connection to get started.',
                  textAlign: TextAlign.center,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted,
                  ),
                ),
              ],
            ),
          )
        else
          ..._locations.map((location) => _locationCard(location, theme)),
      ],
    );
  }

  Widget _locationCard(NetworkLocation location, ZenithThemeColors theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: ListTile(
        onTap: _busy
            ? null
            : () async {
                final saved = await _store.readPassword(location.id);
                if (!mounted) return;
                if (saved == null) {
                  await _showConnectDialog(existing: location);
                } else {
                  await _connect(location, saved);
                }
              },
        leading: CircleAvatar(
          backgroundColor: location.isSecure
              ? theme.primary.withValues(alpha: 0.2)
              : const Color(0x33FF8A65),
          child: Icon(
            location.isSecure ? LucideIcons.shieldCheck : LucideIcons.globe,
            color: location.isSecure
                ? theme.secondary
                : const Color(0xFFFFB4A9),
            size: 19,
          ),
        ),
        title: Text(
          location.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${location.protocol.name.toUpperCase()} · ${location.host}:${location.port}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') _showConnectDialog(existing: location);
            if (value == 'forget') _forgetLocation(location);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit / connect')),
            PopupMenuItem(value: 'forget', child: Text('Forget server')),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteBrowser(ZenithThemeColors theme) {
    final pathText = _remotePath.isEmpty ? '/' : _remotePath;
    final clipboard = context.watch<FileProvider>();
    final selected = _entries
        .where((entry) => _selectedEntries.contains(entry.name))
        .toList();
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GlassColors.glassBorder),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Parent folder',
                visualDensity: VisualDensity.compact,
                onPressed: _busy || pathText == '/' ? null : _goToParent,
                icon: const Icon(LucideIcons.arrowUp, size: 18),
              ),
              Expanded(
                child: Text(
                  pathText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassTextStyles.bodySmall,
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                visualDensity: VisualDensity.compact,
                onPressed: _busy ? null : _refreshDirectory,
                icon: const Icon(LucideIcons.refreshCw, size: 17),
              ),
            ],
          ),
        ),
        if (_entries.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _selectedEntries
                            ..clear()
                            ..addAll(_entries.map((entry) => entry.name));
                        }),
                  icon: const Icon(LucideIcons.checkSquare),
                  label: const Text('Select all'),
                ),
                if (selected.isNotEmpty) ...[
                  Text('${selected.length} selected'),
                  TextButton.icon(
                    onPressed: _busy || clipboard.clipboardBusy
                        ? null
                        : () => _queueEntries(selected, move: false),
                    icon: const Icon(LucideIcons.copy),
                    label: const Text('Copy'),
                  ),
                  TextButton.icon(
                    onPressed: _busy || clipboard.clipboardBusy
                        ? null
                        : () => _queueEntries(selected, move: true),
                    icon: const Icon(LucideIcons.folderInput),
                    label: const Text('Move to…'),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : () => _deleteSelected(selected),
                    icon: const Icon(LucideIcons.trash2),
                    label: const Text('Delete'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _selectedEntries.clear()),
                    child: const Text('Cancel'),
                  ),
                ],
              ],
            ),
          ),
        if (clipboard.hasClipboard)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: _busy || clipboard.clipboardBusy || _session == null
                    ? null
                    : _pasteHere,
                icon: const Icon(LucideIcons.clipboardPaste),
                label: Text('Paste here (${clipboard.clipboardCount})'),
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _errorCard(theme),
          ),
        if (_transferLabel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _transferLabel!,
                        style: GlassTextStyles.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _transferCancelled ? null : _cancelTransfer,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _transferProgress,
                  color: theme.secondary,
                  backgroundColor: GlassColors.glassWhite,
                ),
              ],
            ),
          ),
        if (_busy && _transferLabel == null)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _entries.isEmpty && !_busy
              ? Center(
                  child: Text(
                    'This folder is empty',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textMuted,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _entries.length,
                  itemBuilder: (context, index) {
                    final entry = _entries[index];
                    return ListTile(
                      enabled: !_busy,
                      onTap: _selectedEntries.isNotEmpty
                          ? () => setState(() {
                              if (!_selectedEntries.remove(entry.name)) {
                                _selectedEntries.add(entry.name);
                              }
                            })
                          : entry.isDirectory
                          ? () => _enterDirectory(entry)
                          : () => _open(entry),
                      onLongPress: _busy
                          ? null
                          : () => setState(
                              () => _selectedEntries.add(entry.name),
                            ),
                      leading: Icon(
                        _selectedEntries.contains(entry.name)
                            ? LucideIcons.checkSquare
                            : entry.isDirectory
                            ? LucideIcons.folder
                            : LucideIcons.file,
                        color: entry.isDirectory
                            ? const Color(0xFFFFCC00)
                            : theme.secondary,
                      ),
                      title: Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: entry.isDirectory
                          ? const Text('Folder')
                          : Text(_formatSize(entry.size)),
                      trailing: _selectedEntries.isNotEmpty
                          ? Checkbox(
                              value: _selectedEntries.contains(entry.name),
                              onChanged: _busy
                                  ? null
                                  : (_) => setState(() {
                                      if (!_selectedEntries.remove(
                                        entry.name,
                                      )) {
                                        _selectedEntries.add(entry.name);
                                      }
                                    }),
                            )
                          : PopupMenuButton<String>(
                              enabled: !_busy,
                              onSelected: (value) {
                                if (value == 'open') _open(entry);
                                if (value == 'download') _download(entry);
                                if (value == 'copy') {
                                  _queueEntry(entry, move: false);
                                }
                                if (value == 'move') {
                                  _queueEntry(entry, move: true);
                                }
                                if (value == 'rename') _rename(entry);
                                if (value == 'delete') _delete(entry);
                              },
                              itemBuilder: (_) => [
                                if (!entry.isDirectory)
                                  const PopupMenuItem(
                                    value: 'open',
                                    child: Text('Open'),
                                  ),
                                const PopupMenuItem(
                                  value: 'copy',
                                  child: Text('Copy'),
                                ),
                                const PopupMenuItem(
                                  value: 'move',
                                  child: Text('Move to…'),
                                ),
                                if (!entry.isDirectory)
                                  const PopupMenuItem(
                                    value: 'download',
                                    child: Text('Download'),
                                  ),
                                const PopupMenuItem(
                                  value: 'rename',
                                  child: Text('Rename'),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                    );
                  },
                ),
        ),
        if (!_activeLocation!.isSecure)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Unencrypted FTP connection',
              style: GlassTextStyles.labelSmall.copyWith(
                color: const Color(0xFFFFB4A9),
              ),
            ),
          ),
      ],
    );
  }

  Widget _infoPanel({
    required IconData icon,
    required String title,
    required String message,
    required ZenithThemeColors theme,
    bool warning = false,
  }) {
    final color = warning ? const Color(0xFFFFB4A9) : theme.secondary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warning ? const Color(0x22FF8A65) : GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: warning ? const Color(0x55FF8A65) : GlassColors.glassBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(ZenithThemeColors theme) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0x22FF4F7B),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0x55FF4F7B)),
    ),
    child: Text(
      storageMessage(_error!),
      style: GlassTextStyles.bodySmall.copyWith(color: Colors.white),
    ),
  );

  Widget _input(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool obscureText = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    obscureText: obscureText,
    keyboardType: keyboardType,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
    validator:
        validator ??
        (required
            ? (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null
            : null),
  );

  String _formatSize(int? bytes) {
    if (bytes == null || bytes < 0) return 'File';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class _NetworkLocationDraft {
  final NetworkLocation location;
  final String password;
  final bool rememberPassword;

  const _NetworkLocationDraft({
    required this.location,
    required this.password,
    required this.rememberPassword,
  });
}
