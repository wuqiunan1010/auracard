import 'package:material_ui/material_ui.dart';

class CardPanel extends StatelessWidget {
  const CardPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.bleedChild = false,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final bool bleedChild;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: colors.onSurface.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: colors.onSurface.withValues(alpha: 0.025),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: colors.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: bleedChild
              ? const EdgeInsets.only(top: 15, bottom: 15)
              : const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: bleedChild
                    ? const EdgeInsets.symmetric(horizontal: 15)
                    : EdgeInsets.zero,
                child: Row(
                  children: [
                    Icon(icon, size: 19, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

String formatCardNumber(num value) {
  if (value is int || value == value.roundToDouble()) {
    return value.round().toString();
  }
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}
