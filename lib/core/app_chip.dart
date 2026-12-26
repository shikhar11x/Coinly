import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Pill-shaped choice chip with fixed, always-readable colours.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final bg = selected
        ? (dark ? const Color(0xFF1F4D3A) : const Color(0xFFDDF5E8))
        : (dark ? const Color(0xFF1B2420) : Colors.white);
    final fg = selected
        ? (dark ? Colors.white : const Color(0xFF0B5D3B))
        : (dark ? const Color(0xFFE6ECE8) : const Color(0xFF17201C));
    final border = selected
        ? AppColors.green
        : (dark ? const Color(0xFF2A3530) : const Color(0xFFE4E9EC));

    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: iconColor ?? fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}