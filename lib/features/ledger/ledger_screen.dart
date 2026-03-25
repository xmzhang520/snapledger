import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/receipt.dart';
import '../../services/storage_service.dart';
import '../camera/camera_screen.dart';
import 'ledger_provider.dart';
import 'receipt_detail_screen.dart';
import '../export/export_service.dart';

import 'package:image_picker/image_picker.dart';
import '../camera/confirm_screen.dart';
import '../../features/compression/image_compressor.dart';

const _allCategories = [
  'All', 'Meals', 'Transport', 'Supplies',
  'Utilities', 'Software', 'Marketing', 'Entertainment', 'Other',
];

// ConsumerStatefulWidget gives us access to ref
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});
  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  String _search = '';
  String _category = 'All';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  List<Receipt> _filter(List<Receipt> all) {
    return all.where((r) {
      final matchSearch = _search.isEmpty ||
          r.vendor.toLowerCase().contains(_search.toLowerCase()) ||
          r.notes?.toLowerCase().contains(_search.toLowerCase()) == true;
      final matchCat = _category == 'All' || r.category == _category;
      return matchSearch && matchCat;
    }).toList();
  }

  Future<void> _importFromGallery(BuildContext context) async {
  final picker = ImagePicker();
  final picked = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 100, // we compress ourselves
  );
  if (picked == null) return;

  // Show loading indicator
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Compressing image...'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  // Compress
  final compressed = await ImageCompressor.compress(
    picked.path,
    maxKB: 200,
  );

  if (context.mounted) {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConfirmScreen(imagePath: compressed),
      ),
    );
  }
}

  void _showExportSheet(BuildContext context, List<Receipt> receipts) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined,
                color: Colors.green),
              title: const Text('Export as CSV'),
              subtitle: const Text('Opens in Excel or Google Sheets'),
              onTap: () {
                Navigator.pop(ctx);
                ExportService.shareCSV(receipts);
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined,
                color: Colors.red),
              title: const Text('Export as PDF'),
              subtitle: const Text('Formatted report for accountant'),
              onTap: () {
                Navigator.pop(ctx);
                ExportService.sharePDF(receipts);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    // Watch the provider — rebuilds automatically when data changes
    final asyncReceipts = ref.watch(receiptsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SnapLedger'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: () {
              final all = ref.read(receiptsProvider).value ?? [];
              final receipts = _filter(all);
              if (receipts.isEmpty) return;
              _showExportSheet(context, receipts);
            },
          ),
        ],
        
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search receipts...',
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _search = '');
                      })
                  : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8)),
                filled: true,
              ),
            ),
          ),
        ),
      ),
      body: // Handle loading / error / data states cleanly
        asyncReceipts.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (all) {
            final filtered = _filter(all);
            final total = filtered.fold(0.0, (s, r) => s + r.amount);
            final currency = all.isNotEmpty ? all.first.currency : 'MYR';

            return Column(
              children: [
                // Category tabs
                SizedBox(
                  height: 40,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                    itemCount: _allCategories.length,
                    itemBuilder: (ctx, i) {
                      final cat = _allCategories[i];
                      final selected = cat == _category;
                      return GestureDetector(
                        onTap: () => setState(() => _category = cat),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            border: Border.all(
                              color: selected
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey.shade400),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(cat,
                            style: TextStyle(
                              fontSize: 12,
                              color: selected ? Colors.white : null,
                              fontWeight: selected
                                  ? FontWeight.w600 : null)),
                        ),
                      );
                    },
                  ),
                ),

                // Total banner
                if (filtered.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${filtered.length} receipt${filtered.length == 1 ? "" : "s"}',
                          style: TextStyle(fontSize: 12,
                            color: Theme.of(context)
                              .colorScheme.onSurfaceVariant)),
                        Text(
                          '$currency ${NumberFormat("#,##0.00").format(total)}',
                          style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold,
                            color: Theme.of(context)
                              .colorScheme.primary)),
                      ],
                    ),
                  ),

                // Receipt list
                Expanded(
                  child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.receipt_long, size: 48,
                              color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _search.isNotEmpty || _category != 'All'
                                ? 'No receipts match your filter'
                                : 'No receipts yet.\nTap the camera to add one.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade500)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) =>
                          _buildRow(context, filtered[i]),
                      ),
                ),
              ],
            );
          },
        ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Gallery import button
          FloatingActionButton.small(
            heroTag: 'gallery',
            onPressed: () => _importFromGallery(context),
            tooltip: 'Import from Gallery',
            child: const Icon(Icons.photo_library_outlined),
          ),
          const SizedBox(height: 12),
          // Camera button (existing)
          FloatingActionButton(
            heroTag: 'camera',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CameraScreen()),
            ),
          child: const Icon(Icons.camera_alt),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, Receipt r) {
    return Dismissible(
      key: Key(r.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red.shade700,
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async => await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete receipt?'),
          content: Text('Delete ${r.vendor}? This cannot be undone.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete',
                style: TextStyle(color: Colors.red))),
          ],
        ),
      ) ?? false,
      onDismissed: (_) =>
        ref.read(receiptsProvider.notifier).remove(r),
      child: ListTile(
        onTap: () => Navigator.push(context,
          MaterialPageRoute(
            builder: (_) => ReceiptDetailScreen(receipt: r))),
        leading: _thumbnail(r),
        title: Text(r.vendor,
          style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '${r.category} · ${DateFormat("d MMM yyyy").format(r.date)}',
          style: TextStyle(fontSize: 12,
            color: Colors.grey.shade600)),
        trailing: Text(
          '${r.currency} ${r.amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary)),
      ),
    );
  }

  Widget _thumbnail(Receipt r) {
    return FutureBuilder<String>(
      future: StorageService.getReceiptPath(r.filename),
      builder: (ctx, snap) {
        if (snap.hasData) {
          final file = File(snap.data!);
          if (file.existsSync()) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.file(file,
                width: 48, height: 48, fit: BoxFit.cover),
            );
          }
        }
        return Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(Icons.receipt,
            color: Colors.grey.shade400),
        );
      },
    );
  }
}
