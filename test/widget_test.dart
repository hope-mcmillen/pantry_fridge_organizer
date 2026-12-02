// Widget tests for the Pantry Organizer home screen.
//
// The screen is two shelves -- "In My Fridge" and "Need to Buy" -- and the way
// you move an ingredient between them is by dragging its jar label from one
// shelf onto the other. These tests cover that the shelves render with their
// starter ingredients, and that a drag actually moves an item.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pantry_fridge_organizer/main.dart';
import 'package:pantry_fridge_organizer/pantry_screen.dart';
import 'package:pantry_fridge_organizer/widgets/ingredient_tile.dart';

/// Pumps the app and waits out the `SharedPreferences` load that
/// `PantryScreen` kicks off in `initState` -- until it finishes the screen is
/// just a spinner, with no shelves to find.
///
/// Runs on a phone-sized portrait screen (like a Pixel). The test default is
/// an 800x600 landscape window, where each shelf is too short to show a full
/// row of cards, so card names end up scrolled out of view.
Future<void> pumpPantryApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const PantryOrganizerApp());
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view inside its shelf, then taps it -- the same as a
/// user would for a card in a lower row.
Future<void> scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The shelf whose label reads [title].
Finder shelf(String title) => find.widgetWithText(PantrySection, title);

/// The jar label for [item], but only the one sitting on the [title] shelf.
Finder itemOnShelf(String title, String item) => find.descendant(
      of: shelf(title),
      matching: find.text(item),
    );

