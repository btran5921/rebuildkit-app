import 'package:supabase_flutter/supabase_flutter.dart';

class ApiService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Calls the /analyze-kit Edge Function to process scan image and get detections
  Future<Map<String, dynamic>> analyzeKit({
    required String kitId,
    required String scanId,
    required String imagePath,
    String referenceObject = 'credit_card',
  }) async {
    final response = await _supabase.functions.invoke(
      'analyze-kit',
      body: {
        'kit_id': kitId,
        'scan_id': scanId,
        'image_path': imagePath,
        'reference_object': referenceObject,
      },
    );

    if (response.status >= 400) {
      throw Exception('Failed to analyze kit: ${response.data}');
    }

    return Map<String, dynamic>.from(response.data);
  }

  /// Calls the /compute-diff Edge Function to get missing/extra/complete parts
  Future<Map<String, dynamic>> computeDiff({
    required String kitId,
  }) async {
    final response = await _supabase.functions.invoke(
      'compute-diff',
      body: {
        'kit_id': kitId,
      },
    );

    if (response.status >= 400) {
      throw Exception('Failed to compute diff: ${response.data}');
    }

    return Map<String, dynamic>.from(response.data);
  }
}
