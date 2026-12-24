/// Supabase connection. The publishable key is designed to ship in the app;
/// Row Level Security protects the data. Never put a secret or service_role
/// key here.
abstract final class AppConfig {
  static const supabaseUrl = 'https://cxxeudbkhaezpfqfiarq.supabase.co';
  static const supabasePublishableKey =
      'sb_publishable_OkP6HnTUEpDyFqK5n54gDg_2IzrK2QV';
}
