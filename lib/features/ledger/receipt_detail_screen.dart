import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/receipt.dart';
import '../../services/database_service.dart';
import '../../services/storage_service.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../ledger/ledger_provider.dart';

import 'package:gal/gal.dart';

class ReceiptDetailScreen extends ConsumerWidget {
  final Receipt receipt;

  const ReceiptDetailScreen({
    super.key,
    required this.receipt,
  });

  Future<void> _saveToPhotos(BuildContext context, WidgetRef ref) async {
    try {
        final path = await StorageService.getReceiptPath(receipt.filename);
        await Gal.putImage(path, album: 'SnapLedger');
        if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✓ Saved to Photos')),
            );
        }
    } catch (e) {
        if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Failed to save: $e')),
            );
        }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete receipt?'),
        content: Text(
          'Delete ${receipt.vendor}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    await ref.read(receiptsProvider.notifier).remove(receipt);

    if (context.mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(receipt.vendor),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Save to Photos',
            onPressed: () => _saveToPhotos(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Full receipt image
            FutureBuilder<String>(
              future: StorageService.getReceiptPath(
                receipt.filename,
              ),
              builder: (ctx, snap) {
                if (!snap.hasData) {
                  return const SizedBox(
                    height: 250,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final file = File(snap.data!);

                if (!file.existsSync()) {
                  return Container(
                    height: 250,
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: Icon(
                        Icons.image_not_supported,
                        size: 48,
                      ),
                    ),
                  );
                }

                return InteractiveViewer(
                  child: Image.file(
                    file,
                    width: double.infinity,
                    height: 300,
                    fit: BoxFit.cover,
                  ),
                );
              },
            ),

            // Receipt fields
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _field('Vendor', receipt.vendor),
                  _field(
                    'Amount',
                    '${receipt.currency} '
                    '${receipt.amount.toStringAsFixed(2)}',
                    valueColor:
                        Theme.of(context).colorScheme.primary,
                  ),
                  _field(
                    'Date',
                    DateFormat('d MMMM yyyy')
                        .format(receipt.date),
                  ),
                  _field('Category', receipt.category),
                  if (receipt.notes != null &&
                      receipt.notes!.isNotEmpty)
                    _field('Notes', receipt.notes!),
                  const SizedBox(height: 8),
                  Text(
                    receipt.filename,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 0.08,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
