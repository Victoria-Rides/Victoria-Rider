/// Complete legal, privacy, safety, and platform policy texts for VT Rides
/// operated by Victoria Travels Bus Company Nigeria Limited.
class LegalTexts {
  const LegalTexts._();

  static const String lastUpdated = 'Effective Date: December 1, 2026';

  static const String termsAndConditions = '''
1. Contractual Relationship & Acceptance
These Terms and Conditions ("Terms") govern your access to and use of the VT Rides passenger mobile application and related services operated by Victoria Travels Bus Company Nigeria Limited ("VT Rides", "we", "our", or "us"). By creating an account, accepting our in-app legal consent gate, or requesting a ride or parcel delivery, you agree to be bound by these Terms.

VT Rides provides a technology platform connecting riders with independent, KYC-verified Drivers ("Captains") offering urban mobility and express parcel delivery across Nigeria. VT Rides is a platform operator, not a common carrier; transportation is fulfilled by licensed participating Captains.

2. Eligibility, Accounts & Security
You must be at least 18 years of age and provide accurate registration details including a verified phone number and email address. You are responsible for safeguarding your password, SMS/email OTP codes, and Two-Factor Authentication (2FA) recovery codes. Sharing accounts or impersonating another person is prohibited. You may permanently delete your account at any time under Profile → Settings → Delete Account.

3. Booking Modes, Stopovers & Early Drop-Off
VT Rides supports instant Daily Rides, Advance Reserve scheduling (up to 30 days ahead), Saved Places, and up to two (2) intermediate stopovers added prior to dispatch.
• Intermediate Stopovers: Per-stop fees shown upfront apply. Captains confirm waypoint arrivals with a free waiting window displayed on screen before excess wait fees accrue.
• Two-Step Early Drop-Off: Requesting Early Drop-Off on an active trip asks the server for a recalculated fare; the trip ends early only after you confirm the updated fare and the Captain pulls over safely.

4. Fares, Wallet & Payments
All estimated and final trip fares are computed strictly by the VT Rides backend pricing engine in Nigerian Naira (NGN) by vehicle category (Standard, Premium, VVIP, Bike, or Delivery Service).
• Accepted payment channels: Cash, VT Rides Wallet balance, Debit/Credit Card, and Bank Transfer.
• Wallet top-ups and online card/transfer payments are processed securely via Paystack and confirmed against our backend before crediting or settling a trip.
• Trips in PAYMENT_PENDING status must be settled before requesting a subsequent trip.

5. Cancellations & Conduct
You may cancel a ride prior to pickup in the app. Reasonable cancellation or wait-time fees may apply after a Captain dispatches to your pickup pin and waits beyond the complimentary wait period. All users must follow our Safety & Community Guidelines.

6. Governing Law & Contact
These Terms are governed by the laws of the Federal Republic of Nigeria, with primary offices at Victoria Atorough Tyough Complex, Wurukum, Makurdi, Benue State, and Central Business District, Abuja. Questions may be sent to support@victoriatravels.com.ng.
''';

  static const String privacyPolicy = '''
1. Data Controller & Regulatory Compliance
Victoria Travels Bus Company Nigeria Limited ("VT Rides") respects your privacy and processes personal data in compliance with the Nigeria Data Protection Act (NDPA 2023), Google Play User Data policies, Apple App Store privacy guidelines, and applicable international principles (GDPR).

2. Information We Collect
• Account & Profile Data: Full name, email address, phone number, password hash, Google Sign-In identifier (when chosen), and optional 2FA recovery metadata.
• Foreground GPS Location: Precise and coarse foreground location (collected strictly while the Rider app is open in active use) to identify pickup points, compute fares, navigate routes, and display live driver ETAs. The Rider app does NOT collect background location when closed.
• Financial & Payment Data: Wallet balance ledger, trip fare records in Naira/kobo, and Paystack payment references. Raw card numbers are entered exclusively within Paystack's encrypted checkout and are never stored by VT Rides.
• Communications & Safety: Pickup/drop-off addresses, intermediate stopovers, in-ride chat messages, trip ratings, and support correspondence.
• Crash & Reliability Diagnostics: Sanitized exception reports and navigation/HTTP status breadcrumbs submitted via POST /api/v1/crash-reports with authorization tokens, API secrets, email addresses, and phone numbers redacted.

3. How We Use & Share Information
We use your data strictly to dispatch rides, match you with KYC-verified Captains, compute upfront fares, process Paystack transactions, send trip push notifications (Firebase Cloud Messaging), prevent fraud, and provide 24/7 customer care. We do NOT sell personal data to advertisers or third parties. Address search checks the on-device Benue Gazetteer first before querying geocoding providers (Mapbox / Geoapify).

4. Data Retention & Account Deletion
We retain account data only while your account is active or as required by Nigerian transport, safety, and tax retention laws. You can permanently delete your account at any time in Profile → Settings → Delete Account (or via https://victoriatravels.com.ng/delete-account), which revokes tokens, clears local credentials, and erases personal profile records via DELETE /api/v1/users/me.

5. Your Rights & Contact
You may access, update, export, or request deletion of your data under NDPA 2023 by contacting support@victoriatravels.com.ng.
''';

