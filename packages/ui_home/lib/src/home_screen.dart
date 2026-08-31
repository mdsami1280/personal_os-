import 'package:core_contracts/core_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:plos_providers/plos_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: false,
          floating: true,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                DateFormat('EEEE, d MMMM').format(DateTime.now()),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          sliver: SliverList.list(children: const [
            _AssistantEntryCard(),
            SizedBox(height: 12),
            _TodayTasksCard(),
            SizedBox(height: 12),
            _TodayEventsCard(),
            SizedBox(height: 12),
            _ExpiringDocumentsCard(),
            SizedBox(height: 12),
            _RecentMemoryCard(),
          ]),
        ),
      ],
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Late one';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    if (h < 21) return 'Good evening';
    return 'Good night';
  }
}

class _AssistantEntryCard extends StatelessWidget {
  const _AssistantEntryCard();
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go('/assistant'),
      borderRadius: BorderRadius.circular(14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ask, plan, remember', style: Theme.of(context).textTheme.titleMedium),
                    Text('Tap to talk or type.', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayTasksCard extends ConsumerWidget {
  const _TodayTasksCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(tasksServiceProvider).watchToday();
    return _SectionCard(
      title: 'Today',
      onOpen: () => context.go('/tasks'),
      child: StreamBuilder<List<Task>>(
        stream: stream,
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final tasks = snap.data!;
          if (tasks.isEmpty) {
            return const _CardEmpty(text: 'Nothing due today. Add a task from the Tasks tab.');
          }
          return Column(
            children: [
              for (final t in tasks.take(4))
                _TaskRow(task: t)
            ],
          );
        },
      ),
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task});
  final Task task;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () async {
        await ref.read(tasksServiceProvider).complete(task.id);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              task.status == TaskStatus.done
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              size: 20,
              color: task.status == TaskStatus.done
                  ? Theme.of(context).colorScheme.secondary
                  : Colors.grey.shade500,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                task.title,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      decoration: task.status == TaskStatus.done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
              ),
            ),
            if (task.dueAt != null)
              Text(
                DateFormat.jm().format(task.dueAt!),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _TodayEventsCard extends ConsumerWidget {
  const _TodayEventsCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(eventsServiceProvider).watchToday();
    return _SectionCard(
      title: 'Today\'s events',
      child: StreamBuilder<List<CalendarEvent>>(
        stream: stream,
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final events = snap.data!;
          if (events.isEmpty) return const _CardEmpty(text: 'No events today.');
          return Column(
            children: [
              for (final e in events.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(
                          DateFormat.jm().format(e.startsAt),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(e.title, style: Theme.of(context).textTheme.bodyLarge),
                      ),
                    ],
                  ),
                )
            ],
          );
        },
      ),
    );
  }
}

class _ExpiringDocumentsCard extends ConsumerWidget {
  const _ExpiringDocumentsCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(documentsServiceProvider).watchExpiringWithin(const Duration(days: 60));
    return _SectionCard(
      title: 'Documents expiring',
      onOpen: () => context.go('/documents'),
      child: StreamBuilder<List<VaultDocument>>(
        stream: stream,
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final docs = snap.data!;
          if (docs.isEmpty) return const _CardEmpty(text: 'Nothing expiring in the next 60 days.');
          return Column(children: [
            for (final d in docs.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.description_outlined, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(d.title, style: Theme.of(context).textTheme.bodyLarge)),
                    Text(
                      DateFormat.yMMMd().format(d.expiresAt!),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              )
          ]);
        },
      ),
    );
  }
}

class _RecentMemoryCard extends ConsumerWidget {
  const _RecentMemoryCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SectionCard(
      title: 'Recent memory',
      child: FutureBuilder<List<MemoryHit>>(
        future: ref
            .read(memoryServiceProvider)
            .retrieve(const MemoryQuery(text: '', topK: 5)),
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final hits = snap.data!;
          if (hits.isEmpty) {
            return const _CardEmpty(
                text: 'Ask the assistant to remember something and it will show up here.');
          }
          return Column(
            children: [
              for (final h in hits)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.circle, size: 6),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(h.matched, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                )
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.onOpen});
  final String title;
  final Widget child;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.2))),
                if (onOpen != null)
                  TextButton(onPressed: onOpen, child: const Text('Open')),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _CardLoading extends StatelessWidget {
  const _CardLoading();
  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 40,
        child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
      );
}

class _CardEmpty extends StatelessWidget {
  const _CardEmpty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text, style: Theme.of(context).textTheme.bodySmall),
      );
}
