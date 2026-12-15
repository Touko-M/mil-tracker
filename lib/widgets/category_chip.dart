import 'package:material_ui/material_ui.dart';

import '../data/aircraft_types.dart';
import 'category_icon.dart';
import 'category_style.dart';

/// Small coloured, non-interactive badge showing a category.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.category});

  final AircraftCategory category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          CategoryIcon(category, size: 16),
          Text(
            category.label,
            style: TextStyle(
              color: category.color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
