import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../ocr/ocr_service.dart';
import '../ocr/receipt_parser.dart';
import '../compression/image_compressor.dart';
import '../../models/receipt.dart';
import '../../services/database_service.dart';
import '../../services/file_naming_service.dart';
import '../../services/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../ledger/ledger_provider.dart';
import 'package:flutter/services.dart';

const _categories = [
  'Meals', 'Transport', 'Supplies', 'Utilities',
  'Software', 'Marketing', 'Entertainment', 'Other',
];

class ConfirmScreen extends ConsumerStatefulWidget {
  final String imagePath;
  const ConfirmScreen({super.key, required this.imagePath});

  @override
  ConsumerState<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends ConsumerState<ConfirmScreen> {
  final _vendorCtrl   = TextEditingController();
  final _amountCtrl   = TextEditingController();
  final _dateCtrl     = TextEditingController();
  final _notesCtrl    = TextEditingController();
  String _category    = 'Meals';
  String _currency    = 'CAD';
  bool _isProcessing  = true;  // true while OCR runs
  bool _isSaving      = false;
  String? _ocrRawText;

  @override
  void initState() {
    super.initState();
    _runOcr();
  }

  Future<void> _runOcr() async {
    final rawText = await OcrService.extractText(widget.imagePath);
    final parsed  = ReceiptParser.parse(rawText);

    if (mounted) {
      setState(() {
        _vendorCtrl.text = parsed.vendor;
        _amountCtrl.text = parsed.amount;
        _dateCtrl.text   = parsed.date;
        _ocrRawText       = rawText;
        _isProcessing     = false;
      });
    }
  }

  Future<void> _save() async {
    final vendor = _vendorCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.'));

    if (vendor.isEmpty || amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in vendor and amount')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Parse date — fallback to today
      final date = DateTime.tryParse(_dateCtrl.text) ?? DateTime.now();

      // Generate smart filename
      final filename = FileNamingService.generate(
        date: date, vendor: vendor,
        amount: _amountCtrl.text, category: _category,
      );

      // Save compressed image to permanent storage
      final savedPath = await StorageService.saveReceipt(
        widget.imagePath, filename,
      );

      // Save receipt record to database
      final receipt = Receipt(
        id:       const Uuid().v4(),
        date:     date,
        vendor:   vendor,
        amount:   amount,
        category: _category,
        currency: _currency,
        filename: filename,
        notes:    _notesCtrl.text.trim().isEmpty
                    ? null
                    : _notesCtrl.text.trim(),
      );
      await ref.read(receiptsProvider.notifier).add(receipt);

      if (mounted) {
        Navigator.popUntil(context, (r) => r.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✓ $vendor saved!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickFromGallery() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final compressed = await ImageCompressor.compress(picked.path);
    if (!mounted) return;
    Navigator.pushReplacement(context,
      MaterialPageRoute(builder: (_) => ConfirmScreen(imagePath: compressed)));
  }

  @override
  void dispose() {
    _vendorCtrl.dispose(); _amountCtrl.dispose();
    _dateCtrl.dispose(); _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_isProcessing ? 'Reading receipt...' : 'Confirm Receipt'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: _isProcessing ? null : _pickFromGallery,
          ),
        ],
      ),
      body: _isProcessing
        ? const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Reading receipt...',
                  style: TextStyle(color: Colors.white70)),
              ],
            ),
          )
        : Column(
            children: [
              // Receipt image preview — pinch to zoom
              SizedBox(
                height: 200,
                child: InteractiveViewer(
                  child: Image.file(File(widget.imagePath), fit: BoxFit.cover),
                ),
              ),
              // Edit form
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _field('Vendor', _vendorCtrl, hint: 'e.g. Starbucks'),
                      _field('Amount', _amountCtrl,
                        hint: 'e.g. 18.50',
                        keyboard: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                        ],
                      ),
                      // Currency + Category row
                      Row(children: [
                        Expanded(child: _dropdown('Currency',
                          ['CAD', 'USD', 'RMB', 'EUR'],
                          _currency, (v) => setState(() => _currency = v!))),
                        const SizedBox(width: 12),
                        Expanded(child: _dropdown('Category',
                          _categories, _category,
                          (v) => setState(() => _category = v!))),
                      ]),
                      _field('Notes (optional)', _notesCtrl, hint: 'Any extra details'),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              // Action buttons
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Retake'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _save,
                        icon: _isSaving
                          ? const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save),
                        label: Text(_isSaving ? 'Saving...' : 'Save Receipt'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2D6A4F),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
    );
  }

  // ── Helper widgets ────────────────────────────────────────────────
  Widget _field(String label, TextEditingController ctrl, {
  String hint = '',
  TextInputType keyboard = TextInputType.text,
  List<TextInputFormatter>? inputFormatters,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: ctrl,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: const TextStyle(color: Colors.white54),
          hintStyle: const TextStyle(color: Colors.white24),
          enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.white24)),
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF2D6A4F))),
        ),
      ),
    );
  }

  Widget _dropdown(String label, List<String> items,
      String value, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        value: value,
        dropdownColor: const Color(0xFF1C2230),
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white54),
          enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.white24)),
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF2D6A4F))),
        ),
        items: items.map((e) =>
          DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
