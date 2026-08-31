import 'package:core_contracts/core_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:plos_providers/plos_providers.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});
  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  TaskStatus _filter = TaskStatus.todo;

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(tasksServiceProvider);
    final stream = service.watchByStatus(_filter);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          IconButton(
            onPressed: () => _showCreate(context),
            icon: const Icon(Icons.add),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: SegmentedButton<TaskStatus>(
              segments: const [
                ButtonSegment(value: TaskStatus.todo, label: Text('To do')),
                ButtonSegment(value: TaskStatus.doing, label: Text('Doing')),
                ButtonSegment(value: TaskStatus.done, label: Text('Done')),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<Task>>(
        stream: stream,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final tasks = snap.data!;
          if (tasks.isEmpty) {
            return const Center(child: Text('Nothing here yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: tasks.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = tasks[i];
              return ListTile(
                leading: IconButton(
                  onPressed: t.status == TaskStatus.done
                      ? null
                      : () => service.complete(t.id),
                  icon: Icon(
                    t.status == TaskStatus.done
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: t.status == TaskStatus.done
                        ? Theme.of(context).colorScheme.secondary
                        : null,
                  ),
                ),
                title: Text(t.title),
                subtitle: t.dueAt == null
                    ? null
                    : Text('Due ${DateFormat.MMMd().add_jm().format(t.dueAt!)}'),
                trailing: PopupMenuButton<String>(
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'cancel', child: Text('Cancel')),
                  ],
                  onSelected: (v) async {
                    if (v == 'cancel') {
                      await service.cancel(t.id);
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showCreate(BuildContext context) async {
    final controller = TextEditingController();
    DateTime? due;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
        child: StatefulBuilder(
          builder: (context, setSt) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New task', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'What do you need to do?'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (d != null) setSt(() => due = d);
                    },
                    icon: const Icon(Icons.event),
                    label: Text(due == null ? 'Due date' : DateFormat.yMMMd().format(due!)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final title = controller.text.trim();
                  if (title.isEmpty) return;
                  await ref.read(tasksServiceProvider).create(title: title, dueAt: due);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Add'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
