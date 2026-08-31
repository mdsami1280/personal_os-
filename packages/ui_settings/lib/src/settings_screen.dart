import 'package:core_contracts/core_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:plos_providers/plos_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CustomScrollView(slivers: [
      const SliverAppBar(pinned: false, floating: true, title: Text('Settings')),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        sliver: SliverList.list(children: [
          const _Section(title: 'Security'),
          const _SecurityTile(),
          const SizedBox(height: 16),
          const _Section(title: 'Intake'),
          const _NotificationListenerTile(),
          const SizedBox(height: 16),
          const _Section(title: 'Consents'),
          const _ConsentsList(),
          const SizedBox(height: 16),
          const _Section(title: 'Activity'),
          const _AuditPreview(),
        ]),
      ),
    ]);
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6, left: 4),
        child: Text(
          title.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
        ),
      );
}

class _SecurityTile extends ConsumerWidget {
  const _SecurityTile();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.fingerprint),
            title: const Text('Biometric unlock'),
            subtitle: const Text('Required at cold start.'),
            trailing: FutureBuilder<BiometricCapability>(
              future: ref.read(biometricServiceProvider).capability(),
              builder: (c, s) {
                if (!s.hasData) return const SizedBox.shrink();
                return Text(s.data!.strength.name);
              },
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.vpn_key_outlined),
            title: const Text('Test authentication'),
            onTap: () async {
              final res = await ref.read(biometricServiceProvider).authenticate(purpose: 'Test unlock');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(res.isSuccess ? 'Authenticated.' : 'Declined.'),
                ));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _NotificationListenerTile extends ConsumerStatefulWidget {
  const _NotificationListenerTile();
  @override
  ConsumerState<_NotificationListenerTile> createState() => _NLState();
}

class _NLState extends ConsumerState<_NotificationListenerTile> {
  bool? _enabled;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final e = await ref.read(notificationListenerProvider).isEnabled();
    if (mounted) setState(() => _enabled = e);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.notifications_outlined),
        title: const Text('Notification intake'),
        subtitle: Text(_enabled == null
            ? 'Checking…'
            : _enabled == true
                ? 'Enabled — nothing leaves your device.'
                : 'Off. Turn on to build the unified inbox.'),
        trailing: FilledButton.tonal(
          onPressed: () async {
            await ref.read(notificationListenerProvider).openSettings();
            await Future<void>.delayed(const Duration(seconds: 1));
            await _refresh();
          },
          child: const Text('Open settings'),
        ),
      ),
    );
  }
}

class _ConsentsList extends ConsumerWidget {
  const _ConsentsList();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: StreamBuilder<List<ConsentRecord>>(
        stream: ref.watch(consentServiceProvider).watchAll(),
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final grants = snap.data!.where((c) => c.granted).toList();
          if (grants.isEmpty) {
            return const ListTile(title: Text('No consents granted.'));
          }
          return Column(children: [
            for (final g in grants) ...[
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(g.purpose),
                subtitle: Text('Granted ${DateFormat.yMMMd().add_jm().format(g.grantedAt)}'),
                trailing: TextButton(
                  onPressed: () async {
                    await ref.read(consentServiceProvider).revoke(g.purpose, scope: g.scope);
                  },
                  child: const Text('Revoke'),
                ),
              ),
              const Divider(height: 1),
            ]
          ]);
        },
      ),
    );
  }
}

class _AuditPreview extends ConsumerWidget {
  const _AuditPreview();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: StreamBuilder<List<AuditEntry>>(
        stream: ref.watch(auditServiceProvider).watchRecent(limit: 20),
        builder: (context, snap) {
          if (!snap.hasData) return const _CardLoading();
          final rows = snap.data!;
          if (rows.isEmpty) return const ListTile(title: Text('No activity yet.'));
          return Column(children: [
            for (final r in rows.take(10))
              ListTile(
                dense: true,
                title: Text('${r.actor} · ${r.kind.name}${r.outcome == null ? '' : ' · ${r.outcome!.name}'}'),
                subtitle: Text(DateFormat.MMMd().add_jm().format(r.at)),
              ),
          ]);
        },
      ),
    );
  }
}

class _CardLoading extends StatelessWidget {
  const _CardLoading();
  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 60,
        child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
      );
}