  static const String riderTerms = termsAndConditions;

  static const String communityGuidelines = '''
VT Rides Shield™ — Safety & Community Guidelines

1. Mutual Respect & Zero Discrimination
Riders and Captains must treat every passenger, driver, and recipient with dignity. Harassment, threats, discrimination, or abusive language leads to immediate suspension.

2. Road Safety & Vehicle Standards
Wear seatbelts throughout your trip (and approved protective helmets on Bike rides). Do not ask Captains to exceed speed limits, overload vehicles, or violate Nigerian Federal Road Safety Corps (FRSC) regulations.

3. Honest Fares & Cash Settlement
Respect backend-calculated fares, stopover charges, wait fees, and Two-Step Early Drop-Off confirmations. Never coerce a Captain to transport prohibited goods or take unverified off-app payments.

4. Emergency Assistance
During any active trip, use the in-app SOS / Emergency Contacts modal to call local police, security services, or VT Rides 24/7 Support directly. Report non-urgent incidents at support@victoriatravels.com.ng.
''';

  static const String cookiePolicy = '''
Cookie & Local Storage Policy

1. Technologies Covered
Our Flutter mobile apps do not use advertising third-party tracking cookies. Instead, VT Rides uses strictly necessary local storage to preserve session security, offline street search, and accessibility preferences.

2. Storage Categories
• Encrypted Auth Storage (flutter_secure_storage): Holds short-lived JWT access and refresh tokens needed to keep you signed in securely.
• Functional App Preferences (shared_preferences): Stores UI hints, saved recent places, notification history, and legal consent status.
• Offline Benue Gazetteer Cache: Stores versioned street and landmark snapshots using ETag validation (304 Not Modified) so address lookup works smoothly on low-connectivity networks.
• Diagnostics: Non-PII crash breadcrumbs to resolve app errors.

3. Managing Storage
Signing out (POST /api/v1/auth/logout), clearing app storage in Android Settings, or deleting your account immediately removes locally stored session data.
''';

  static const String packageDeliveryTerms = '''
Package & Parcel Delivery Terms of Use

1. Service Scope
Selecting the Delivery Service category dispatches a KYC-verified Captain or bike courier to carry lawful, properly packaged parcels within supported service zones.

2. Weight, Size & Value Limits
• Maximum weight: 20 kg for motorcycle couriers; 50 kg for four-wheel delivery vehicles.
• Maximum motorcycle parcel dimensions: 50 cm x 45 cm x 45 cm.
• Maximum declared consignment value: ₦250,000 unless agreed in writing.

3. Strictly Prohibited Items
Firearms, explosives, flammables, narcotics, counterfeit pharmaceuticals, large cash bundles/bullion, live animals, biohazards, and illegal goods are strictly forbidden. Captains may refuse any suspicious or leaking parcel.

4. Hand-off & Liability
Provide accurate recipient phone numbers. Compensation for verified transit loss or damage caused during an active on-platform trip is capped at the lesser of documented replacement value or ₦50,000, reported within 24 hours via Help & Support or support@victoriatravels.com.ng.
''';

