# Purchase feedback — 2026-10-04

Settings, Analytics, and History now present native alerts for purchase or restore failures. Feedback belongs to the screen that initiated the action, so hidden tabs do not present duplicate alerts. Dismissing an alert clears it. Purchase/restore buttons are disabled during an active request, and the manager also rejects concurrent requests.

Product loading failures and unavailable products no longer silently return. Pending purchases explain that confirmation is required; the existing transaction listener still handles eventual approval. User cancellation does not show an error. Restore reports verified success, no matching purchase, verification failure, or an App Store error. Only verified, non-revoked transactions grant Pro access. Product ID and normal StoreKit entitlement storage remain unchanged.

## Local validation

`summitTests/PurchaseManagerTests.swift` uses Apple's StoreKitTest framework and a fixture bundled only in the test target. Tests do not enable simulated purchases in the production scheme.

All 10 purchase tests and all 31 existing unit tests passed on the iOS 26 QA simulator:

- Purchase failure followed by successful retry.
- Product-loading failure and an empty product catalog.
- Purchase cancellation without an error alert.
- Pending approval without premature Pro access.
- Unverified purchase without Pro access.
- Restore failure and restore cancellation.
- Restore with no purchase and successful restoration of a verified purchase.

The unsigned iOS device Release build succeeded. Its production bundle contains the privacy manifest and excludes the new `SummitPurchases.storekit` test fixture. The pre-existing root StoreKit configuration resource remains unchanged; no production scheme enables simulated purchases.

## Remaining device check

Before release, use TestFlight or a development build with StoreKit configuration disabled and an Apple sandbox tester. Confirm the actual App Store Connect product price, successful purchase and Pro unlock, cancellation, restoration after reinstall using disposable data, and entitlement persistence after relaunch. Check alerts from Settings, Analytics, and History on iPhone and iPad. Local StoreKit tests do not certify the real App Store sandbox.
