import 'dart:typed_data';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:plos_providers/plos_providers.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});
  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  DocumentKind? _filter;

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(documentsServiceProvider);
    final stream = service.watchAll(kind: _filter);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: [
          IconButton(
            onPressed: () => _addFromCameraOrGallery(context),
            icon: const Icon(Icons.add_a_photo_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _FilterChip(label: 'All', active: _filter == null, onTap: () => setState(() => _filter = null)),
                for (final k in DocumentKind.values)
                  _FilterChip(
                    label: _kindLabel(k),
                    active: _filter == k,
                    onTap: () => setState(() => _filter = k),
                  ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<VaultDocument>>(
              stream: stream,
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!;
                if (docs.isEmpty) {
                  return const Center(child: Text('Your vault is empty.'));
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: docs.length,
                  itemBuilder: (context, i) => _DocumentCard(doc: docs[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addFromCameraOrGallery(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Scan with camera'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pick from gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, imageQuality: 92);
    if (file == null) return;
    final bytes = await file.readAsBytes();

    if (!mounted) return;
    final saved = await _promptTitleKindAndSave(bytes, file.mimeType ?? 'image/jpeg');
    if (saved == null) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved: ${saved.title}')),
    );
  }

  Future<VaultDocument?> _promptTitleKindAndSave(Uint8List bytes, String mime) async {
    final controller = TextEditingController();
    DocumentKind kind = DocumentKind.other;
    DateTime? expiresAt;
    final saved = await showModalBottomSheet<VaultDocument?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
        child: StatefulBuilder(
          builder: (context, setSt) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New document', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Title (e.g. Passport 2029)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<DocumentKind>(
                value: kind,
                items: [
                  for (final k in DocumentKind.values)
                    DropdownMenuItem(value: k, child: Text(_kindLabel(k))),
                ],
                onChanged: (v) => setSt(() => kind = v ?? DocumentKind.other),
                decoration: const InputDecoration(labelText: 'Kind'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Expires:'),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (d != null) setSt(() => expiresAt = d);
                    },
                    child: Text(expiresAt == null ? 'not set' : DateFormat.yMMMd().format(expiresAt!)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final title = controller.text.trim();
                  if (title.isEmpty) return;
                  final res = await ref.read(documentsServiceProvider).add(
                        kind: kind,
                        title: title,
                        mime: mime,
                        bytes: bytes,
                        expiresAt: expiresAt,
                      );
                  final v = res.when(
                    success: (v, _) => v,
                    failure: (f) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message)));
                      return null;
                    },
                    pendingUser: (_) => null,
                  );
                  if (context.mounted) Navigator.pop(context, v);
                },
                child: const Text('Save to vault'),
              ),
            ],
          ),
        ),
      ),
    );
    return saved;
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.doc});
  final VaultDocument doc;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_kindIcon(doc.kind), size: 28),
            const Spacer(),
            Text(doc.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(_kindLabel(doc.kind), style: Theme.of(context).textTheme.bodySmall),
            if (doc.expiresAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Expires ${DateFormat.yMMMd().format(doc.expiresAt!)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

String _kindLabel(DocumentKind k) => switch (k) {
      DocumentKind.aadhaar => 'Aadhaar',
      DocumentKind.pan => 'PAN',
      DocumentKind.passport => 'Passport',
      DocumentKind.drivingLicence => 'Licence',
      DocumentKind.voterId => 'Voter ID',
      DocumentKind.certificate => 'Certificate',
      DocumentKind.resume => 'Resume',
      DocumentKind.educational => 'Educational',
      DocumentKind.medical => 'Medical',
      DocumentKind.other => 'Other',
    };

IconData _kindIcon(DocumentKind k) => switch (k) {
      DocumentKind.aadhaar => Icons.credit_card,
      DocumentKind.pan => Icons.badge_outlined,
      DocumentKind.passport => Icons.public_outlined,
      DocumentKind.drivingLicence => Icons.drive_eta_outlined,
      DocumentKind.voterId => Icons.how_to_vote_outlined,
      DocumentKind.certificate => Icons.workspace_premium_outlined,
      DocumentKind.resume => Icons.description_outlined,
      DocumentKind.educational => Icons.school_outlined,
      DocumentKind.medical => Icons.medical_information_outlined,
      DocumentKind.other => Icons.folder_outlined,
    };
