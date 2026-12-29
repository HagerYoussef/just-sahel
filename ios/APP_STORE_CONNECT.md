# Just Sahel — App Store Connect Submission Kit

This document contains everything configured in the iOS project and everything you need to copy into **App Store Connect** when submitting **Just Sahel** (`com.justsahel.app`).

---

## 1. What Was Configured in the Project

- **iOS Bundle Identifier**: Changed from `com.justsahel.app` to `com.justsahel.app` (and `com.justsahel.app.RunnerTests` for tests) across `Debug`, `Release`, and `Profile` in `ios/Runner.xcodeproj/project.pbxproj`, matching Android `applicationId = "com.justsahel.app"`.
- **App Display Name & Localizations** (`ios/Runner/Info.plist`):
  - `CFBundleDisplayName`: `Just Sahel`
  - `CFBundleName`: `Just Sahel`
  - `CFBundleLocalizations`: `en`, `ar`
  - `ITSAppUsesNonExemptEncryption`: `false` (avoids the missing export compliance prompt on every upload)
  - `LSApplicationQueriesSchemes`: `https`, `mailto`, `tel`
- **Privacy Manifest** (`ios/Runner/PrivacyInfo.xcprivacy`, registered in `Runner` resources):
  - Declares `NSPrivacyTracking = false`
  - Declares collected data types linked to the user for App Functionality (Name, Email, Phone, Photos, User Content)
  - Declares Required Reason APIs: `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`) and `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1`)
- **App Icons** (`ios/Runner/Assets.xcassets/AppIcon.appiconset/`):
  - Flattened onto brand warm ivory `#FDFBF7` and exported as 24-bit RGB PNGs (`hasAlpha: no`) across all 21 required sizes including `1024x1024` so App Store Connect validation (`ITMS-90717`) passes.
- **Launch Screen** (`ios/Runner/Base.lproj/LaunchScreen.storyboard`):
  - Updated background color to brand warm ivory `#FDFBF7`.
- **App Review Completeness Fixes**:
  - Wired **Contact Us** in `ProfileScreen` to open a Contact & Support sheet (Email `hello@justsahel.com`, Phone `+20 100 240 0000`, WhatsApp, Support web page `https://justsahel.com/contact`, and Terms of Service `https://justsahel.com/terms`).
  - Made **Terms of Service** and **Privacy Policy** links tappable on `RegisterScreen`.
  - Wired the Share button on `PropertyDetailScreen`, `Open Full Map` and `Explore Concierge Services` on `HomeScreen`, `Request Proposal` on `EventsScreen`, and `Explore Properties` on `UserDashboardScreen`.
  - Removed unimplemented placeholder controls (`TOP UP BALANCE` in `UserDashboardScreen`, unused header/composer placeholder icon buttons in `ChatScreen`).

---

## 2. App Store Connect — App Information

| Field | Value |
| --- | --- |
| **Platform** | iOS |
| **App Name** (30 chars max) | `Just Sahel` |
| **Primary Language** | `English (U.S.)` (add `Arabic` localization as well) |
| **Bundle ID** | `com.justsahel.app` |
| **SKU** | `com.justsahel.app` |
| **Primary Category** | `Travel` |
| **Secondary Category** | `Lifestyle` |
| **Content Rights** | Does not contain third-party content (or confirm rights to listing photos) |

---

## 3. App Store Listing Copy (English)

### Name (max 30 chars)
```text
Just Sahel
```

### Subtitle (max 30 chars)
```text
North Coast Villas & Events
```

### Promotional Text (max 170 chars — editable without a new build)
```text
Hand-picked villas, chalets, homes for sale, and curated events across Egypt's North Coast — with verified owners, transparent pricing, and 24/7 concierge support.
```

### Description (max 4,000 chars)
```text
Just Sahel is Egypt's curated North Coast marketplace — bringing together hand-picked villas, chalets, beach houses, real estate for sale, and summer events from Sidi Abdel Rahman to Marsa Matruh.

Whether you are planning a family escape in Marassi, Hacienda, or Almaza Bay, looking to buy a coastal home, or booking tickets to the season's standout events, Just Sahel keeps every detail clear and verified.

FOR GUESTS
• Browse curated villas, chalets, and beachfront homes across Egypt's North Coast compounds
• Filter stays by compound, dates, guests, bedrooms, price, and amenities
• Book stays seamlessly and track booking status from your dashboard
• Discover and reserve tickets for curated North Coast concerts, beach days, and experiences
• Message hosts and the Just Sahel concierge directly in-app
• Save favorite stays and review properties after your trip

FOR PROPERTY OWNERS & SELLERS
• List rental properties with guided steps, photo uploads, and identity/ownership verification
• Manage bookings, earnings, and payouts from the Owner Dashboard and Wallet
• Publish North Coast homes for sale with detailed finishing, delivery, and payment plans

BUILT FOR TRUST & CONVENIENCE
• Verified owners and transparent EGP pricing
• Available in English and Arabic
• 24/7 concierge support via email, phone, and WhatsApp
• Full account management and instant in-app account deletion
```

