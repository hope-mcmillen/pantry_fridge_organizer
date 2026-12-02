import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/pantry_items.dart';
import 'widgets/ingredient_editor.dart';
import 'widgets/ingredient_tile.dart';

// -----------------------------------------------------------------------------
// PANTRY PALETTE
// -----------------------------------------------------------------------------

const Color kInk = Color(0xFF4A3524);
const Color kCream = Color(0xFFFBF3E4);
const Color kPaper = Color(0xFFF1E2C8);
const Color kTwine = Color(0xFFD9BE96);
const Color kWood = Color(0xFF9C6B43);
const Color kWoodDark = Color(0xFF7A5133);
const Color kSage = Color(0xFF7E9068);
const Color kTerracotta = Color(0xFFC0703F);

// -----------------------------------------------------------------------------
// STORAGE KEYS
// -----------------------------------------------------------------------------

/// Full ingredient list (names, pictures, shelves, dates) as JSON.
const String kItemsKey = 'pantryItems';

/// Older saves only stored which starter ids were in the fridge. Still read
/// once so nobody loses their shelves after updating.
const String kLegacyFridgeKey = 'fridgeItems';

// -----------------------------------------------------------------------------
// STARTER INGREDIENTS
// -----------------------------------------------------------------------------

List<PantryItem> starterItems() => [
      PantryItem(
        id: 'milk',
        name: 'Milk',
        imagePath: 'assets/ingredients/dairy.webp',
        inFridge: true,
      ),
      PantryItem(
        id: 'eggs',
        name: 'Eggs',
        imagePath: 'assets/ingredients/dairy.webp',
        inFridge: true,
      ),
      PantryItem(
        id: 'cheese',
        name: 'Cheese',
        imagePath: 'assets/ingredients/dairy.webp',
        inFridge: true,
      ),
      PantryItem(
        id: 'butter',
        name: 'Butter',
        imagePath: 'assets/ingredients/dairy.webp',
        inFridge: true,
      ),
      PantryItem(
        id: 'chicken',
        name: 'Chicken',
        imagePath: 'assets/ingredients/meat.webp',
        inFridge: false,
      ),
      PantryItem(
        id: 'tomatoes',
        name: 'Tomatoes',
        imagePath: 'assets/ingredients/vegetables.webp',
        inFridge: false,
      ),
      PantryItem(
        id: 'apples',
        name: 'Apples',
        imagePath: 'assets/ingredients/fruit.webp',
        inFridge: false,
      ),
      PantryItem(
        id: 'yogurt',
        name: 'Yogurt',
        imagePath: 'assets/ingredients/dairy.webp',
        inFridge: false,
      ),
    ];

