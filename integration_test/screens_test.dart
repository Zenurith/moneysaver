import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/views/affordability_screen_test.dart' as affordability_screen;
import '../test/views/appearance_test.dart' as appearance;
import '../test/views/auth_screen_test.dart' as auth_screen;
import '../test/views/bills_screen_test.dart' as bills_screen;
import '../test/views/budgets_tab_test.dart' as budgets_tab;
import '../test/views/cash_forecast_screen_test.dart' as cash_forecast_screen;
import '../test/views/categories_screen_test.dart' as categories_screen;
import '../test/views/csv_import_screen_test.dart' as csv_import_screen;
import '../test/views/debts_screen_test.dart' as debts_screen;
import '../test/views/delete_account_screen_test.dart' as delete_account_screen;
import '../test/views/deleted_transactions_screen_test.dart'
    as deleted_transactions_screen;
import '../test/views/export_screen_test.dart' as export_screen;
import '../test/views/home_screen_test.dart' as home_screen;
import '../test/views/money_accounts_screen_test.dart' as money_accounts_screen;
import '../test/views/offline_plans_test.dart' as offline_plans;
import '../test/views/offline_test.dart' as offline;
import '../test/views/overview_tab_test.dart' as overview_tab;
import '../test/views/password_reset_screen_test.dart' as password_reset_screen;
import '../test/views/reminders_screen_test.dart' as reminders_screen;
import '../test/views/reports_tab_test.dart' as reports_tab;
import '../test/views/savings_screen_test.dart' as savings_screen;
import '../test/views/scan_field_test.dart' as scan_field;
import '../test/views/transactions_tab_test.dart' as transactions_tab;
import '../test/views/wishlist_screen_test.dart' as wishlist_screen;

/// Every screen test again, drawn and tapped on an Android device. Add new files
/// of test/views here. See docs/DEVICE_TESTS.md before running it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('affordability:', affordability_screen.main);
  group('appearance:', appearance.main);
  group('auth:', auth_screen.main);
  group('bills:', bills_screen.main);
  group('budgets:', budgets_tab.main);
  group('cash forecast:', cash_forecast_screen.main);
  group('categories:', categories_screen.main);
  group('csv import:', csv_import_screen.main);
  group('debts:', debts_screen.main);
  group('delete account:', delete_account_screen.main);
  group('deleted transactions:', deleted_transactions_screen.main);
  group('export:', export_screen.main);
  group('home:', home_screen.main);
  group('money accounts:', money_accounts_screen.main);
  group('offline:', offline.main);
  group('offline plans:', offline_plans.main);
  group('overview:', overview_tab.main);
  group('password reset:', password_reset_screen.main);
  group('reminders:', reminders_screen.main);
  group('reports:', reports_tab.main);
  group('savings:', savings_screen.main);
  group('scan:', scan_field.main);
  group('transactions:', transactions_tab.main);
  group('wishlist:', wishlist_screen.main);
}
