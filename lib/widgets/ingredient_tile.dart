import 'package:flutter/material.dart';

import '../models/pantry_items.dart';

const List<String> _monthAbbreviations = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Dec 5", or "Dec 5, 2027" when the date is not in the current year.
String formatShortDate(DateTime date, [DateTime? today]) {
  final now = today ?? DateTime.now();
  final monthDay = '${_monthAbbreviations[date.month - 1]} ${date.day}';
  return date.year == now.year ? monthDay : '$monthDay, ${date.year}';
}

/// How long a card must be held before it can be dragged.
const Duration kPickUpDelay = Duration(milliseconds: 250);

class IngredientTile extends StatelessWidget {
  final PantryItem item;

  /// Called when the card is tapped (rather than dragged).
  final VoidCallback? onTap;

  const IngredientTile({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Long-press (briefly) to pick a card up. A quick swipe is left for the
    // shelf, so it scrolls instead of grabbing whichever card is under the
    // finger.
    return LongPressDraggable<PantryItem>(
      data: item,
      delay: kPickUpDelay,

      // This is what follows the user's finger while dragging.
      feedback: Material(
        color: Colors.transparent,
        child: Transform.rotate(
          angle: -0.05,
          child: IngredientCard(
            item: item,
            isDragging: true,
          ),
        ),
      ),

      // This stays behind while the item is being dragged.
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: IngredientCard(
          item: item,
        ),
      ),

      // Normal appearance of the ingredient. A tap opens the editor; a
      // press-and-hold is picked up by the LongPressDraggable above.
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          onTap: onTap,
          child: IngredientCard(
            item: item,
          ),
        ),
      ),
    );
  }
}

class IngredientCard extends StatelessWidget {
  final PantryItem item;
  final bool isDragging;

  const IngredientCard({
    super.key,
    required this.item,
    this.isDragging = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 90,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: isDragging
            ? Border.all(color: Colors.black.withValues(alpha: 0.15))
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDragging ? 0.22 : 0.08),
            blurRadius: isDragging ? 14 : 4,
            offset: Offset(0, isDragging ? 8 : 3),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIngredientImage(),
              const SizedBox(height: 8),
              Text(
                item.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (item.inFridge && item.expirationDate != null) ...[
                const SizedBox(height: 6),
                ExpirationBadge(item: item),
              ],
            ],
          ),

          // Drag handle: tells the user this card can be picked up.
          Positioned(
            top: -8,
            right: -4,
            child: Icon(
              Icons.drag_indicator,
              key: const ValueKey('drag-indicator'),
              size: 18,
              color: Colors.black.withValues(alpha: 0.30),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientImage() {
    if (item.imagePath != null && item.imagePath!.isNotEmpty) {
      return Container(
        width: 55,
        height: 55,
        padding: const EdgeInsets.all(4),
        child: Image.asset(
          item.imagePath!,
          fit: BoxFit.contain,

          // If Flutter cannot find the image, show the
          // placeholder instead of crashing the UI.
          errorBuilder: (context, error, stackTrace) {
            return _buildPlaceholder();
          },
        ),
      );
    }

    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      width: 55,
      height: 55,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          item.name.isEmpty ? '?' : item.name.characters.first.toUpperCase(),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade600,
          ),
        ),
      ),
    );
  }
}

/// Small coloured pill under an ingredient's name: red once expired, orange
/// when it expires within three days, neutral otherwise.
class ExpirationBadge extends StatelessWidget {
  final PantryItem item;

  const ExpirationBadge({super.key, required this.item});

  static const Color _expired = Color(0xFFB3261E);
  static const Color _soon = Color(0xFFC0703F);
  static const Color _fine = Color(0xFF6B5B4B);

  @override
  Widget build(BuildContext context) {
    final days = item.daysUntilExpiration();
    if (days == null) {
      return const SizedBox.shrink();
    }

    final String label;
    final Color color;
    if (days < 0) {
      label = 'Expired';
      color = _expired;
    } else if (days == 0) {
      label = 'Today';
      color = _expired;
    } else if (days == 1) {
      label = 'Tomorrow';
      color = _soon;
    } else if (days <= 3) {
      label = '$days days';
      color = _soon;
    } else {
      label = formatShortDate(item.expirationDate!);
      color = _fine;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            days < 0 ? Icons.warning_amber_rounded : Icons.schedule,
            size: 11,
            color: color,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
