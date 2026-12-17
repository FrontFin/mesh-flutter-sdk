## 1.1.25

### Security
- The WebView allowlist now accepts https pages only and matches exact hosts. Lookalike hosts such as `okx.com.evil.com` no longer pass.
- On Android, the SDK now also checks each page when it commits, because some loads skip the navigation check. A page off the allowlist is replaced with a blank page and `onError` gets `connectionError`.
- The link token URL must use https, also with the allowlist off. An http link token, for example a local dev Link, now fails with `connectionError`.
- The JS bridge now drops messages from other pages. It opens only after the Link page commits (Android) or finishes loading (iOS), and closes as soon as another page starts. On iOS, a Link URL that redirects to another page keeps the bridge open until that page finishes loading. It checks the page the WebView shows, not the sender, so iframes inside Link can still post. The token script writes the tokens once per page, and only on the Link origin.

## 1.1.24

### Fixed
- On Android, every link the SDK opens outside the WebView now opens in its own task, including https wallet links (OKX Wallet, Trust, Rabby, Phantom and others), block explorers, Robinhood Connect and the Play Store fallback. OKX Wallet no longer ignores the link when it is already running in the background.

## 1.1.23

### Fixed
- "View transaction" now opens the block explorer in the external browser. Supported explorers are on the externally opened list.

## 1.1.22

### Fixed
- On Android, wallet apps now open in their own task. Uniswap no longer hides the host app when it returns, so users land back in the host app after they approve.

### Changed
- Adds the `android_intent_plus` dependency.

## 1.1.21

### Fixed
- SafePal, Tangem, Zerion, Rainbow and ZenGo now open their wallet app on Android instead of staying on "Waiting for wallet...".
- If SafePal, Tangem or Zerion is not installed on Android, the Play Store opens.

### Changed
- Add `safepalwallet`, `tangem` and `zerion` to the `LSApplicationQueriesSchemes` list in your iOS `Info.plist`.

## 1.1.20

### Fixed
- Phantom links on `phantom.com` now open the Phantom app instead of being blocked. Links on `phantom.app` still work.

## 1.1.19

### Fixed
- The SDK no longer logs navigation URLs with their query string, such as the link token or OAuth `code` and `state`.
- Release builds no longer print SDK logs. Debug builds still do.

## 1.1.18

### Fixed
- Robinhood Connect now opens outside the webview (in the Robinhood app, or the browser if the app isn't installed), so Link can finish the deposit when the user comes back.

## 1.1.17

### Fixed
- Bitcoin.com Wallet, Blockchain.com Wallet and Tonkeeper deep links now open the wallet on iOS and Android instead of being blocked.

### Changed
- Add `bitcoincom` and `blockchain-wallet` to the `LSApplicationQueriesSchemes` list in your iOS `Info.plist`.

## 1.1.16

### Fixed
- On the latest Link, the wallet app now opens on approve, not just on connect.

## 1.1.15

### Added
- Link can now load pages on `*.meshpay.com` subdomains.

## 1.1.14

### Added
- `WithdrawalRequestedEvent` in `onEvent`, sent when a user confirms a withdrawal in Link, with its `transferId` and `status`.

### Fixed
- The Link page now closes when Link v3 sends `close` without a payload, as it does after a withdrawal. It finishes as `MeshSuccess` with page `unknown`.
- The result is delivered once and only the Link page is popped, even if `close` repeats, the exit dialog is open, or the host already popped Link.

## 1.1.13

### Fixed
- Base, Bitget Wallet and OKX Wallet (`okxwallet://`) deep links now open the wallet on Android instead of being blocked.

### Changed
- README and the example app: added `okxwallet` to the iOS `LSApplicationQueriesSchemes` list.

## 1.1.12

### Removed
- Dropped the Revolut sandbox origin added in 1.1.11. Revolut Connect still opens against prod.

## 1.1.11

### Fixed
- Revolut Connect now opens.

## 1.1.10

### Fixed
- Robinhood Wallet now opens from the wallet selection screen. Its `robinhood-wallet://` deep link was not in the allowed native schemes, so the WebView blocked it instead of launching the app.

### Changed
- README: added `robinhood-wallet` to the documented iOS `LSApplicationQueriesSchemes` list, keeping it in sync with the allowed native schemes.

## 1.1.9

### Fixed
- MetaMask now opens from the wallet selection screen. Its in-wallet browser deep link was not recognised, so the WebView blocked it instead of launching the app.

## 1.1.8

### Added
- Enriched existing SDK events with additional optional fields from the Link event contract.
- Send `platform=flutter` query parameter to the Link UI.

### Fixed
- Events with sparse payloads are no longer dropped.

## 1.1.7

### Removed
- Removed hardcoded partner origins from the whitelisted origins list.

## 1.1.6

### Added
- BybitPay (`https://i.bybit.com`), Kraken Pay (`https://krak.app`), Crypto.com Pay (`https://js.crypto.com`), and Cash App Pay (`https://cash.app`) added to the externally-opened origins list, enabling the hosted-QR deposit and pay flows to open the partner app or browser correctly.
- `bybit`, `cryptocom`, `krakenpay`, `cashapp` added to `allowedNativeSchemes` for custom-scheme deep link support.
- iOS platform setup section added to README documenting the `LSApplicationQueriesSchemes` entries required in client apps.

### Fixed
- `isExternallyOpenedOrigin` now compares scheme and host exactly (via URI parsing) instead of string-prefix matching, preventing lookalike-domain bypasses.

## 1.1.5

### Added
- `pay.coinbase.com` is now opened in the external browser, enabling the Coinbase Pay ramp fallback flow to complete passkey 2FA on devices where it is not supported inside the WebView.

## 1.1.4

### Fixed
- `window.accessTokens` is now injected as a stringified JSON string so the Link UI can call `JSON.parse()` on it, matching the expected contract.

## 1.1.3

- Expose `tokenId` field in `AccountToken` entity, required for Mesh’s Managed Token system (MMT).

## 1.1.2

- Enables opening Mesh OAuth redirect URLs in an external browser.

## 1.1.1

- Fixes a Flutter navigation bug caused by BuildContext shadowing in the close/exit dialog flow.

## 1.1.0

- Enabling system language, fiat currency display, and theme selection through MeshConfiguration.

## 1.0.0

- Added additional externally opened urls to open native apps.

## 0.0.3

- Added Spanish (es) and Portuguese (pt) localizations to the SDK.
- Added a fallback to English (en) if a supported locale was not found.

## 0.0.2

- Version release from CI

## 0.0.1

- Initial release