  static const String intellectualProperty = '''
Intellectual Property & Copyright Policy

1. Ownership
All trademarks ("VT Rides", "VT Rides Shield", "Victoria Travels"), application source code, UI components, illustrations, icons, and proprietary data compilations belong to Victoria Travels Bus Company Nigeria Limited or its licensors.

2. Open Map & Gazetteer Attributions
Place search and maps incorporate licensed geographic data from Mapbox, OpenStreetMap contributors (ODbL), GeoNames, Overture Maps, and Wikidata, as listed inside the Map & Place Data Attribution screen.

3. Reporting Claims
Send copyright or trademark notices to support@victoriatravels.com.ng with proof of ownership and specific details.
''';

  static const String promotionsTerms = '''
Promotions, Discounts & Referral Program Terms

1. Eligibility & Application
Promo codes, discounts, and loyalty benefits apply solely to eligible accounts, dates, and vehicle categories stated in each offer.

2. Limitations
Promo credits have no cash withdrawal value, apply once per eligible trip unless stated otherwise, cannot be applied retroactively to completed rides, and expire on the campaign end date.

3. Anti-Abuse
Duplicate accounts, fake GPS activity, or coordinated self-rides forfeit all promotional credits and may lead to account closure.
''';

  static const String accessibilityPolicy = '''
Accessibility Policy & Accommodations

1. Commitment
Victoria Travels Bus Company Nigeria Limited is committed to making VT Rides accessible to passengers with diverse mobility, vision, and communication needs.

2. Platform Features & Feedback
VT Rides respects OS system font-size scaling within safe legibility bounds and supports clear high-contrast UI states, visual & vibration alerts, and in-app text chat alongside phone calls. Service animals and foldable mobility aids are welcome in standard and executive vehicles.

To request accessibility assistance or report an access barrier, email support@victoriatravels.com.ng.
''';

  static const String fareAndRefundPolicy = '''
Fare & Refund Policy

1. Backend Fare Transparency
All ride estimates and settled fares are computed by the VT Rides server based on route distance, duration, category (Standard, Premium, VVIP, Bike, Delivery Service), intermediate stopovers (up to 2 stops), and applicable waiting fees after the complimentary threshold expires.

2. Refunds & Wallet Credits
• Duplicate digital charges verified in our Paystack ledger are refunded to your VT Rides Wallet or original payment source within 3–5 business days.
• Fare disputes (such as unapplied Early Drop-Off recalculations or Captain route deviations) should be submitted within 48 hours of trip completion via Help & Support or support@victoriatravels.com.ng with your trip ID.
''';

  static const String lostAndFoundPolicy = '''
Lost & Found Policy

1. Immediate Steps
Check your trip history for the completed trip and contact Support immediately so our dispatch desk can message or call your Captain while you remain near the drop-off area.

2. Item Recovery & Responsibility
Riders remain responsible for checking seats before exiting any vehicle. Captains who recover forgotten items must coordinate safekeeping or drop-off with VT Rides Customer Support (support@victoriatravels.com.ng / +234 816 479 0120). A modest return delivery fare may apply where the Captain travels back to deliver a recovered item.
''';

  static String forTitle(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('privacy')) return privacyPolicy;
    if (lower.contains('terms & conditions') || lower.contains('terms and conditions')) {
      return termsAndConditions;
    }
    if (lower.contains('rider terms')) return riderTerms;
    if (lower.contains('community') || lower.contains('safety')) {
      return communityGuidelines;
    }
    if (lower.contains('cookie')) return cookiePolicy;
    if (lower.contains('package') || lower.contains('delivery')) {
      return packageDeliveryTerms;
    }
    if (lower.contains('intellectual property')) return intellectualProperty;
    if (lower.contains('promotion') || lower.contains('referral')) {
      return promotionsTerms;
    }
    if (lower.contains('accessibility')) return accessibilityPolicy;
    if (lower.contains('fare') || lower.contains('refund')) {
      return fareAndRefundPolicy;
    }
    if (lower.contains('lost')) return lostAndFoundPolicy;
    return termsAndConditions;
  }
}
