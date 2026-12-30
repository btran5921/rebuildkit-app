# ReBuildKit - API Contract & Backend Reference

Welcome team! This document serves as the official integration contract for Supabase, Edge Functions, and database schemas for `rebuildkit-app`.

---

## 1. Supabase Configuration (Flutter App)

Initialize Supabase in your Flutter app (`main.dart`):

```dart
await Supabase.initialize(
  url: 'https://xggnhheljfbuqagopgvd.supabase.co',
  anonKey: 'sb_publishable_teKXNseUTIryJKYrFWFluA_XChCfWm_',
);
```

---

## 2. Core Database Tables

- **`kits`**: `id`, `user_id`, `title`, `category`, `status`, `reference_object`, `created_at`
- **`bom_items`**: `id`, `kit_id`, `part_code`, `part_name`, `category`, `required_qty`, `spec_note`, `source`
- **`scans`**: `id`, `kit_id`, `user_id`, `raw_image_path`, `cutout_image_path`, `ai_model`, `latency_ms`, `status`, `raw_json`
- **`detected_parts`**: `id`, `scan_id`, `kit_id`, `matched_bom_id`, `label`, `category`, `detected_qty`, `confidence`, `user_verified_qty`, `bbox_json`
- **`manual_uploads`**: `id`, `kit_id`, `storage_path`, `page_count`, `parse_status`, `parsed_at`

---

## 3. Deno Edge Functions Contracts

### A. `/analyze-kit`
- **Endpoint**: `POST /functions/v1/analyze-kit`
- **Request Body**:
  ```json
  {
    "kit_id": "uuid-string",
    "scan_id": "uuid-string",
    "image_path": "kits/sample.jpg",
    "reference_object": "credit_card"
  }
  ```
- **Response Body**:
  ```json
  {
    "scan_id": "uuid-string",
    "kit_id": "uuid-string",
    "signed_image_url": "https://...",
    "ai_model": "mock-stub-v1",
    "latency_ms": 142,
    "status": "completed",
    "detected_parts": [
      {
        "label": "M4x20 Hex Screw",
        "category": "Fasteners",
        "detected_qty": 4,
        "confidence": 0.98,
        "bbox_json": { "ymin": 100, "xmin": 150, "ymax": 200, "xmax": 250 }
      }
    ]
  }
  ```

### B. `/compute-diff`
- **Endpoint**: `POST /functions/v1/compute-diff`
- **Request Body**:
  ```json
  {
    "kit_id": "uuid-string"
  }
  ```
  - **Response Body**:
  ```json
  {
    "kit_id": "uuid-string",
    "diff": [
      {
        "bom_id": "uuid-string",
        "part_code": "SCR-M4-20",
        "part_name": "M4x20 Hex Screw",
        "required_qty": 4,
        "actual_qty": 4,
        "delta": 0,
        "status": "complete"
      }
    ]
  }
  ```

---

## 4. Edge Function Secrets Management

Private AI / segmentation keys must never be committed to GitHub. Set them on Supabase CLI:

```bash
supabase secrets set AI_API_KEY=your_secret_key_here
```
