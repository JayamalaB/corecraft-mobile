import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/friendly_error.dart';

/// ID document types a partner can add (same list and words as the server and the admin
/// panel; "id_proof" is "Other ID proof" in the panel).
const kDocumentTypes = <String, String>{
  'aadhaar': 'Aadhaar card',
  'pan': 'PAN card',
  'voter_id': 'Voter ID',
  'driving_licence': 'Driving licence',
  'passport': 'Passport',
  'id_proof': 'Other ID proof',
  'address_proof': 'Address proof',
  'skill_certificate': 'Skill certificate',
  'other': 'Other document',
};

/// Same limit as the admin panel's form ("up to 5 MB each").
const kMaxFileBytes = 5 * 1024 * 1024;

/// A picked photo, ready to send.
class PickedFile {
  const PickedFile(this.bytes, this.contentType);

  final Uint8List bytes;
  final String contentType;
}

/// What the file really is, from its first bytes (JPG, PNG, WebP, PDF), or null.
String? fileTypeOf(Uint8List bytes) {
  bool starts(List<int> sig) => bytes.length >= sig.length && [for (var i = 0; i < sig.length; i++) bytes[i] == sig[i]].every((ok) => ok);
  if (starts([0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (starts([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) return 'image/png';
  if (starts([0x25, 0x50, 0x44, 0x46, 0x2d])) return 'application/pdf';
  if (starts([0x52, 0x49, 0x46, 0x46]) && bytes.length >= 12 && String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  return null;
}

/// Asks "Take a photo" or "Choose from gallery", then reads the photo. The photo is made
/// smaller on the phone (max 2000 px, good quality), so it stays well under 5 MB and
/// uploads quickly on slow networks. Returns null when cancelled; shows a message when the
/// file can't be used.
Future<PickedFile?> pickDocumentPhoto(BuildContext context, {required String title}) async {
  final messenger = ScaffoldMessenger.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              title,
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Keep the whole card in the photo, with the number clearly readable.',
              style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: AppColors.secondary),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: AppColors.secondary),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    ),
  );
  if (source == null) return null;

  final XFile? file;
  try {
    file = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
  } on Exception {
    messenger.showSnackBar(const SnackBar(content: Text('Could not open the camera or gallery on this phone')));
    return null;
  }
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final type = fileTypeOf(bytes);
  if (type == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Please choose a JPG or PNG photo')));
    return null;
  }
  if (bytes.length > kMaxFileBytes) {
    messenger.showSnackBar(const SnackBar(content: Text('The photo is too big. The limit is 5 MB.')));
    return null;
  }
  return PickedFile(bytes, type);
}

/// Calls for the partner's documents (POST /professional/documents…).
class DocumentsApi {
  const DocumentsApi(this._dio);

  final Dio _dio;

  /// Adds a document (type + number), waiting for approval. Returns an error message, or null.
  Future<String?> add(String docType, String number) async {
    try {
      await _dio.post<Map<String, dynamic>>('/professional/documents', data: {'docType': docType, 'number': number.trim()});
      return null;
    } on DioException catch (e) {
      return friendlyError(e, 'Could not add the document. Please try again.');
    }
  }

  /// Sends the photo of one document; [onProgress] gets 0.0 … 1.0. Returns an error
  /// message, or null when it worked (the document is then "Under verification").
  Future<String?> uploadFile(String docType, PickedFile file, {void Function(double)? onProgress}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/professional/documents/$docType/file',
        data: Stream.fromIterable([file.bytes]),
        options: Options(
          contentType: file.contentType,
          headers: {Headers.contentLengthHeader: file.bytes.length},
          // Photos can take a while on a slow network.
          sendTimeout: const Duration(minutes: 2),
        ),
        onSendProgress: onProgress == null ? null : (sent, total) => onProgress(total <= 0 ? 0 : sent / total),
      );
      return null;
    } on DioException catch (e) {
      return friendlyError(e, 'Could not upload the photo. Please try again.');
    }
  }
}
