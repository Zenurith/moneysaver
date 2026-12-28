import 'package:material_ui/material_ui.dart';

import 'app_icons.dart';
import 'app_theme.dart';

/// Icon names stored in the database. Never rename a key that is in use.
const categoryIcons = <String, ({String label, IconData icon})>{
  'category': (label: 'General', icon: AppIcons.shapesFill),
  'food': (label: 'Food', icon: AppIcons.forkKnifeFill),
  'transport': (label: 'Transport', icon: AppIcons.busFill),
  'shopping': (label: 'Shopping', icon: AppIcons.shoppingBagFill),
  'bills': (label: 'Bills', icon: AppIcons.receiptFill),
  'home': (label: 'Home', icon: AppIcons.houseFill),
  'health': (label: 'Health', icon: AppIcons.firstAidKitFill),
  'entertainment': (label: 'Entertainment', icon: AppIcons.filmSlateFill),
  'education': (label: 'Education', icon: AppIcons.graduationCapFill),
  'travel': (label: 'Travel', icon: AppIcons.airplaneTiltFill),
  'gift': (label: 'Gifts', icon: AppIcons.giftFill),
  'pets': (label: 'Pets', icon: AppIcons.pawPrintFill),
  'salary': (label: 'Salary', icon: AppIcons.briefcaseFill),
  'savings': (label: 'Savings', icon: AppIcons.piggyBankFill),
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

/// Darker shades for light mode, where these colours are too faint for an icon.
/// The keys are stored in the database, so the colours themselves stay.
const _lightShades = <String, Color>{
  '#D9824B': Color(0xFFB8652E),
  '#C29A3A': Color(0xFF997723),
};

/// The colour as shown: lighter in dark mode, and darker in light mode where
/// it would be too faint.
Color categoryColor(BuildContext context, String hex) {
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
    return context.colors.positive;
  }
  final color = Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, .25)!
      : _lightShades[hex.toUpperCase()] ?? color;
}
