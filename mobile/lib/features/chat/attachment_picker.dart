import 'package:file_picker/file_picker.dart';

import '../user/image_source_picker.dart';

/// Extensions the backend accepts (`UploadFileRequest.ALLOWED_MIME_TYPES`).
const kAttachmentExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'pdf', 'txt', 'zip'];

/// `IMAGE` for pictures, `FILE` for everything else (the backend checks the
/// type against the stored MIME type).
String attachmentTypeFor(String? mimeType) =>
    (mimeType ?? '').toLowerCase().startsWith('image/') ? 'IMAGE' : 'FILE';

/// Where attachments come from; tests use a fake.
abstract class AttachmentPicker {
  /// A photo from the gallery or the camera; null when cancelled.
  Future<PickedImage?> pickImage({required bool camera});

  /// Any allowed file; null when cancelled.
  Future<PickedImage?> pickFile();
}

class DeviceAttachmentPicker implements AttachmentPicker {
  DeviceAttachmentPicker({ImageSourcePicker? images})
      // Chat photos keep more detail than avatars.
      : _images = images ?? DeviceImagePicker(maxDimension: 2048, quality: 85);

  final ImageSourcePicker _images;

  @override
  Future<PickedImage?> pickImage({required bool camera}) => _images.pick(camera: camera);

  @override
  Future<PickedImage?> pickFile() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kAttachmentExtensions);
    if (file == null) return null;
    return PickedImage(name: file.name, bytes: await file.readAsBytes(), mimeType: file.xFile.mimeType);
  }
}
