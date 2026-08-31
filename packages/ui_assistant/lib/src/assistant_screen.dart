import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plos_providers/plos_providers.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});
  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _controller = TextEditingController();
  final _messages = <_ChatItem>[];
  bool _running = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(String utterance) async {
    if (utterance.trim().isEmpty || _running) return;
    setState(() {
      _messages.add(_ChatItem(role: _Role.user, text: utterance));
      _running = true;
    });
    _controller.clear();

    final orchestrator = ref.read(orchestratorProvider);
    final turn = await orchestrator.run(
      utterance,
      onNeedsConfirmation: (step) async {
        final ok = await _showConfirm(step);
        return ok;
      },
    );

    setState(() {
      _messages.add(_ChatItem.fromTurn(turn));
      _running = false;
    });
  }

  Future<bool> _showConfirm(PlannedStep step) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Confirm before I do this', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Tool: ${step.toolId}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(step.input.toString()),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Do it'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Assistant', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              Text(
                _running ? 'Thinking…' : 'On device',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Expanded(
          child: _messages.isEmpty
              ? const _EmptyHint()
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _messages.length,
                  itemBuilder: (context, i) => _MessageBubble(item: _messages[i]),
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: _running
                      ? null
                      : () async {
                          // TODO: hook to STT provider when a real one is wired.
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Voice input needs a real STT provider — using text for now.')),
                          );
                        },
                  icon: const Icon(Icons.mic_none),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(hintText: 'Ask, plan, remember…'),
                    onSubmitted: _run,
                    textInputAction: TextInputAction.send,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _running ? null : () => _run(_controller.text),
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome, size: 32),
              const SizedBox(height: 10),
              Text('Try:', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                '  “remind me to renew my Aadhaar next week”\n'
                '  “when does my passport expire?”\n'
                '  “schedule a meeting with Rohan tomorrow”\n'
                '  “summarise my inbox”',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
}

enum _Role { user, assistant }

class _ChatItem {
  _ChatItem({required this.role, required this.text, this.detail});
  factory _ChatItem.fromTurn(Turn t) {
    final outcome = t.outcome;
    if (outcome == null) return _ChatItem(role: _Role.assistant, text: 'Done.');
    final text = outcome.when(
      success: (v, e) => _describeSuccess(t, v),
      failure: (f) => f.message,
      pendingUser: (a) => a.prompt,
    );
    return _ChatItem(role: _Role.assistant, text: text, detail: t.toAuditDetail());
  }

  final _Role role;
  final String text;
  final Map<String, Object?>? detail;
}

String _describeSuccess(Turn t, Object? v) {
  final intent = t.envelope?.intent ?? 'done';
  if (v is Map && v['task_id'] != null) return 'Added: ${v['title'] ?? 'the task'}.';
  if (v is Map && v['event_id'] != null) return 'Event created.';
  if (v is Map && v['hits'] is List) {
    final hits = (v['hits'] as List);
    if (hits.isEmpty) return 'I don\'t have that yet.';
    return 'Found ${hits.length} match${hits.length == 1 ? '' : 'es'} in your memory.';
  }
  if (v is Map && v['draft_id'] != null) return 'Draft handed off to your app.';
  return 'Done ($intent).';
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.item});
  final _ChatItem item;
  @override
  Widget build(BuildContext context) {
    final isUser = item.role == _Role.user;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) const CircleAvatar(radius: 14, child: Icon(Icons.auto_awesome, size: 14)),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.10)
                    : Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(item.text),
            ),
          ),
        ],
      ),
    );
  }
}