### Keywords (max 100 chars, comma-separated, no spaces after commas)
```text
sahel,north coast,egypt,villa,chalet,rental,marassi,hacienda,real estate,events,concierge,vacation
```
*(99 characters)*

---

## 4. App Store Listing Copy (Arabic — العربية)

### Name (max 30 chars)
```text
جست ساحل — Just Sahel
```

### Subtitle (max 30 chars)
```text
فيلات وفعاليات الساحل الشمالي
```

### Promotional Text (max 170 chars)
```text
فيلات وشاليهات مختارة بعناية، عقارات للبيع، وفعاليات الصيف في الساحل الشمالي بمصر — مع ملّاك موثقين وأسعار واضحة ودعم كونسيرج على مدار الساعة.
```

### Description
```text
جست ساحل (Just Sahel) هو منصتك المختارة للساحل الشمالي في مصر — يجمع بين الفيلات والشاليهات والمنازل الساحلية للإيجار، والعقارات المعروضة للبيع، وأبرز فعاليات الصيف من سيدي عبد الرحمن حتى مرسى مطروح.

للضيوف والمسافرين
• تصفح فيلات وشاليهات مختارة في أشهر منتجعات الساحل الشمالي مثل مراسي وهاسيندا وألماظة باي
• ابحث حسب المنتجع والتواريخ وعدد الضيوف والغرف والسعر والمرافق
• احجز إقامتك وتابع حالة الحجز من لوحتك الخاصة
• اكتشف واحجز تذاكر الحفلات والفعاليات والتجارب الصيفية
• تواصل مباشرة مع المضيف وفريق الكونسيرج داخل التطبيق
• احفظ العقارات المفضلة وشارك تقييمك بعد الإقامة

للملّاك والبائعين
• أضف عقارك للإيجار بخطوات بسيطة مع رفع الصور ومستندات التحقق
• تابع الحجوزات والأرباح والتحويلات من لوحة المالك والمحفظة
• انشر عقارك للبيع مع تفاصيل المساحة والتشطيب وخطط السداد

تجربة موثوقة وسلسة
• ملّاك موثقون وأسعار شفافة بالجنيه المصري
• يدعم اللغتين العربية والإنجليزية بالكامل
• دعم كونسيرج على مدار الساعة عبر البريد والهاتف وواتساب
• تحكم كامل في الحساب مع إمكانية حذف الحساب من داخل التطبيق
```

### Keywords (max 100 chars)
```text
الساحل,الساحل الشمالي,فيلا,شاليه,إيجار,عقارات,مراسي,هاسيندا,فعاليات,حفلات,مصر,مصيف
```
*(83 characters)*

---

## 5. Required URLs & Support Contact

Verify all three `https://justsahel.com/*` pages are live before submitting:

- **Privacy Policy URL**: `https://justsahel.com/privacy`
- **Support URL**: `https://justsahel.com/contact`
- **Marketing URL** *(optional)*: `https://justsahel.com`
- **Support Email**: `hello@justsahel.com`
- **Privacy Email**: `privacy@justsahel.com`
- **Legal Email**: `legal@justsahel.com`
- **Support Phone**: `+20 100 240 0000`
- **Company Address**: `16 Road 200, Maadi, Cairo, Egypt`
- **Copyright**: `© 2026 JustSahel`

---

## 6. App Privacy ("Nutrition Labels") Answers

When filling **App Privacy** in App Store Connect:

1. **Do you collect data from this app?** → **Yes**
2. **Data Types Collected** (all **Linked to User**, **Not used for Tracking**, Purpose: **App Functionality**):
   - **Contact Info**:
     - `Name` (First & Last Name at registration/profile)
     - `Email Address` (Account sign-in, OTP verification, notifications)
     - `Phone Number` (Account registration & booking/owner contact)
   - **User Content**:
     - `Photos or Videos` (Profile avatar, rental/sale property photos, and host ID/ownership document photos)
     - `Other User Content` (In-app messages/chat, property reviews, listing descriptions)
   - **Identifiers**:
     - `User ID` (Account identifier returned by backend API)
