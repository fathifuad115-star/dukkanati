/// Build-time configuration. Override with --dart-define. Only the PUBLISHABLE key
/// belongs here; never put a service-role key or database password in the app.
abstract final class Config {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://aistdyazcpadkpaplmhe.supabase.co',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_MttDTXE4ItWFJHQWhR_7fg_3yWBtMYp',
  );

  /// Public statement page that calls the existing `statement(p_token)` RPC.
  /// Default = the legacy page; its URL format is `<base>#s=<token>`.
  static const statementBaseUrl = String.fromEnvironment(
    'STATEMENT_BASE_URL',
    defaultValue: 'https://fathifuad115-star.github.io/DDF/daftari/docs/',
  );

  /// ASSUMPTIONS (not stored in the database): currency symbol and the country
  /// calling code used to turn local numbers (0xx...) into WhatsApp numbers.
  static const currencySymbol = String.fromEnvironment(
    'CURRENCY_SYMBOL',
    defaultValue: '₪',
  );
  static const defaultCountryCode = String.fromEnvironment(
    'COUNTRY_CODE',
    defaultValue: '970',
  );

  static const appNameAr = 'دُكّانتي';
  static const taglineAr = 'كل تفاصيل تجارتك في مكان واحد';
}