// -----------------------------------------------------------------------------
// PANTRY SCREEN
// -----------------------------------------------------------------------------

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  // ---------------------------------------------------------------------------
  // MASTER INGREDIENT LIST
  // ---------------------------------------------------------------------------

  List<PantryItem> items = starterItems();

  bool isLoading = true;

  // ---------------------------------------------------------------------------
  // FILTERED LISTS
  // ---------------------------------------------------------------------------

  /// Fridge items, soonest-expiring first; undated items keep their order
  /// after the dated ones.
  List<PantryItem> get inFridgeItems {
    final fridge = items.where((item) => item.inFridge).toList();
    final dated = fridge.where((item) => item.expirationDate != null).toList()
      ..sort((a, b) => a.expirationDate!.compareTo(b.expirationDate!));
    final undated = fridge.where((item) => item.expirationDate == null);
    return [...dated, ...undated];
  }

  List<PantryItem> get needToBuyItems {
    return items.where((item) => !item.inFridge).toList();
  }

  Set<String> get takenNames =>
      items.map((item) => item.name.toLowerCase()).toSet();

  // ---------------------------------------------------------------------------
  // STARTUP
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    loadPantry();
  }

  // ---------------------------------------------------------------------------
  // LOAD PANTRY FROM LOCAL STORAGE
  // ---------------------------------------------------------------------------

  Future<void> loadPantry() async {
    final prefs = await SharedPreferences.getInstance();

    final savedJson = prefs.getString(kItemsKey);
    if (savedJson != null) {
      try {
        final decoded = jsonDecode(savedJson) as List<dynamic>;
        items = decoded
            .map((entry) => PantryItem.fromMap(entry as Map<String, dynamic>))
            .toList();
      } catch (_) {
        // Corrupt save: fall back to the starter ingredients.
        items = starterItems();
      }
    } else {
      // Older app versions only remembered which starter ids were in the
      // fridge. If this is the first launch, the starter values stay as-is.
      final savedFridgeIds = prefs.getStringList(kLegacyFridgeKey);
      if (savedFridgeIds != null) {
        for (final item in items) {
          item.inFridge = savedFridgeIds.contains(item.id);
        }
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      isLoading = false;
    });
  }

  // ---------------------------------------------------------------------------
  // SAVE PANTRY TO LOCAL STORAGE
  // ---------------------------------------------------------------------------

  Future<void> savePantry() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kItemsKey,
      jsonEncode(items.map((item) => item.toMap()).toList()),
    );
  }

  // ---------------------------------------------------------------------------
  // MOVE ITEM INTO FRIDGE
  // ---------------------------------------------------------------------------

  void moveToFridge(PantryItem item) {
    if (item.inFridge) {
      return;
    }

    setState(() {
      item.inFridge = true;
    });

    savePantry();
  }

  // ---------------------------------------------------------------------------
  // MOVE ITEM TO NEED TO BUY
  // ---------------------------------------------------------------------------

  void moveToNeedToBuy(PantryItem item) {
    if (!item.inFridge) {
      return;
    }

    setState(() {
      item.inFridge = false;
      // It's used up; the next one you buy will have a new date.
      item.expirationDate = null;
    });

    savePantry();
  }

  // ---------------------------------------------------------------------------
  // ADD / EDIT / DELETE
  // ---------------------------------------------------------------------------

  Future<void> addIngredient({required bool inFridge}) async {
    final result = await showIngredientEditor(
      context,
      startInFridge: inFridge,
      takenNames: takenNames,
    );
    if (result == null || result.isDelete || !mounted) {
      return;
    }

    setState(() {
      items.add(
        PantryItem(
          id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
          name: result.name,
          imagePath: result.imagePath,
          inFridge: result.inFridge,
          expirationDate: result.expirationDate,
          isCustom: true,
        ),
      );
    });

    savePantry();
  }

  Future<void> editIngredient(PantryItem item) async {
    final result = await showIngredientEditor(
      context,
      existing: item,
      takenNames: takenNames,
    );
    if (result == null || !mounted) {
      return;
    }

    setState(() {
      if (result.isDelete) {
        items.remove(item);
      } else {
        item
          ..name = result.name
          ..imagePath = result.imagePath
          ..inFridge = result.inFridge
          ..expirationDate = result.expirationDate;
      }
    });

    savePantry();
  }

  // ---------------------------------------------------------------------------
  // SCREEN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Pantry Organizer',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 23,
            letterSpacing: 0.4,
            color: kInk,
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [kCream, kPaper],
          ),
        ),
        child: CustomPaint(
          painter: _GinghamPainter(),
          child: SafeArea(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: kWood),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Column(
                      children: [
                        // -----------------------------------------------------
                        // HEADER CARD + HOW-TO
                        // -----------------------------------------------------
                        const _HeaderCard(),

                        const SizedBox(height: 14),

                        // -----------------------------------------------------
                        // IN MY FRIDGE
                        // -----------------------------------------------------
                        Expanded(
                          child: PantrySection(
                            title: 'In My Fridge',
                            subtitle: 'Drag ingredients here if you have them',
                            items: inFridgeItems,
                            onAccept: moveToFridge,
                            onItemTap: editIngredient,
                            onAdd: () => addIngredient(inFridge: true),
                            accent: kSage,
                            icon: Icons.kitchen_outlined,
                          ),
                        ),

                        const SizedBox(height: 18),

                        // -----------------------------------------------------
                        // NEED TO BUY
                        // -----------------------------------------------------
                        Expanded(
                          child: PantrySection(
                            title: 'Need to Buy',
                            subtitle: 'Drag ingredients here if you need them',
                            items: needToBuyItems,
                            onAccept: moveToNeedToBuy,
                            onItemTap: editIngredient,
                            onAdd: () => addIngredient(inFridge: false),
                            accent: kTerracotta,
                            icon: Icons.shopping_basket_outlined,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// HEADER CARD
// -----------------------------------------------------------------------------

class _HeaderCard extends StatelessWidget {
  const _HeaderCard();

  @override
  Widget build(BuildContext context) {
    final hintStyle = TextStyle(
      fontSize: 12.5,
      height: 1.3,
      color: kInk.withValues(alpha: 0.75),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kTwine, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: kWoodDark.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'What do you have right now?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.pan_tool_alt_outlined, size: 20, color: kWood),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Hold a card, then drag it between your fridge and '
                  'shopping list.',
                  style: hintStyle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.touch_app_outlined, size: 20, color: kWood),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tap a card to edit it. Swipe a shelf to see more.',
                  style: hintStyle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// GINGHAM BACKGROUND
// -----------------------------------------------------------------------------

class _GinghamPainter extends CustomPainter {
  static const double _spacing = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = kWood.withValues(alpha: 0.035)
      ..strokeWidth = 9;

    for (double x = 0; x < size.width; x += _spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y < size.height; y += _spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GinghamPainter oldDelegate) {
    return false;
  }
}

// -----------------------------------------------------------------------------
// PANTRY SECTION
// -----------------------------------------------------------------------------

class PantrySection extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<PantryItem> items;

  /// Drag-and-drop passes the entire PantryItem.
  final void Function(PantryItem) onAccept;

  /// Tapping a card (instead of dragging it) opens the editor.
  final void Function(PantryItem)? onItemTap;

  /// The "+ Add" tile at the end of the shelf.
  final VoidCallback? onAdd;

  final Color accent;
  final IconData icon;

  const PantrySection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.onAccept,
    this.onItemTap,
    this.onAdd,
    required this.accent,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<PantryItem>(
      onAcceptWithDetails: (details) {
        onAccept(details.data);
      },
      builder: (context, candidateData, rejectedData) {
        final bool isHovering = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          width: double.infinity,
          decoration: BoxDecoration(
            color: isHovering ? accent.withValues(alpha: 0.16) : kPaper,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isHovering ? accent : kTwine,
              width: isHovering ? 2.5 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: kWoodDark.withValues(alpha: isHovering ? 0.30 : 0.16),
                blurRadius: isHovering ? 22 : 12,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // -----------------------------------------------------
                        // SECTION HEADER
                        // -----------------------------------------------------
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Icon(icon, size: 19, color: accent),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      // Shrinks with "..." on narrow screens
                                      // so the count always fits beside it.
                                      Flexible(
                                        child: Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: kInk,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _CountPill(
                                        count: items.length,
                                        accent: accent,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isHovering ? 'Let go to drop it here' : subtitle,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: kInk.withValues(alpha: 0.60),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        Container(
                          height: 1,
                          color: kTwine.withValues(alpha: 0.8),
                        ),

                        const SizedBox(height: 10),

                        // -----------------------------------------------------
                        // INGREDIENTS
                        // -----------------------------------------------------
                        Expanded(
                          child: _ShelfScrollArea(
                            accent: accent,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (items.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.add_circle_outline,
                                          size: 22,
                                          color: accent.withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Drag ingredients here',
                                          style: TextStyle(
                                            color: kInk.withValues(alpha: 0.5),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final item in items)
                                      IngredientTile(
                                        key: ValueKey(item.id),
                                        item: item,
                                        onTap: onItemTap == null
                                            ? null
                                            : () => onItemTap!(item),
                                      ),
                                    if (onAdd != null)
                                      _AddIngredientTile(
                                        accent: accent,
                                        onTap: onAdd!,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // -------------------------------------------------------------
                // WOODEN SHELF
                // -------------------------------------------------------------
                Container(
                  height: 13,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [kWood, kWoodDark],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// "+ ADD" TILE
// -----------------------------------------------------------------------------

class _AddIngredientTile extends StatelessWidget {
  final Color accent;
  final VoidCallback onTap;

  const _AddIngredientTile({required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Add your own ingredient',
      child: Material(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            width: 90,
            height: 101,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: accent.withValues(alpha: 0.7),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 30, color: accent),
                const SizedBox(height: 4),
                Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ITEM COUNT
// -----------------------------------------------------------------------------

class _CountPill extends StatelessWidget {
  final int count;
  final Color accent;

  const _CountPill({required this.count, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count',
        semanticsLabel: count == 1 ? '1 item' : '$count items',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: accent,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SHELF SCROLL AREA
// -----------------------------------------------------------------------------

/// Scrollable contents of a shelf, with an always-visible scrollbar. When the
/// cards don't all fit, a button *below* the cards (never on top of them)
/// says "More below", or "Back to top" once the end is reached.
class _ShelfScrollArea extends StatefulWidget {
  final Color accent;
  final Widget child;

  const _ShelfScrollArea({required this.accent, required this.child});

  @override
  State<_ShelfScrollArea> createState() => _ShelfScrollAreaState();
}

class _ShelfScrollAreaState extends State<_ShelfScrollArea> {
  final ScrollController _controller = ScrollController();
  bool _overflows = false;
  bool _atBottom = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateScrollState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollState());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateScrollState() {
    if (!mounted || !_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    final overflows = position.maxScrollExtent > 0.5;
    final atBottom = position.maxScrollExtent - position.pixels <= 4;
    if (overflows != _overflows || atBottom != _atBottom) {
      setState(() {
        _overflows = overflows;
        _atBottom = atBottom;
      });
    }
  }

  void _onButtonPressed() {
    final position = _controller.position;
    final target = _atBottom
        ? 0.0
        : (position.pixels + position.viewportDimension * 0.8)
            .clamp(0.0, position.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          // Re-check when cards are added, removed or moved between shelves.
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _updateScrollState());
              return false;
            },
            child: Scrollbar(
              controller: _controller,
              thumbVisibility: true,
              interactive: true,
              thickness: 5,
              radius: const Radius.circular(3),
              child: SingleChildScrollView(
                controller: _controller,
                padding: const EdgeInsets.only(top: 4, right: 12, bottom: 8),
                child: widget.child,
              ),
            ),
          ),
        ),
        if (_overflows)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ActionChip(
              key: const ValueKey('more-below'),
              onPressed: _onButtonPressed,
              avatar: Icon(
                _atBottom ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 18,
                color: widget.accent,
              ),
              label: Text(_atBottom ? 'Back to top' : 'More below'),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: widget.accent,
              ),
              backgroundColor: kCream,
              side: BorderSide(color: widget.accent.withValues(alpha: 0.6)),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
      ],
    );
  }
}