3. **Financial / Payment Info**:
   - Payments are processed externally by **Paymob** via web checkout (`https://justsahel.com` / external browser); the app does not directly collect or store card numbers.
4. **Data Used to Track You**: **None** (`NSPrivacyTracking = false`).

---

## 7. Age Rating Questionnaire

Answer **No** to violence, sexual content, gambling, etc. Note the following if asked:
- **Unrestricted Web Access**: No (only external links via Safari for Privacy/Terms/Contact/Paymob checkout)
- **User-Generated Content / Messaging**: Users can send messages in chat, leave reviews, and owners submit listings (moderated/reviewed by JustSahel). Depending on your responses for UGC/alcohol at events, Apple typically assigns **12+** or **17+** (note your Privacy Policy states the platform is directed at adults 18+).

---

## 8. App Review Information (Paste into "Notes" in App Store Connect)

1. **Sign-In Required?** → Yes (provide a working demo account in App Store Connect **App Review Information → Sign-in required**, e.g., a test guest/owner email & password so reviewers can test bookings, favorites, chat, and profile).
2. **Notes for App Review** (paste and fill in your demo credentials):

```text
Just Sahel is a marketplace for short-term vacation rentals, real estate listings, and live events on Egypt's North Coast.

Demo Account:
Email: <INSERT_TEST_EMAIL>
Password: <INSERT_TEST_PASSWORD>

Notes:
1. Browsing stays, events, and properties for sale works without signing in.
2. Payments for property stays and event tickets are for real-world physical accommodations and in-person events in Egypt (Guideline 3.1.3(e)), processed securely via Paymob in Safari.
3. Camera and Photo Library permissions are used optionally when a user uploads a profile photo or when a property owner uploads property photos and verification documents (ID / proof of ownership).
4. In-app Account Deletion is available under Profile -> Delete account (permanently deletes the account via DELETE /api/v1/users/me).
```

---

## 9. Screenshots Required by App Store Connect

Capture clean screenshots (without debug banners; `debugShowCheckedModeBanner` is already `false`):
- **iPhone 6.7" / 6.9"** (e.g., iPhone 16 Pro Max / 15 Pro Max — `1320 x 2868` or `1290 x 2796` px) — *Mandatory*
- **iPhone 6.5"** (`1284 x 2778` or `1242 x 2688` px) — *Mandatory if 6.9" isn't provided*
- **iPad 13"** (`2064 x 2752` or `2048 x 2732` px) — *Required because `TARGETED_DEVICE_FAMILY = "1,2"` supports both iPhone and iPad*

Suggested 5 screenshots:
1. Home screen (curated North Coast stays & search)
2. Property detail view (gallery, amenities, nightly pricing)
3. North Coast Events & Experiences
4. Homes for Sale (compounds & payment plans)
5. Profile / Booking History / Bilingual Arabic view

---

## 10. Signing & Uploading to App Store Connect

1. **Select your Apple Developer Team in Xcode**:
   - Open `ios/Runner.xcworkspace` in Xcode.
   - Select **Runner** target → **Signing & Capabilities**.
   - Enable **Automatically manage signing**, select your **Team**, and verify Bundle Identifier is `com.justsahel.app`.
2. **Ensure `com.justsahel.app` App ID exists** in [Apple Developer Portal](https://developer.apple.com/account/resources/identifiers/list) and create the app record in [App Store Connect](https://appstoreconnect.apple.com/).
3. **Bump version/build number before each upload** in `pubspec.yaml` (`version: 1.0.0+1` → `+2`, `+3`, etc.).
4. **Build & Archive**:
   - Via Flutter CLI:
     ```bash
     flutter clean
     flutter pub get
     flutter build ipa --release
     ```
     Then upload `build/ios/ipa/*.ipa` using **Apple Transporter** (from the Mac App Store) or `xcrun altool` / `xcrun notarytool` / Xcode Organizer.
   - Or directly in Xcode: **Product → Destination → Any iOS Device (arm64)** → **Product → Archive** → **Distribute App → App Store Connect → Upload**.
5. **Select the uploaded build** in App Store Connect under your iOS version, attach screenshots, paste the metadata above, and click **Add for Review**.
