import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// An image chosen on the device, ready to upload.
class PickedImage {
  const PickedImage({required this.name, required this.bytes, this.mimeType});

  final String name;
  final Uint8List bytes;
  final String? mimeType;
}

/// Camera / gallery access behind an interface so screens can be tested
/// without the platform plugin.
abstract class ImageSourcePicker {
  /// Null when the user cancels.
  Future<PickedImage?> pick({required bool camera});
}

/// Real picker: on Android 13+ the gallery opens the system photo picker,
/// which needs no storage permission. The camera asks for `CAMERA`.
class DeviceImagePicker implements ImageSourcePicker {
  DeviceImagePicker({this.maxDimension = 1024, this.quality = 85});

  /// Avatars do not need more; keeps uploads small.
  final double maxDimension;
  final int quality;

  final ImagePicker _picker = ImagePicker();

  /// Call once at startup.
  static void useSystemPhotoPicker() {
    final platform = ImagePickerPlatform.instance;
    if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
  }

  @override
  Future<PickedImage?> pick({required bool camera}) async {
    final file = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: maxDimension,
      maxHeight: maxDimension,
      imageQuality: quality,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file == null) return null;
    return PickedImage(name: file.name, bytes: await file.readAsBytes(), mimeType: file.mimeType);
  }
}
