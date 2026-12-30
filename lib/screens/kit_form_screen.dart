import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class KitFormScreen extends StatefulWidget {
  final Map<String, dynamic>? kit; // If null, creating; if not null, updating

  const KitFormScreen({super.key, this.kit});

  @override
  State<KitFormScreen> createState() => _KitFormScreenState();
}

class _KitFormScreenState extends State<KitFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  late TextEditingController _titleController;

  // Dropdown selected values (matching PostgreSQL Enum casing, e.g. uppercase)
  String _selectedCategory = 'Robotics';
  String _selectedStatus = 'ACTIVE';
  String _selectedRefObject = 'credit_card';

  bool _isLoading = false;

  final List<String> _categories = [
    'Robotics',
    'Electronics',
    'Mechanical',
    'Automotive',
    'Aerospace',
    'General',
  ];

  // PostgreSQL enum kit_status expects uppercase values based on database error
  final List<String> _statuses = [
    'ACTIVE',
    'DRAFT',
    'COMPLETED',
    'ARCHIVED',
  ];

  final List<String> _referenceObjects = [
    'credit_card',
    'ruler',
    'coin',
    'standard_marker',
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.kit?['title'] ?? '');

    // Initialize dropdowns with existing kit data or defaults
    final existingCategory = widget.kit?['category'];
    if (existingCategory != null && _categories.contains(existingCategory)) {
      _selectedCategory = existingCategory;
    } else if (existingCategory != null && existingCategory.toString().isNotEmpty) {
      _categories.add(existingCategory);
      _selectedCategory = existingCategory;
    }

    final existingStatus = widget.kit?['status'];
    if (existingStatus != null) {
      // Normalize to uppercase for PostgreSQL enum matching
      final upperStatus = existingStatus.toString().toUpperCase();
      if (_statuses.contains(upperStatus)) {
        _selectedStatus = upperStatus;
      }
    }

    final existingRef = widget.kit?['reference_object'];
    if (existingRef != null && _referenceObjects.contains(existingRef)) {
      _selectedRefObject = existingRef;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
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
        'category': _selectedCategory,
        'status': _selectedStatus,
        'reference_object': _selectedRefObject,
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
        Navigator.pop(context, true); // Return true to trigger refresh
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
                    DropdownButtonFormField<String>(
                      value: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: _categories.map((cat) {
                        return DropdownMenuItem(
                          value: cat,
                          child: Text(cat),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCategory = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedStatus,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.info),
                      ),
                      items: _statuses.map((stat) {
                        return DropdownMenuItem(
                          value: stat,
                          child: Text(stat),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedStatus = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedRefObject,
                      decoration: const InputDecoration(
                        labelText: 'Reference Object (for AI Scaling)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.aspect_ratio),
                      ),
                      items: _referenceObjects.map((ref) {
                        return DropdownMenuItem(
                          value: ref,
                          child: Text(ref.replaceAll('_', ' ').toUpperCase()),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedRefObject = val);
                      },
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
