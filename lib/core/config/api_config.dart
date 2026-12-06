/// Backend API endpoints for the Victoria Ride platform.
///
/// See https://historical-irma-easyclickictltd-90ebad9c.koyeb.app/api-docs/ for the live spec.
abstract final class ApiConfig {
  /// Base URL of the Victoria Ride API (no trailing slash).
  static const String baseUrl =
      'https://historical-irma-easyclickictltd-90ebad9c.koyeb.app';

  /// All routes are versioned under /api/v1.
  static const String apiV1 = '$baseUrl/api/v1';

  // --- Auth ---
  static const String register = '$apiV1/auth/register';
  static const String verifyEmail = '$apiV1/auth/verify-email';
  static const String emailSendOtp = '$apiV1/auth/email/send-otp';
  static const String login = '$apiV1/auth/login';
  static const String logout = '$apiV1/auth/logout';
  static const String refresh = '$apiV1/auth/refresh';
  static const String me = '$apiV1/auth/me';
  static const String phoneSendOtp = '$apiV1/auth/phone/send-otp';
  static const String phoneVerifyOtp = '$apiV1/auth/phone/verify-otp';
  static const String socialLogin = '$apiV1/auth/social-login';
  static const String forgotPassword = '$apiV1/auth/forgot-password';
  static const String resetPassword = '$apiV1/auth/reset-password';

  // --- Two-factor authentication (TOTP) ---
  static const String twoFactorStatus = '$apiV1/auth/2fa/status';
  static const String twoFactorSetup = '$apiV1/auth/2fa/setup';
  static const String twoFactorEnable = '$apiV1/auth/2fa/enable';
  static const String twoFactorDisable = '$apiV1/auth/2fa/disable';
  static const String twoFactorRegenerateRecoveryCodes =
      '$apiV1/auth/2fa/recovery-codes/regenerate';
  static const String twoFactorVerifyLogin = '$apiV1/auth/2fa/verify-login';

  // --- Crash reporting ---
  /// Public (auth optional) crash ingestion endpoint.
  static const String crashReports = '$apiV1/crash-reports';

  // --- Account ---
  static const String deleteAccount = '$apiV1/users/me';

  // --- Drivers / KYC ---
  static const String driverMe = '$apiV1/drivers/me';
  static const String driverOnboardingStatus =
      '$apiV1/drivers/onboarding/status';
  static const String driverVehicles = '$apiV1/drivers/me/vehicles';
  static const String kycDocuments = '$apiV1/drivers/kyc/documents';
  static const String kycStatus = '$apiV1/drivers/kyc/status';
  static String kycStatusFor(String driverId) =>
      '$apiV1/drivers/$driverId/kyc/status';
  static const String kycSubmit = '$apiV1/drivers/kyc/submit';
  static const String backgroundCheckConsent =
      '$apiV1/drivers/kyc/background-check/consent';
  static const String backgroundCheckStatus =
      '$apiV1/drivers/kyc/background-check/status';
  static const String onlineStatus = '$apiV1/drivers/me/online-status';
  static const String driverLocation = '$apiV1/drivers/me/location';
  static const String approvalPendingEmail =
      '$apiV1/drivers/kyc/approval-pending/email';

  // --- Driver Wallet ---
  static const String driverWallet = '$apiV1/drivers/wallet';
  static const String walletTransactions = '$apiV1/drivers/wallet/transactions';
  static const String walletBankAccount = '$apiV1/drivers/wallet/bank-account';
  static const String walletWithdraw = '$apiV1/drivers/wallet/withdraw';

  // --- Rider Wallet ---
  static const String riderWallet = '$apiV1/wallet';
  static const String riderWalletFund = '$apiV1/wallet/fund';
  static String riderWalletFundVerify(String reference) =>
      '$apiV1/wallet/fund/verify/$reference';
  static const String riderWalletTransactions = '$apiV1/wallet/transactions';
  static const String riderWalletBankAccount = '$apiV1/wallet/bank-account';
  static const String riderWalletBankAccounts = '$apiV1/wallet/bank-accounts';
  static String riderWalletBankAccountDefault(String id) =>
      '$apiV1/wallet/bank-account/$id/default';
  static const String riderWalletWithdraw = '$apiV1/wallet/withdraw';

  // --- Rides ---
  static const String rideEstimate = '$apiV1/rides/estimate';
  static const String rideRequest = '$apiV1/rides/request';
  static String rideHistory({int page = 1, int limit = 10}) =>
      '$apiV1/rides/history?page=$page&limit=$limit';
  static String rideStatus(String rideId) => '$apiV1/rides/$rideId/status';
  static String rideAccept(String rideId) => '$apiV1/rides/$rideId/accept';
  static String rideArrive(String rideId) => '$apiV1/rides/$rideId/arrive';
  static String rideStart(String rideId) => '$apiV1/rides/$rideId/start';
  static String rideCancel(String rideId) => '$apiV1/rides/$rideId/cancel';
  static String rideComplete(String rideId) => '$apiV1/rides/$rideId/complete';
  static String rideRating(String rideId) => '$apiV1/rides/$rideId/rating';
  static String rideChat(String rideId) => '$apiV1/rides/$rideId/chat';

