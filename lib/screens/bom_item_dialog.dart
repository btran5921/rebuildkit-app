import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BomItemDialog extends StatefulWidget {
  final String kitId;

  const BomItemDialog({super.key, required this.kitId});

  @override
  State<BomItemDialog> createState() => _BomItemDialogState();
}

class _BomItemDialogState extends State<BomItemDialog> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  final _partCodeController = TextEditingController();
  final _partNameController = TextEditingController();
  final _categoryController = TextEditingController(text: 'Fasteners');
  final _qtyController = TextEditingController(text: '1');
  final _specNoteController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _partCodeController.dispose();
    _partNameController.dispose();
    _categoryController.dispose();
    _qtyController.dispose();
    _specNoteController.dispose();
    super.dispose();
  }

  Future<void> _saveBomItem() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await _supabase.from('bom_items').insert({
        'kit_id': widget.kitId,
        'part_code': _partCodeController.text.trim(),
        'part_name': _partNameController.text.trim(),
        'category': _categoryController.text.trim(),
        'required_qty': int.parse(_qtyController.text.trim()),
        'spec_note': _specNoteController.text.trim().isEmpty ? null : _specNoteController.text.trim(),
        'source': 'manual_entry',
      });

      if (mounted) {
        Navigator.pop(context, true); // Return true to refresh BOM list
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding BOM item: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Bill of Materials (BOM) Item'),
      content: _isLoading
          ? const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _partCodeController,
                      decoration: const InputDecoration(
                        labelText: 'Part Code (e.g. SCR-M4-20)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _partNameController,
                      decoration: const InputDecoration(
                        labelText: 'Part Name (e.g. M4x20 Hex Screw)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Category (e.g. Fasteners, Structural)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _qtyController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Required Quantity',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Required';
                        if (int.tryParse(v) == null || int.parse(v) <= 0) {
                          return 'Enter valid positive number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _specNoteController,
                      decoration: const InputDecoration(
                        labelText: 'Specification Note (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _saveBomItem,
          child: const Text('Add Item'),
        ),
      ],
    );
  }
}
