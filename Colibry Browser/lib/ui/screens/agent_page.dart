import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/granite/granite_view.dart';

const _channel = MethodChannel('colibry/browser/page');
typedef _Page = ({String url, String key, String text});
typedef _Turn = ({String question, String answer, String usage});

Future<void> askAgent(
  BuildContext context,
  GraniteController? controller, {
  bool Function()? stillCurrent,
}) async {
  await _channel.invokeMethod<void>('protect');
  try {
    // Let the menu close and the regular tab regain focus before reading.
    await WidgetsBinding.instance.endOfFrame;
    if (stillCurrent?.call() == false) return;
    final snapshot = await controller?.readPage();
    if (!context.mounted ||
        stillCurrent?.call() == false ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: Colors.black26,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _AgentSheet(snapshot),
      ),
    );
  } finally {
    await _channel.invokeMethod<void>('close');
  }
}

enum _View { chat, history, preview }

class _AgentSheet extends StatefulWidget {
  const _AgentSheet(this.page);
  final _Page? page;

  @override
  State<_AgentSheet> createState() => _AgentSheetState();
}

class _AgentSheetState extends State<_AgentSheet> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _captured = DateTime.now().millisecondsSinceEpoch;
  final _turns = <_Turn>[];
  final _history = <Map<String, dynamic>>[];
  _View _view = _View.chat;
  bool _temporary = false, _busy = false, _moreChats = false, _older = false;
  bool _expanded = false;
  String _id = '', _url = '', _date = '', _error = '', _pending = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _url = widget.page?.url ?? '';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _newChat() async {
    await _channel.invokeMethod<void>('stop');
    if (!mounted) return;
    setState(() {
      _id = _date = _error = '';
      _turns.clear();
      _input.clear();
      _url = widget.page?.url ?? '';
      _view = _View.chat;
      _older = false;
    });
  }

  Future<void> _request(
    String action,
    Map<String, Object> args,
    void Function(Map<String, dynamic>) accept,
  ) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final json = await _channel.invokeMethod<String>(action, args);
      if (mounted) {
        setState(() => accept(jsonDecode(json!) as Map<String, dynamic>));
      }
    } on PlatformException catch (e) {
      if (mounted) _error = e.message ?? 'Could not reach Agent.';
    } catch (_) {
      if (mounted) _error = 'Update both apps and try again.';
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pending = '';
        });
      }
    }
  }

  void _latest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final question = _input.text.trim();
    if (question.isEmpty || _busy) return;
    final page = widget.page;
    if (_id.isEmpty && page == null) return;
    _pending = question;
    _latest();
    await _request(
      'ask',
      {
        'id': _id,
        'question': question,
        'temporary': _temporary,
        if (_id.isEmpty && page != null) ...{
          'url': page.url,
          'key': page.key,
          'text': page.text,
          'captured': _captured,
        },
      },
      (reply) {
        _id = reply['id'];
        _date = reply['date'];
        _turns.add((
          question: question,
          answer: reply['answer'] as String,
          usage: reply['usage'] as String? ?? '',
        ));
        _input.clear();
        _latest();
      },
    );
  }

  Future<void> _list({bool more = false}) =>
      _request('history', {'offset': more ? _history.length : 0}, (reply) {
        if (!more) _history.clear();
        _history.addAll((reply['items'] as List).cast<Map<String, dynamic>>());
        _moreChats = reply['more'];
        _view = _View.history;
      });

  Future<void> _open(String id, {bool older = false}) => _request(
    'open',
    {'id': id, 'offset': older ? _turns.length : 0},
    (reply) {
      if (!older) {
        _turns.clear();
        _input.clear();
      }
      _view = _View.chat;
      _temporary = false;
      _url = reply['url'];
      _date = reply['date'];
      _id = id;
      _older = reply['more'];
      for (final row in reply['items'] as List) {
        _turns.insert(0, (
          question: row[0] as String,
          answer: row[1] as String,
          usage: row.length > 2 ? row[2] as String : '',
        ));
      }
      if (!older) _latest();
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chat = _view == _View.chat;
    final newChat = _id.isEmpty;
    final colors = theme.colorScheme;
    final host = Uri.tryParse(_url)?.host ?? '';
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 480;
        final full =
            _expanded || compact || MediaQuery.viewInsetsOf(context).bottom > 0;
        return AnimatedContainer(
          height: constraints.maxHeight * (full ? .97 : .68),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                if (!compact)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragUpdate: (event) {
                      if (event.delta.dy.abs() > 2) {
                        setState(() => _expanded = event.delta.dy < 0);
                      }
                    },
                    child: Tooltip(
                      message: _expanded
                          ? 'Show more of the page'
                          : 'Expand Agent',
                      child: InkWell(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: SizedBox(
                          height: 32,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _expanded
                                    ? Icons.keyboard_arrow_down
                                    : Icons.keyboard_arrow_up,
                                size: 20,
                              ),
                              Text(
                                _expanded ? 'Show page' : 'Expand',
                                style: theme.textTheme.labelMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    if (!chat)
                      IconButton(
                        tooltip: 'Back to chat',
                        onPressed: _busy
                            ? null
                            : () => setState(() => _view = _View.chat),
                        icon: const Icon(Icons.arrow_back),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: colors.primary,
                          size: 21,
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            switch (_view) {
                              _View.chat => 'Ask Agent',
                              _View.history => 'Browser chats',
                              _View.preview => 'Page preview',
                            },
                            style: theme.textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (chat && (!compact || host.isNotEmpty))
                            Text(
                              compact ? host : 'LFM 3 Omni 2B · On device',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (chat && !newChat)
                      IconButton(
                        tooltip: 'New chat about current page',
                        onPressed: _busy ? null : _newChat,
                        icon: const Icon(Icons.add_comment_outlined),
                      ),
                    if (chat && !_temporary)
                      IconButton(
                        tooltip: 'Browser chat history',
                        onPressed: _busy ? null : () => _list(),
                        icon: const Icon(Icons.history),
                      ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (!compact && _view != _View.history && _url.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    elevation: 0,
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        _temporary ? Icons.timer_outlined : Icons.lock_outline,
                      ),
                      title: Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        _url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: 'Show full page address',
                        icon: const Icon(Icons.info_outline),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Page source'),
                            content: SingleChildScrollView(
                              child: SelectableText(_url),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(),
                Expanded(
                  child: switch (_view) {
                    _View.history => ListView(
                      children: [
                        const ListTile(
                          subtitle: Text(
                            'Saved in encrypted Agent history. Manage or delete chats in Agent.',
                          ),
                        ),
                        if (_history.isEmpty)
                          const ListTile(
                            title: Text('No saved Browser chats yet.'),
                          ),
                        for (final item in _history)
                          ListTile(
                            leading: const Icon(Icons.forum_outlined),
                            title: Text(
                              item['title'],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              item['url'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: _busy ? null : () => _open(item['id']),
                          ),
                        if (_moreChats)
                          TextButton(
                            onPressed: _busy ? null : () => _list(more: true),
                            child: const Text('More chats'),
                          ),
                      ],
                    ),
                    _View.preview => SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(widget.page!.text),
                    ),
                    _View.chat => ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (newChat && widget.page == null)
                          const Text(
                            'Open a readable HTTPS page to ask about it, or use History to reopen a saved conversation.',
                          )
                        else if (newChat) ...[
                          const Text(
                            'Sending shares this page’s text and address with Agent on this phone.',
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _view = _View.preview),
                              icon: const Icon(Icons.article_outlined),
                              label: Text(
                                'Review ${widget.page!.text.length} characters',
                              ),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Temporary chat'),
                            subtitle: Text(
                              _temporary
                                  ? 'Discarded when this panel closes.'
                                  : 'Agent saves this chat and a reusable page excerpt in encrypted history.',
                            ),
                            value: _temporary,
                            onChanged: _busy
                                ? null
                                : (value) => setState(() => _temporary = value),
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final prompt in [
                                'Summarize this page',
                                'Explain in simple terms',
                                'List key dates and numbers',
                                'What is missing or unclear?',
                              ])
                                ActionChip(
                                  label: Text(prompt),
                                  onPressed: _busy
                                      ? null
                                      : () => _input.text = prompt,
                                ),
                            ],
                          ),
                        ] else
                          Text(
                            '${_temporary ? "Temporary" : "Encrypted history"} · Page captured $_date',
                            style: theme.textTheme.bodySmall,
                          ),
                        if (_older)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _open(_id, older: true),
                            child: const Text('Earlier messages'),
                          ),
                        for (final turn in _turns) ...[
                          const SizedBox(height: 18),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              margin: const EdgeInsets.only(left: 30),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: colors.secondaryContainer,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: SelectableText(
                                turn.question,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: colors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_outlined,
                                size: 18,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Agent',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy answer',
                                icon: const Icon(Icons.copy_outlined, size: 19),
                                onPressed: () => Clipboard.setData(
                                  ClipboardData(text: turn.answer),
                                ),
                              ),
                            ],
                          ),
                          _Answer(turn.answer),
                          if (turn.usage.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                turn.usage,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                        if (!newChat && !_busy)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Wrap(
                              spacing: 8,
                              children: [
                                for (final prompt in [
                                  'Show supporting quotes',
                                  'Explain that briefly',
                                ])
                                  ActionChip(
                                    label: Text(prompt),
                                    onPressed: () => _input.text = prompt,
                                  ),
                              ],
                            ),
                          ),
                        if (_pending.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(_pending),
                          const Text('Answering on this phone…'),
                        ],
                      ],
                    ),
                  },
                ),
                if (_error.isNotEmpty)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * .22,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                if (chat && (!newChat || widget.page != null))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            enabled: !_busy,
                            maxLines: compact ? 1 : 3,
                            minLines: 1,
                            maxLength: 3000,
                            decoration: InputDecoration(
                              hintText: newChat
                                  ? 'Ask about this page'
                                  : 'Ask a follow-up',
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                              counterText: '',
                            ),
                          ),
                        ),
                        if (_pending.isNotEmpty)
                          IconButton(
                            tooltip: 'Stop',
                            onPressed: () =>
                                _channel.invokeMethod<void>('cancel'),
                            icon: const Icon(Icons.stop_circle_outlined),
                          )
                        else
                          IconButton.filled(
                            tooltip: newChat ? 'Share page and ask' : 'Send',
                            onPressed: _busy ? null : _send,
                            icon: const Icon(Icons.send),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Render local text only. Links, HTML and image references remain inert.
class _Answer extends StatelessWidget {
  const _Answer(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spans = <TextSpan>[];
    var code = false;
    final inline = RegExp(r'\*\*([^*\n]+)\*\*|`([^`\n]+)`|\[Web \d+\]');
    for (final raw in text.split('\n')) {
      if (raw.startsWith('```')) {
        code = !code;
        continue;
      }
      if (code || raw.startsWith('|')) {
        spans.add(
          TextSpan(
            text: '$raw\n',
            style: TextStyle(
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              fontFamily: 'monospace',
            ),
          ),
        );
        continue;
      }
      final heading = RegExp(r'^#{1,6}\s+').firstMatch(raw);
      if (heading != null) {
        spans.add(
          TextSpan(
            text: '${raw.substring(heading.end)}\n',
            style: theme.textTheme.titleMedium,
          ),
        );
        continue;
      }
      final line = raw.replaceFirst(RegExp(r'^[-*]\s+'), '• ');
      var index = 0;
      for (final match in inline.allMatches(line)) {
        spans.add(TextSpan(text: line.substring(index, match.start)));
        spans.add(
          TextSpan(
            text: match[1] ?? match[2] ?? match[0],
            style: match[1] != null
                ? const TextStyle(fontWeight: FontWeight.bold)
                : match[2] != null
                ? const TextStyle(fontFamily: 'monospace')
                : TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
          ),
        );
        index = match.end;
      }
      spans.add(TextSpan(text: '${line.substring(index)}\n'));
    }
    return SelectableText.rich(
      TextSpan(children: spans),
      style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
    );
  }
}
