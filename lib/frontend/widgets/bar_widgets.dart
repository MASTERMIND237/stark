part of '../app.dart';

class _ProductImage extends StatelessWidget {
  const _ProductImage({
    required this.data,
    this.icon = Icons.local_drink_outlined,
    this.iconColor = orange,
    this.fit = BoxFit.cover,
  });
  final String? data;
  final IconData icon;
  final Color iconColor;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final value = data;
    final separator = value?.indexOf(',') ?? -1;
    if (value != null && separator >= 0) {
      try {
        return Image.memory(
          base64Decode(value.substring(separator + 1)),
          fit: fit,
          errorBuilder: (_, _, _) => _placeholder(),
        );
      } catch (_) {
        return _placeholder();
      }
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
    color: surfaceSecondary,
    alignment: Alignment.center,
    child: Icon(icon, color: iconColor, size: 34),
  );
}

enum _NoticeKind { info, success, warning, error }

String _formatCommandNumber(Object? value) {
  final number = int.tryParse('$value');
  return number == null ? '$value' : number.toString().padLeft(2, '0');
}

OverlayEntry? _activeNotice;
Timer? _activeNoticeTimer;

void _dismissNotice() {
  _activeNoticeTimer?.cancel();
  _activeNoticeTimer = null;
  _activeNotice?.remove();
  _activeNotice = null;
}

void _showNotice(
  BuildContext context,
  String message, {
  _NoticeKind kind = _NoticeKind.info,
  Duration? duration,
  SnackBarAction? action,
}) {
  _dismissNotice();
  final (background, foreground, outline) = switch (kind) {
    _NoticeKind.info => (informationTint, information, const Color(0xFFC9D8F5)),
    _NoticeKind.success => (successTint, success, const Color(0xFFB9D8C5)),
    _NoticeKind.warning => (warningTint, warning, const Color(0xFFE6D4B5)),
    _NoticeKind.error => (dangerTint, danger, const Color(0xFFEBC6C6)),
  };
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) {
      final width = (MediaQuery.sizeOf(overlayContext).width - 32).clamp(
        240.0,
        420.0,
      );
      return Positioned(
        top: 16,
        right: 16,
        child: SafeArea(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: width,
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: outline),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(message, style: TextStyle(color: foreground)),
                  ),
                  if (action != null) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        _dismissNotice();
                        action.onPressed();
                      },
                      style: action.label.toLowerCase() == 'annuler'
                          ? TextButton.styleFrom(
                              foregroundColor: const Color(0xFF895858),
                              backgroundColor: const Color(0xFFF1DEDE),
                              side: const BorderSide(
                                color: Color(0xFFDC2626),
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            )
                          : TextButton.styleFrom(foregroundColor: foreground),
                      child: Text(action.label),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  _activeNotice = entry;
  overlay.insert(entry);
  _activeNoticeTimer = Timer(duration ?? const Duration(seconds: 4), () {
    if (identical(_activeNotice, entry)) _dismissNotice();
  });
}

ButtonStyle get _cancelButtonStyle => ButtonStyle(
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.hovered) ? danger : const Color(0xFFF87171),
  ),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.hovered)
        ? const Color(0xFFF5E6E6)
        : const Color(0xFFFFF2F2),
  ),
  side: WidgetStateProperty.resolveWith(
    (states) => BorderSide(
      color: states.contains(WidgetState.hovered)
          ? const Color(0xFFE5BABA)
          : const Color(0xFFF5E6E6),
    ),
  ),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  ),
);

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEFE8),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: orange, size: 20),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
              ),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.action,
    required this.onTap,
  });
  final String title;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
      ),
      TextButton(
        onPressed: onTap,
        child: Text(
          action,
          style: const TextStyle(color: orange, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class _Products extends StatelessWidget {
  const _Products({required this.api});
  final StarkApiClient api;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: api.products(),
    builder: (_, s) {
      if (s.connectionState == ConnectionState.waiting) return const _Loading();
      if (s.hasError) return _Error(message: s.error.toString());
      return LayoutBuilder(
        builder: (_, constraints) {
          final columns = constraints.maxWidth >= 800
              ? 6
              : constraints.maxWidth >= 500
              ? 4
              : 2;
          return GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1,
            children: [
              for (final p in s.data!.take(6))
                Card(
                  margin: EdgeInsets.zero,
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: Color(0xFFE7E7E7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(cardRadius),
                          ),
                          child: SizedBox.expand(
                            child: _ProductImage(
                              data: p['imageData'] as String?,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${p['category']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${p['stockQuantity']} ${p['stockUnit']} en stock',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      );
    },
  );
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE7E7E7)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const _Surface(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: CircularProgressIndicator(color: orange)),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Text(message, style: const TextStyle(color: muted)),
    ),
  );
}

class _Error extends StatelessWidget {
  const _Error({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(message, style: const TextStyle(color: danger)),
    ),
  );
}
