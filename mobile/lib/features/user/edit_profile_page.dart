import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import '../auth/auth_controller.dart';
import '../file/upload_service.dart';
import 'image_source_picker.dart';

/// Edit profile (UI-GUIDE §4.9): avatar 96 with a camera button, display
/// name, and a Save button that is enabled only when something changed.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, this.picker});

  /// Defaults to the device camera / photo picker.
  final ImageSourcePicker? picker;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final AppUser _initial = context.read<AuthController>().me!;
  late final _name = TextEditingController(text: _initial.displayName);
  late final ImageSourcePicker _picker = widget.picker ?? DeviceImagePicker();

  /// New photo chosen but not saved yet.
  PickedImage? _picked;

  /// The current photo will be removed on save.
  bool _removed = false;

  bool _saving = false;

  /// 0…1 while the photo uploads.
  double? _progress;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _hadAvatar => (_initial.avatarObjectKey ?? '').isNotEmpty;
  bool get _showsAvatar => _picked != null || (_hadAvatar && !_removed);

  bool get _changed =>
      _name.text.trim() != _initial.displayName.trim() || _picked != null || (_removed && _hadAvatar);

  bool get _nameValid {
    final t = _name.text.trim();
    return t.isNotEmpty && t.length <= 100;
  }

  void _chooseSource() {
    AppBottomSheet.show(
      context,
      title: 'Ảnh đại diện',
      actions: [
        AppSheetAction(icon: Icons.photo_camera_outlined, label: 'Chụp ảnh', onTap: () => _pick(camera: true)),
        AppSheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Chọn từ thư viện',
          onTap: () => _pick(camera: false),
        ),
        if (_showsAvatar)
          AppSheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'Gỡ ảnh',
            danger: true,
            onTap: () => setState(() {
              _picked = null;
              _removed = true;
            }),
          ),
      ],
    );
  }

  Future<void> _pick({required bool camera}) async {
    try {
      final image = await _picker.pick(camera: camera);
      if (image == null || !mounted) return;
      // Same checks as the upload, so the user hears about a bad file now.
      UploadService.validate(image.mimeType ?? UploadService.mimeTypeFor(image.name), image.bytes.length);
      setState(() {
        _picked = image;
        _removed = false;
      });
    } catch (e) {
      if (!mounted) return;
      AppSnack.show(
        context,
        friendlyError(e) == kGenericError
            ? (camera ? 'Không mở được máy ảnh.' : 'Không mở được thư viện ảnh.')
            : friendlyError(e),
      );
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || !_changed) return;
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthController>();
    final uploads = context.read<UploadService>();
    setState(() => _saving = true);
    try {
      var avatarKey = _initial.avatarObjectKey ?? '';
      final picked = _picked;
      if (picked != null) {
        setState(() => _progress = 0);
        final file = await uploads.upload(
          fileName: picked.name,
          bytes: picked.bytes,
          mimeType: picked.mimeType,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        avatarKey = file.objectKey;
      } else if (_removed) {
        avatarKey = '';
      }
      await auth.updateProfile(displayName: _name.text, avatarObjectKey: avatarKey);
      if (!mounted) return;
      AppSnack.show(context, 'Đã lưu hồ sơ.');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, e);
      setState(() {
        _saving = false;
        _progress = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final me = context.watch<AuthController>().me ?? _initial;
    final previewName = _name.text.trim().isEmpty ? me.displayName : _name.text;

    return Scaffold(
      appBar: AppBar(title: const Text('Sửa hồ sơ')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: _AvatarEditor(
                        name: previewName,
                        url: _picked == null && !_removed ? me.avatarUrl : null,
                        image: _picked == null ? null : MemoryImage(_picked!.bytes),
                        onTap: _saving ? null : _chooseSource,
                        onImageError: context.read<AuthController>().reloadMe,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '@${me.username}',
                      textAlign: TextAlign.center,
                      style: AppText.bodySmall.copyWith(color: c.textSecondary),
                    ),
                    SizedBox(
                      height: AppSpacing.xl,
                      child: _progress == null
                          ? null
                          : Center(
                              child: Text(
                                'Đang tải ảnh lên… ${(_progress! * 100).round()}%',
                                style: AppText.caption.copyWith(color: c.primary),
                              ),
                            ),
                    ),
                    AppTextField(
                      controller: _name,
                      hint: 'Tên hiển thị',
                      icon: Icons.badge_outlined,
                      helper: 'Tên mọi người nhìn thấy, tối đa 100 ký tự',
                      maxLength: 100,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tên hiển thị' : null,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      label: 'Lưu',
                      loading: _saving,
                      onPressed: _changed && _nameValid ? _save : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar 96 with a small camera button on its corner.
class _AvatarEditor extends StatelessWidget {
  const _AvatarEditor({required this.name, this.url, this.image, this.onTap, this.onImageError});

  final String name;
  final String? url;
  final ImageProvider? image;
  final VoidCallback? onTap;
  final VoidCallback? onImageError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: 'Đổi ảnh đại diện',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 104,
          child: Stack(
            children: [
              Positioned(
                left: 4,
                top: 4,
                child: AppAvatar(name: name, url: url, image: image, size: 96, onImageError: onImageError),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Tooltip(
                  message: 'Đổi ảnh đại diện',
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.bg, width: 3),
                    ),
                    child: Icon(Icons.photo_camera_rounded, size: 18, color: c.onPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
