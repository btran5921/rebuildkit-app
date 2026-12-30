import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/api_service.dart';
import 'kit_form_screen.dart';

class KitDetailScreen extends StatefulWidget {
  final Map<String, dynamic> kit;

  const KitDetailScreen({super.key, required this.kit});

  @override
  State<KitDetailScreen> createState() => _KitDetailScreenState();
}

class _KitDetailScreenState extends State<KitDetailScreen> {
  final ApiService _apiService = ApiService();
  final SupabaseClient _supabase = Supabase.instance.client;

  late Map<String, dynamic> _currentKit;
  bool _isLoading = false;
  List<Map<String, dynamic>> _bomItems = [];
  Map<String, dynamic>? _diffResult;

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
          .eq('kit_id', _currentKit['id']);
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

  Future<void> _editKit() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KitFormScreen(kit: _currentKit),
      ),
    );

    if (updated == true) {
      // Refresh kit details from database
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
          Navigator.pop(context, true); // Return true to refresh list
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

  Future<void> _runAnalyze() async {
    setState(() => _isLoading = true);
    try {
      final scanId = 'scan_${DateTime.now().millisecondsSinceEpoch}';
      final result = await _apiService.analyzeKit(
        kitId: _currentKit['id'],
        scanId: scanId,
        imagePath: 'kits/${_currentKit['id']}/sample.jpg',
      );

      // Save scan to database for diff computation
      await _supabase.from('scans').insert({
        'id': scanId,
        'kit_id': _currentKit['id'],
        'user_id': _currentKit['user_id'],
        'raw_image_path': 'kits/${_currentKit['id']}/sample.jpg',
        'ai_model': result['ai_model'],
        'latency_ms': result['latency_ms'],
        'status': result['status'],
        'raw_json': result,
      });

      // Insert detected parts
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

      // Automatically compute diff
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
                      ElevatedButton.icon(
                        onPressed: _runAnalyze,
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Run AI Scan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _bomItems.isEmpty
                      ? const Text('No BOM items found for this kit.')
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _bomItems.length,
                          itemBuilder: (context, index) {
                            final item = _bomItems[index];
                            return ListTile(
                              leading: const Icon(Icons.build),
                              title: Text(item['part_name'] ?? 'Part'),
                              subtitle: Text('Code: ${item['part_code']}'),
                              trailing: Text(
                                  'Required: ${item['required_qty']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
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
