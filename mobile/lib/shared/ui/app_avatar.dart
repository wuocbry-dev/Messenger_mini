import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Round avatar: the photo when there is one, otherwise initials on a color
/// picked from the name. Optional online dot (25% of the diameter).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.url,
    this.size = 48,
    this.online = false,
    this.ringColor,
    this.image,
    this.onImageError,
  });

  final String name;

  /// Presigned avatar URL from the backend. Short-lived: never stored.
  final String? url;
  final double size;
  final bool online;

  /// Border around the online dot; defaults to the surface color.
  final Color? ringColor;

  /// Local picture (e.g. a photo picked but not saved yet); wins over [url].
  final ImageProvider? image;

  /// Called after a frame when the photo fails to load, so the owner can
  /// fetch a fresh URL (presigned URLs expire). Owners should throttle.
  final VoidCallback? onImageError;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final picked = parts.length == 1 ? [parts.first] : [parts.first, parts.last];
    return picked.map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  /// Stable across runs and platforms (unlike `String.hashCode`).
  static int colorIndex(String name, int count) {
    var h = 0;
    for (final r in name.trim().toLowerCase().runes) {
      h = (h * 31 + r) & 0x7fffffff;
    }
    return h % count;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = c.avatarPalette[colorIndex(name, c.avatarPalette.length)];
    final provider = image ?? (url != null && url!.isNotEmpty ? NetworkImage(url!) : null);
    final fallback = Container(
      color: bg,
      alignment: Alignment.center,
      child: ExcludeSemantics(
        child: Text(
          initials(name),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: AppText.subtitle.copyWith(color: c.onPrimary, fontSize: size * 0.38, height: 1),
        ),
      ),
    );
    final dot = (size * 0.25).clamp(8.0, 30.0);

    return Semantics(
      label: online ? '$name, đang hoạt động' : name,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipOval(
              child: SizedBox.square(
                dimension: size,
                child: provider == null
                    ? fallback
                    : Image(
                        image: provider,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) {
                          final report = onImageError;
                          if (report != null) WidgetsBinding.instance.addPostFrameCallback((_) => report());
                          return fallback;
                        },
                        loadingBuilder: (_, child, progress) => progress == null ? child : fallback,
                      ),
              ),
            ),
            if (online)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: c.online,
                    shape: BoxShape.circle,
                    border: Border.all(color: ringColor ?? c.surface, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Two overlapping avatars for a group conversation.
class AppGroupAvatar extends StatelessWidget {
  const AppGroupAvatar({
    super.key,
    required this.names,
    this.urls = const [],
    this.size = 48,
    this.online = false,
    this.ringColor,
    this.onImageError,
  });

  final List<String> names;
  final List<String?> urls;
  final double size;
  final bool online;
  final Color? ringColor;
  final VoidCallback? onImageError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ring = ringColor ?? c.surface;
    final inner = size * 0.62;
    String nameAt(int i) => i < names.length ? names[i] : '';
    String? urlAt(int i) => i < urls.length ? urls[i] : null;

    return Semantics(
      label: 'Nhóm: ${names.join(', ')}',
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: 0,
              right: 0,
              child: ExcludeSemantics(
                child: AppAvatar(name: nameAt(1), url: urlAt(1), size: inner, onImageError: onImageError),
              ),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
                child: ExcludeSemantics(
                  child: AppAvatar(name: nameAt(0), url: urlAt(0), size: inner - 4, onImageError: onImageError),
                ),
              ),
            ),
            if (online)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: size * 0.25,
                  height: size * 0.25,
                  decoration: BoxDecoration(
                    color: c.online,
                    shape: BoxShape.circle,
                    border: Border.all(color: ring, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