  // Rider-initiated early drop-off (two-step flow)
  /// Step 1 (Rider): POST /rides/{id}/early-dropoff { latitude, longitude, reason }
  /// Backend recalculates fare, status → EARLY_DROPOFF_REQUESTED, alerts driver via WS.
  static String rideEarlyDropoff(String rideId) =>
      '$apiV1/rides/$rideId/early-dropoff';

  /// Step 2 (Rider): POST /rides/{id}/early-dropoff/confirm
  /// Backend → status EARLY_DROPOFF_CONFIRMED, tells driver to pull over safely.
  /// Driver then locks final billing via POST /rides/{id}/complete.
  static String rideEarlyDropoffConfirm(String rideId) =>
      '$apiV1/rides/$rideId/early-dropoff/confirm';

  /// Withdraw (rider cancels own request) or driver declines: POST
  /// /rides/{id}/early-dropoff/reject → status back to IN_PROGRESS and both
  /// apps resume the original trip.
  static String rideEarlyDropoffReject(String rideId) =>
      '$apiV1/rides/$rideId/early-dropoff/reject';

  /// Rider adds a mid-trip stop: POST /rides/{id}/stops { location: { lat, lng, address } }
  /// Driver is notified via WebSocket (ride:stopover:requested).
  static String rideAddStop(String rideId) => '$apiV1/rides/$rideId/stops';
  static String rideStopConfirm(String rideId, int index) =>
      '$apiV1/rides/$rideId/stops/$index/confirm';

  /// Rider taps "Not Yet" on the stop-arrival prompt: POST /rides/{id}/stops/{index}/reject
  /// Reverts the waypoint to `pending`; backend broadcasts
  /// `ride:stopover:arrival_rejected` so the driver can press Arrive again.
  static String rideStopReject(String rideId, int index) =>
      '$apiV1/rides/$rideId/stops/$index/reject';

  /// Currently active ride for the authenticated user (Rider or Driver).
  /// Returns the most recent ride that is NOT `COMPLETED` / `CANCELLED` —
  /// used on launch/foreground to recover a payment (PAYMENT_PENDING) or an
  /// interrupted trip (REQUESTED / ARRIVED / IN_PROGRESS).
  static const String rideCurrent = '$apiV1/rides/current';

  // --- Locations ---
  static const String locationsCountries = '$apiV1/locations/countries';
  static const String locationsStates = '$apiV1/locations/states';
  static String locationsLgas(String stateId) =>
      '$apiV1/locations/states/$stateId/lgas';

  // --- Places / gazetteer ---
  // Public (no-auth) endpoints for the Benue gazetteer. Add an address once on
  // the backend and every app picks it up on the next sync — no store release.
  // Contract:
  //   GET, HEAD /places/gazetteer/version -> {version, generated_at, entry_count, checksum_sha256, snapshot_url}
  //                                          (ETag / If-None-Match -> 304)
  //   GET, HEAD /places/gazetteer         -> {schema_version, version, generated_at, state, towns, entry_count, sources, entries}
  //                                          (Content-Encoding: gzip, ETag / If-None-Match -> 304)
  //   GET       /places/gazetteer/search  -> ?q=...&lat=...&lng=...&limit=6
  //   GET       /places/gazetteer/reverse -> ?lat=...&lng=...
  //   GET       /places/gazetteer/attribution -> licensing & attribution details
  static const String placesGazetteer = '$apiV1/places/gazetteer';
  static const String placesGazetteerVersion =
      '$apiV1/places/gazetteer/version';
  static const String placesGazetteerSearch = '$apiV1/places/gazetteer/search';
  static const String placesGazetteerReverse =
      '$apiV1/places/gazetteer/reverse';
  static const String placesGazetteerAttribution =
      '$apiV1/places/gazetteer/attribution';

  // --- Support ---
  static const String support = '$apiV1/support';
  static const String supportContact = '$apiV1/support/contact';
  static const String usersSupportContact = '$apiV1/users/support/contact';
  static const String supportCustomerService =
      '$apiV1/users/support/customer-service';
  static const String supportEmergency = '$apiV1/users/support/emergency';

  // --- Paystack Configuration ---
  // NOTE: Client mobile apps must NEVER embed a Paystack secret key (`sk_*`).
  // Wallet top-ups use the backend `POST /api/v1/wallet/fund` endpoint. For
  // isolated local integration tests, pass `--dart-define=PAYSTACK_SECRET_KEY=...`.
  static const String paystackSecretKey =
      String.fromEnvironment('PAYSTACK_SECRET_KEY');
  static const String paystackBaseUrl = 'https://api.paystack.co';
}
