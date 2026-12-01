import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

const kBrandColor = Color(0xFF0084FF);

/// Round avatar with initials fallback and an optional online dot.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.size = 44, this.online = false});

  final String name;
  final String? url;
  final double size;
  final bool online;

  static const _palette = [
    Color(0xFF0084FF),
    Color(0xFF44BEC7),
    Color(0xFFFFC300),
    Color(0xFFFA3C4C),
    Color(0xFFD696BB),
    Color(0xFF6E48AA),
    Color(0xFF13CF13),
    Color(0xFFFF7E29),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initials = trimmed.isEmpty
        ? '?'
        : trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
    final color = _palette[trimmed.hashCode.abs() % _palette.length];
    final hasUrl = url != null && url!.isNotEmpty;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: color,
            foregroundImage: hasUrl ? NetworkImage(url!) : null,
            onForegroundImageError: hasUrl ? (_, _) {} : null,
            child: Text(
              initials,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: size * 0.36),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: const Color(0xFF31A24C),
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centered message with an optional retry button, for empty and error states.
class InfoState extends StatelessWidget {
  const InfoState({super.key, required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: muted),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Thử lại')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Thin banner shown while the realtime connection is down.
class OfflineBar extends StatelessWidget {
  const OfflineBar({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        'Đang kết nối lại…',
        textAlign: TextAlign.center,
        style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
      ),
    );
  }
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(error.toString())));
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Time shown in the conversation list: 14:05, T3, 12/11.
String formatListTime(DateTime t) {
  final now = DateTime.now();
  if (_sameDay(t, now)) return DateFormat('HH:mm').format(t);
  if (now.difference(t).inDays < 7) {
    const days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return days[t.weekday - 1];
  }
  return DateFormat('dd/MM').format(t);
}

/// Separator label between groups of messages.
String formatDayTime(DateTime t) {
  final now = DateTime.now();
  final time = DateFormat('HH:mm').format(t);
  if (_sameDay(t, now)) return time;
  if (_sameDay(t, now.subtract(const Duration(days: 1)))) return 'Hôm qua $time';
  return '${DateFormat('dd/MM/yyyy').format(t)} $time';
}

/// "Hoạt động 5 phút trước".
String formatLastSeen(DateTime? t) {
  if (t == null) return 'Không hoạt động';
  final diff = DateTime.now().difference(t);
  if (diff.inMinutes < 1) return 'Hoạt động vừa xong';
  if (diff.inMinutes < 60) return 'Hoạt động ${diff.inMinutes} phút trước';
  if (diff.inHours < 24) return 'Hoạt động ${diff.inHours} giờ trước';
  if (diff.inDays < 7) return 'Hoạt động ${diff.inDays} ngày trước';
  return 'Hoạt động ${DateFormat('dd/MM').format(t)}';
}