/// Drags [item] off the [from] shelf and drops it onto the [to] shelf.
Future<void> dragItem(
  WidgetTester tester, {
  required String item,
  required String from,
  required String to,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(itemOnShelf(from, item)),
  );

  // Hold still long enough for the card to be picked up before travelling.
  await tester.pump(kPickUpDelay + const Duration(milliseconds: 100));

  await gesture.moveTo(tester.getCenter(shelf(to)));
  await tester.pump();

  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // No saved pantry, so each test starts from the starter ingredients.
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('both shelves render with their starter ingredients',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    expect(find.text('Pantry Organizer'), findsOneWidget);
    expect(find.text('What do you have right now?'), findsOneWidget);

    expect(shelf('In My Fridge'), findsOneWidget);
    expect(shelf('Need to Buy'), findsOneWidget);

    // Starter contents of each shelf.
    expect(itemOnShelf('In My Fridge', 'Milk'), findsOneWidget);
    expect(itemOnShelf('In My Fridge', 'Eggs'), findsOneWidget);
    expect(itemOnShelf('Need to Buy', 'Chicken'), findsOneWidget);
    expect(itemOnShelf('Need to Buy', 'Apples'), findsOneWidget);

    // An ingredient lives on exactly one shelf to begin with.
    expect(itemOnShelf('In My Fridge', 'Chicken'), findsNothing);
    expect(itemOnShelf('Need to Buy', 'Milk'), findsNothing);
  });

  testWidgets('dragging an ingredient onto the fridge shelf moves it there',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await dragItem(
      tester,
      item: 'Chicken',
      from: 'Need to Buy',
      to: 'In My Fridge',
    );

    expect(itemOnShelf('In My Fridge', 'Chicken'), findsOneWidget);
    expect(itemOnShelf('Need to Buy', 'Chicken'), findsNothing);
  });

  testWidgets('dragging an ingredient onto the shopping shelf moves it there',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await dragItem(
      tester,
      item: 'Milk',
      from: 'In My Fridge',
      to: 'Need to Buy',
    );

    expect(itemOnShelf('Need to Buy', 'Milk'), findsOneWidget);
    expect(itemOnShelf('In My Fridge', 'Milk'), findsNothing);
  });

  testWidgets('dropping an ingredient back on its own shelf is a no-op',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await dragItem(
      tester,
      item: 'Eggs',
      from: 'In My Fridge',
      to: 'In My Fridge',
    );

    // Still there exactly once -- no duplicate label, and it did not vanish.
    expect(itemOnShelf('In My Fridge', 'Eggs'), findsOneWidget);
    expect(itemOnShelf('Need to Buy', 'Eggs'), findsNothing);
  });

  // ---------------------------------------------------------------------------
  // NAVIGATION HINTS
  // ---------------------------------------------------------------------------

  testWidgets('the how-to hint and drag handles are shown',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    expect(
      find.text(
        'Hold a card, then drag it between your fridge and shopping list.',
      ),
      findsOneWidget,
    );
    // One drag handle per starter ingredient.
    expect(find.byKey(const ValueKey('drag-indicator')), findsNWidgets(8));
  });

  // ---------------------------------------------------------------------------
  // CUSTOM INGREDIENTS
  // ---------------------------------------------------------------------------

  testWidgets('a custom ingredient can be added to a shelf and is saved',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await scrollToAndTap(tester, addTileOnShelf('Need to Buy'));

    await tester.enterText(nameField, 'Oat Milk');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(itemOnShelf('Need to Buy', 'Oat Milk'), findsOneWidget);
    expect(itemOnShelf('In My Fridge', 'Oat Milk'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kItemsKey), contains('Oat Milk'));
  });

  testWidgets('a duplicate ingredient name is rejected',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await scrollToAndTap(tester, addTileOnShelf('In My Fridge'));

    await tester.enterText(nameField, 'milk');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(find.text('You already have "milk"'), findsOneWidget);
    // Dialog stays open; still only one Milk card.
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(itemOnShelf('In My Fridge', 'Milk'), findsOneWidget);
  });

  testWidgets('tapping a card lets you rename it', (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await tester.tap(itemOnShelf('In My Fridge', 'Milk'));
    await tester.pumpAndSettle();

    expect(find.text('Edit ingredient'), findsOneWidget);
    await tester.enterText(nameField, 'Whole Milk');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(itemOnShelf('In My Fridge', 'Whole Milk'), findsOneWidget);
    expect(itemOnShelf('In My Fridge', 'Milk'), findsNothing);
  });

  testWidgets('an ingredient can be deleted after confirming',
      (WidgetTester tester) async {
    await pumpPantryApp(tester);

    await scrollToAndTap(tester, itemOnShelf('In My Fridge', 'Butter'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Butter'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  // ---------------------------------------------------------------------------
  // EXPIRATION DATES
  // ---------------------------------------------------------------------------

  testWidgets('expiration badges show and the soonest item comes first',
      (WidgetTester tester) async {
    seedPantry([
      savedItem('cheese', 'Cheese', inFridge: true, expiresInDays: 10),
      savedItem('milk', 'Milk', inFridge: true, expiresInDays: 1),
      savedItem('eggs', 'Eggs', inFridge: true, expiresInDays: -2),
      savedItem('butter', 'Butter', inFridge: true),
    ]);
    await pumpPantryApp(tester);

    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);

    // Cards wrap onto more than one row on a phone, so compare reading order:
    // top-to-bottom, then left-to-right within a row.
    bool readsBefore(String first, String second) {
      final a = tester.getTopLeft(itemOnShelf('In My Fridge', first));
      final b = tester.getTopLeft(itemOnShelf('In My Fridge', second));
      if ((a.dy - b.dy).abs() > 1) {
        return a.dy < b.dy;
      }
      return a.dx < b.dx;
    }

    expect(readsBefore('Eggs', 'Milk'), isTrue);
    expect(readsBefore('Milk', 'Cheese'), isTrue);
    expect(readsBefore('Cheese', 'Butter'), isTrue);
  });

  testWidgets('moving an item to the shopping list clears its date',
      (WidgetTester tester) async {
    seedPantry([
      savedItem('milk', 'Milk', inFridge: true, expiresInDays: 1),
      savedItem('chicken', 'Chicken', inFridge: false),
    ]);
    await pumpPantryApp(tester);
    expect(find.text('Tomorrow'), findsOneWidget);

    await dragItem(tester, item: 'Milk', from: 'In My Fridge', to: 'Need to Buy');
    expect(find.text('Tomorrow'), findsNothing);

    await dragItem(tester, item: 'Milk', from: 'Need to Buy', to: 'In My Fridge');
    expect(find.text('Tomorrow'), findsNothing);
  });

  // ---------------------------------------------------------------------------
  // SAVED DATA FROM OLDER VERSIONS
  // ---------------------------------------------------------------------------

  testWidgets('shelves saved by the previous app version still load',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'fridgeItems': ['chicken'],
    });
    await pumpPantryApp(tester);

    expect(itemOnShelf('In My Fridge', 'Chicken'), findsOneWidget);
    expect(itemOnShelf('Need to Buy', 'Milk'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // SCROLLING SHELVES
  // ---------------------------------------------------------------------------

  testWidgets('a full shelf shows "More below" and a swipe scrolls it',
      (WidgetTester tester) async {
    seedPantry([
      for (var i = 1; i <= 20; i++)
        savedItem('item$i', 'Item $i', inFridge: true),
    ]);
    await pumpPantryApp(tester);

    // The button sits below the cards, so it never covers one.
    expect(
      find.descendant(
        of: shelf('In My Fridge'),
        matching: find.text('More below'),
      ),
      findsOneWidget,
    );
    // "Need to Buy" is empty here, so it has nothing to scroll and no button.
    expect(
      find.descendant(
        of: shelf('Need to Buy'),
        matching: find.byKey(const ValueKey('more-below')),
      ),
      findsNothing,
    );

    // A quick swipe over the cards scrolls the shelf instead of picking one up.
    final firstCardTop = tester.getTopLeft(find.text('Item 1')).dy;
    await tester.drag(find.text('Item 1'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Item 1')).dy, lessThan(firstCardTop));
    expect(itemOnShelf('In My Fridge', 'Item 1'), findsOneWidget);

    // The button takes you to the end, then offers to go back up.
    for (var i = 0; i < 10 && find.text('More below').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('More below'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Back to top'), findsOneWidget);
  });
}

// -----------------------------------------------------------------------------
// HELPERS FOR THE NEW TESTS
// -----------------------------------------------------------------------------

/// The "+ Add" tile on the [title] shelf.
Finder addTileOnShelf(String title) => find.descendant(
      of: shelf(title),
      matching: find.text('Add'),
    );

/// The name field in the add/edit dialog.
final Finder nameField = find.byKey(const ValueKey('ingredient-name-field'));

/// A saved ingredient, in the shape `PantryItem.toMap` writes.
Map<String, dynamic> savedItem(
  String id,
  String name, {
  required bool inFridge,
  int? expiresInDays,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return {
    'id': id,
    'name': name,
    'imagePath': null,
    'inFridge': inFridge,
    'expirationDate': expiresInDays == null
        ? null
        : DateTime(today.year, today.month, today.day + expiresInDays)
            .toIso8601String(),
    'isCustom': false,
  };
}

/// Starts the app with exactly [items] saved.
void seedPantry(List<Map<String, dynamic>> items) {
  SharedPreferences.setMockInitialValues({kItemsKey: jsonEncode(items)});
}
