import 'package:flutter/material.dart';

import '../services/sftp_service.dart';

/// Command console for an authenticated SFTP/SSH connection.
class RemoteTerminalScreen extends StatefulWidget {
  const RemoteTerminalScreen({
    super.key,
    required this.session,
    required this.title,
  });
  final SftpSession session;
  final String title;
  @override
  State<RemoteTerminalScreen> createState() => _RemoteTerminalScreenState();
}

class _RemoteTerminalScreenState extends State<RemoteTerminalScreen> {
  final _command = TextEditingController();
  final _scroll = ScrollController();
  final _output = StringBuffer();
  bool _running = false;
  @override
  void dispose() {
    _command.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final command = _command.text.trim();
    if (command.isEmpty || _running) return;
    setState(() => _running = true);
    _output.writeln('\n${String.fromCharCode(36)} $command');
    _command.clear();
    try {
      _output.writeln(await widget.session.execute(command));
    } catch (e) {
      _output.writeln('Hata: $e');
    }
    if (mounted) {
      setState(() => _running = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.title} • Terminal')),
    body: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              _output.isEmpty
                  ? 'SSH sunucusunda komut çalıştırın.'
                  : _output.toString(),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _command,
                    enabled: !_running,
                    autofocus: true,
                    onSubmitted: (_) => _run(),
                    decoration: const InputDecoration(
                      prefixText: r'$ ',
                      hintText: 'Komut',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _running ? null : _run,
                  icon: _running
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
