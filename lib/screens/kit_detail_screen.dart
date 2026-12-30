import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/api_service.dart';

class KitDetailScreen extends StatefulWidget {
  final Map<String, dynamic> kit;

  const KitDetailScreen({super.key, required this.kit});

  @override
  State<KitDetailScreen> createState() => _KitDetailScreenState();
}

class _KitDetailScreenState extends State<KitDetailScreen> {
  final ApiService _apiService = ApiService();
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _isLoading = false;
  List<Map<String, dynamic>> _bomItems = [];
  Map<String, dynamic>? _diffResult;

  @override
  void initState() {
    super.initState();
    _fetchBomItems();
  }

  Future<void> _fetchBomItems() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('bom_items')
          .select()
          .eq('kit_id', widget.kit['id']);
      setState(() {
        _bomItems = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching BOM: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _runAnalyze() async {
    setState(() => _isLoading = true);
    try {
      final scanId = 'scan_${DateTime.now().millisecondsSinceEpoch}';
      final result = await _apiService.analyzeKit(
        kitId: widget.kit['id'],
        scanId: scanId,
        imagePath: 'kits/${widget.kit['id']}/sample.jpg',
      );

      // Save scan to database for diff computation
      await _supabase.from('scans').insert({
        'id': scanId,
        'kit_id': widget.kit['id'],
        'user_id': widget.kit['user_id'],
        'raw_image_path': 'kits/${widget.kit['id']}/sample.jpg',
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
          'kit_id': widget.kit['id'],
          'label': part['label'],
          'category': part['category'],
          'detected_qty': part['detected_qty'],
          'confidence': part['confidence'],
          'bbox_json': part['bbox_json'],
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI Analysis Complete & Saved!')),
      );

      // Automatically compute diff
      await _runComputeDiff();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analyze Error: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _runComputeDiff() async {
    setState(() => _isLoading = true);
    try {
      final diff = await _apiService.computeDiff(kitId: widget.kit['id']);
      setState(() {
        _diffResult = diff;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Compute Diff Error: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.kit['title'] ?? 'Kit Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt),
            tooltip: 'Run AI Scan Analyze',
            onPressed: _isLoading ? null : _runAnalyze,
          ),
          IconButton(
            icon: const Icon(Icons.difference),
            tooltip: 'Compute Diff',
            onPressed: _isLoading ? null : _runComputeDiff,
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
                          Text('Category: ${widget.kit['category'] ?? 'N/A'}',
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 8),
                          Text('Status: ${widget.kit['status'] ?? 'Draft'}',
                              style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Bill of Materials (BOM)',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
