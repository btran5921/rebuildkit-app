import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class KitFormScreen extends StatefulWidget {
  final Map<String, dynamic>? kit; // If null, we are creating; if not null, updating

  const KitFormScreen({super.key, this.kit});

  @override
  State<KitFormScreen> createState() => _KitFormScreenState();
}

class _KitFormScreenState extends State<KitFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  late TextEditingController _titleController;
  late TextEditingController _categoryController;
  late TextEditingController _statusController;
  late TextEditingController _refObjectController;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.kit?['title'] ?? '');
    _categoryController = TextEditingController(text: widget.kit?['category'] ?? '');
    _statusController = TextEditingController(text: widget.kit?['status'] ?? 'active');
    _refObjectController = TextEditingController(text: widget.kit?['reference_object'] ?? 'credit_card');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _statusController.dispose();
    _refObjectController.dispose();
    super.dispose();
  }

  Future<void> _saveKit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final user = _supabase.auth.currentUser;
      final userId = user?.id ?? '00000000-0000-0000-0000-000000000000';

      final data = {
        'title': _titleController.text.trim(),
        'category': _categoryController.text.trim(),
        'status': _statusController.text.trim(),
        'reference_object': _refObjectController.text.trim(),
        'user_id': userId,
      };

      if (widget.kit == null) {
        // Create (Insert)
        await _supabase.from('kits').insert(data);
      } else {
        // Update
        await _supabase.from('kits').update(data).eq('id', widget.kit!['id']);
      }

      if (mounted) {
        Navigator.pop(context, true); // Return true to trigger list refresh
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving kit: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.kit != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Hardware Kit' : 'Create Hardware Kit'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Kit Title',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.title),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter a kit title'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Category (e.g. Robotics, Mechanical)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter a category'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _statusController,
                      decoration: const InputDecoration(
                        labelText: 'Status (e.g. active, draft, completed)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.info),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _refObjectController,
                      decoration: const InputDecoration(
                        labelText: 'Reference Object (e.g. credit_card, ruler)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.aspect_ratio),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _saveKit,
                      icon: const Icon(Icons.save),
                      label: Text(isEditing ? 'Update Kit' : 'Create Kit'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
