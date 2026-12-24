import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Icon names stored in the database. Never rename a key that is in use.
const categoryIcons = <String, ({String label, IconData icon})>{
  'category': (label: 'General', icon: Icons.category_rounded),
  'food': (label: 'Food', icon: Icons.restaurant_rounded),
  'transport': (label: 'Transport', icon: Icons.directions_bus_rounded),
  'shopping': (label: 'Shopping', icon: Icons.shopping_bag_rounded),
  'bills': (label: 'Bills', icon: Icons.receipt_long_rounded),
  'home': (label: 'Home', icon: Icons.home_rounded),
  'health': (label: 'Health', icon: Icons.favorite_rounded),
  'entertainment': (label: 'Entertainment', icon: Icons.movie_rounded),
  'education': (label: 'Education', icon: Icons.school_rounded),
  'travel': (label: 'Travel', icon: Icons.flight_rounded),
  'gift': (label: 'Gifts', icon: Icons.card_giftcard_rounded),
  'pets': (label: 'Pets', icon: Icons.pets_rounded),
  'salary': (label: 'Salary', icon: Icons.work_rounded),
  'savings': (label: 'Savings', icon: Icons.savings_rounded),
};

const categoryColors = <String, String>{
  '#4D8B70': 'Sage',
  '#34785B': 'Green',
  '#4C7FA6': 'Blue',
  '#7A6BB0': 'Purple',
  '#A9628D': 'Pink',
  '#C65B5B': 'Red',
  '#D9824B': 'Orange',
  '#C29A3A': 'Gold',
  '#728077': 'Grey',
};

IconData categoryIcon(String name) =>
    (categoryIcons[name] ?? categoryIcons['category']!).icon;

Color categoryColor(String hex) {
  final value = RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)
      ? int.parse(hex.substring(1), radix: 16)
      : null;
  return value == null ? signal : Color(0xFF000000 | value);
}

/// The colour of a category, lightened so its icon shows on dark surfaces.
Color categoryIconColor(String hex) =>
    Color.lerp(categoryColor(hex), Colors.white, .35)!;
