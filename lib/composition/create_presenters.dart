import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../core/presentation/app_presenters.dart';
import '../data/device_advice_consent_repository.dart';
import '../data/device_appearance_repository.dart';
import '../data/device_file_opener.dart';
import '../data/device_file_sharer.dart';
import '../data/device_picture_reader.dart';
import '../data/device_reminder_repository.dart';
import '../data/device_saved_copy.dart';
import '../data/device_waiting_transaction_repository.dart';
import '../data/secure_session_storage.dart';
import '../data/supabase_advice_repository.dart';
import '../data/supabase_auth_repository.dart';
import '../data/supabase_bill_repository.dart';
import '../data/supabase_budget_repository.dart';
import '../data/supabase_category_repository.dart';
import '../data/supabase_debt_repository.dart';
import '../data/supabase_deleted_transaction_repository.dart';
import '../data/supabase_import_repository.dart';
import '../data/supabase_money_account_repository.dart';
import '../data/supabase_overview_repository.dart';
import '../data/supabase_report_repository.dart';
import '../data/supabase_savings_repository.dart';
import '../data/supabase_transaction_repository.dart';
import '../data/supabase_wish_chat_repository.dart';
import '../data/supabase_wishlist_repository.dart';

Future<AppPresenters> createPresenters() async {
  const storage = FlutterSecureStorage();
  final supabase = await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(storage),
      pkceAsyncStorage: SecureCodeStorage(storage),
      // Confirmation links open in the browser, not in the app.
      detectSessionInUri: false,
    ),
    debug: false,
  );
  final transactions = SupabaseTransactionRepository(supabase.client);
  final notifications = DeviceReminderRepository(
    storage,
    FlutterLocalNotificationsPlugin(),
  );
  return AppPresenters(
    authRepository: SupabaseAuthRepository(
      supabase.client,
      savedAccountCopy(storage),
    ),
    categoryRepository: SupabaseCategoryRepository(supabase.client),
    transactionRepository: transactions,
    moneyAccountRepository: SupabaseMoneyAccountRepository(supabase.client),
    overviewRepository: SupabaseOverviewRepository(
      supabase.client,
      transactions,
    ),
    budgetRepository: SupabaseBudgetRepository(supabase.client),
    reportRepository: SupabaseReportRepository(supabase.client),
    savingsRepository: SupabaseSavingsRepository(supabase.client),
    billRepository: SupabaseBillRepository(supabase.client),
    debtRepository: SupabaseDebtRepository(supabase.client),
    wishlistRepository: SupabaseWishlistRepository(supabase.client),
    reminderRepository: notifications,
    budgetAlertRepository: notifications,
    appearanceRepository: const DeviceAppearanceRepository(storage),
    fileSharer: const DeviceFileSharer(),
    fileOpener: const DeviceFileOpener(),
    pictureReader: DevicePictureReader(ImagePicker()),
    deletedTransactionRepository: SupabaseDeletedTransactionRepository(
      supabase.client,
    ),
    importRepository: SupabaseImportRepository(supabase.client),
    adviceRepository: SupabaseAdviceRepository(supabase.client),
    adviceConsentRepository: const DeviceAdviceConsentRepository(storage),
    waitingTransactionRepository: const DeviceWaitingTransactionRepository(
      storage,
    ),
    categoriesCopy: savedCategoriesCopy(storage),
    moneyAccountsCopy: savedMoneyAccountsCopy(storage),
    overviewCopy: savedOverviewCopy(storage),
    transactionsCopy: savedTransactionsCopy(storage),
    budgetsCopy: savedBudgetsCopy(storage),
    billsCopy: savedBillsCopy(storage),
    goalsCopy: savedGoalsCopy(storage),
    debtsCopy: savedDebtsCopy(storage),
    wishesCopy: savedWishesCopy(storage),
    recentTransactionsCopy: savedRecentTransactionsCopy(storage),
    wishChatRepository: SupabaseWishChatRepository(supabase.client),
    wishChatConsentRepository: const DeviceAdviceConsentRepository.forChat(
      storage,
    ),
  );
}
