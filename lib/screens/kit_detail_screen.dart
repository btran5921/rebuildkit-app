import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/api_service.dart';
import 'kit_form_screen.dart';
import 'bom_item_dialog.dart';

class KitDetailScreen extends StatefulWidget {
  final Map<String, dynamic> kit;

  const KitDetailScreen({super.key, required this.kit});

  @override
  State<KitDetailScreen> createState() => _KitDetailScreenState();
}

class _KitDetailScreenState extends State<KitDetailScreen> {
  final ApiService _apiService = ApiService();
  final SupabaseClient _supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  late Map<String, dynamic> _currentKit;
  bool _isLoading = false;
  List<Map<String, dynamic>> _bomItems = [];
  Map<String, dynamic>? _diffResult;
  String? _lastUploadedImagePath;

  @override
  void initState() {
    super.initState();
    _currentKit = widget.kit;
    _fetchBomItems();
  }

  Future<void> _fetchBomItems() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('bom_items')
          .select()
          .eq('kit_id', _currentKit['id'])
          .order('created_at', ascending: true);
      setState(() {
        _bomItems = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching BOM: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openAddBomDialog() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (context) => BomItemDialog(kitId: _currentKit['id']),
    );

    if (added == true) {
      _fetchBomItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('BOM item added successfully!')),
        );
      }
    }
  }

  Future<void> _deleteBomItem(String bomId) async {
    try {
      await _supabase.from('bom_items').delete().eq('id', bomId);
      _fetchBomItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('BOM item deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting BOM item: $e')),
        );
      }
    }
  }

  Future<void> _editKit() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KitFormScreen(kit: _currentKit),
      ),
    );

    if (updated == true) {
      try {
        final res = await _supabase
            .from('kits')
            .select()
            .eq('id', _currentKit['id'])
            .single();
        setState(() {
          _currentKit = res;
        });
      } catch (e) {
        // ignore
      }
    }
  }

  Future<void> _deleteKit() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Kit'),
        content: Text('Are you sure you want to delete "${_currentKit['title']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await _supabase.from('kits').delete().eq('id', _currentKit['id']);
        if (mounted) {
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting kit: $e')),
          );
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _captureAndUploadPhoto() async {
    try {
      // 1. Capture photo using device camera (or gallery if on simulator)
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (photo == null) return; // User canceled camera

      setState(() => _isLoading = true);

      final userId = _currentKit['user_id'] ?? 'public';
      final kitId = _currentKit['id'];
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = 'kits/$userId/$kitId/$timestamp.jpg';

      // 2. Upload to Supabase Storage bucket 'kit-assets'
      if (kIsWeb) {
        final bytes = await photo.readAsBytes();
        await _supabase.storage.from('kit-assets').uploadBinary(storagePath, bytes);
      } else {
        final file = File(photo.path);
        await _supabase.storage.from('kit-assets').upload(storagePath, file);
      }

      setState(() {
        _lastUploadedImagePath = storagePath;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo uploaded successfully to kit-assets!')),
        );
      }

      // 3. Trigger AI Scan analysis with the real storage path
      await _runAnalyze(storagePath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload/Scan Error: $e')),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _runAnalyze(String imagePath) async {
    try {
      final scanId = 'scan_${DateTime.now().millisecondsSinceEpoch}';
      final result = await _apiService.analyzeKit(
        kitId: _currentKit['id'],
        scanId: scanId,
        imagePath: imagePath,
        referenceObject: _currentKit['reference_object'] ?? 'credit_card',
      );

      await _supabase.from('scans').insert({
        'id': scanId,
        'kit_id': _currentKit['id'],
        'user_id': _currentKit['user_id'],
        'raw_image_path': imagePath,
        'ai_model': result['ai_model'],
        'latency_ms': result['latency_ms'],
        'status': result['status'],
        'raw_json': result,
      });

      final detectedParts = result['detected_parts'] as List;
      for (var part in detectedParts) {
        await _supabase.from('detected_parts').insert({
          'scan_id': scanId,
          'kit_id': _currentKit['id'],
          'label': part['label'],
          'category': part['category'],
          'detected_qty': part['detected_qty'],
          'confidence': part['confidence'],
          'bbox_json': part['bbox_json'],
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI Analysis Complete & Saved!')),
        );
      }

      await _runComputeDiff();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analyze Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _runComputeDiff() async {
    setState(() => _isLoading = true);
    try {
      final diff = await _apiService.computeDiff(kitId: _currentKit['id']);
      setState(() {
        _diffResult = diff;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Compute Diff Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentKit['title'] ?? 'Kit Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit Kit',
            onPressed: _isLoading ? null : _editKit,
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Delete Kit',
            onPressed: _isLoading ? null : _deleteKit,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Category: ${_currentKit['category'] ?? 'N/A'}',
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 8),
                          Text('Status: ${_currentKit['status'] ?? 'Active'}',
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 8),
                          Text('Reference: ${_currentKit['reference_object'] ?? 'credit_card'}',
                              style: const TextStyle(fontSize: 14, color: Colors.grey)),
                          if (_lastUploadedImagePath != null) ...[
                            const SizedBox(height: 8),
                            Text('Last Scan: ${_lastUploadedImagePath!}',
                                style: const TextStyle(fontSize: 12, color: Colors.blue)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Bill of Materials (BOM)',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.add_circle, color: Colors.deepOrange),
                            tooltip: 'Add BOM Item',
                            onPressed: _openAddBomDialog,
                          ),
                          ElevatedButton.icon(
                            onPressed: _captureAndUploadPhoto,
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Capture & Scan'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _bomItems.isEmpty
                      ? const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Center(
                              child: Text('No BOM items found. Tap `+` to add parts.'),
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _bomItems.length,
                          itemBuilder: (context, index) {
                            final item = _bomItems[index];
                            return Card(
                              child: ListTile(
                                leading: const Icon(Icons.build, color: Colors.deepOrange),
                                title: Text(item['part_name'] ?? 'Part',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Code: ${item['part_code']} • Category: ${item['category']}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Chip(label: Text('Req: ${item['required_qty']}')),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                                      onPressed: () => _deleteBomItem(item['id']),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                  if (_diffResult != null) ...[
                    const SizedBox(height: 25),
                    const Text('Scan vs BOM Diff Results',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepOrange)),
                    const SizedBox(height: 10),
                    ...((_diffResult!['diff'] as List).map((d) {
                      Color statusColor = Colors.green;
                      if (d['status'] == 'missing') statusColor = Colors.red;
                      if (d['status'] == 'extra') statusColor = Colors.orange;

                      return Card(
                        color: statusColor.withOpacity(0.05),
                        child: ListTile(
                          title: Text(d['part_name']),
                          subtitle: Text(
                              'Required: ${d['required_qty']} | Actual: ${d['actual_qty']}'),
                          trailing: Chip(
                            label: Text(d['status'].toUpperCase(),
                                style: const TextStyle(color: Colors.white)),
                            backgroundColor: statusColor,
                          ),
                        ),
                      );
                    })),
                  ],
                ],
              ),
            ),
    );
  }
}
