import 'package:flutter/foundation.dart';
import 'package:mesh_sdk_flutter/src/util/logger.dart';

/// [debug] exists so tests can check both build types. Release builds always
/// pass false through [kDebugMode].
bool isWhitelistedOrigin(String url, {bool debug = kDebugMode}) {
  if (url == 'about:blank') {
    return true;
  }

  final urlUri = Uri.tryParse(url);
  if (urlUri == null || urlUri.scheme != 'https') {
    return false;
  }

  return _matchesAny(urlUri, _whitelistedOrigins) ||
      (debug && _matchesAny(urlUri, _debugWhitelistedOrigins));
}

bool _matchesAny(Uri urlUri, List<String> origins) {
  for (final origin in origins) {
    if (origin.startsWith('*.')) {
      // Wildcard origin, e.g. "*.meshconnect.com" -> ".meshconnect.com".
      // Keeping the dot stops lookalikes like "evilmeshconnect.com".
      final root = origin.substring(1);
      final host = urlUri.host;
      if (host.endsWith(root) && host.length > root.length) {
        return true;
      }
      continue;
    }

    final originUri = Uri.tryParse(origin);
    if (originUri == null) {
      logger.severe('Invalid whitelisted origin format: $origin');
      continue;
    }

    // Compare scheme, host and port exactly. A prefix match would let
    // lookalikes like https://okx.com.evil.com through.
    if (urlUri.scheme == originUri.scheme &&
        urlUri.host == originUri.host &&
        urlUri.port == originUri.port) {
      return true;
    }
  }

  return false;
}

bool isExternallyOpenedOrigin(String url) {
  try {
    if (url == 'about:blank') {
      return false;
    }

    // Allow OAuth redirect URLs to open externally
    if (_oAuthRedirectRegex.hasMatch(url) ||
        _mfsOAuthRedirectRegex.hasMatch(url)) {
      return true;
    }

    final urlUri = Uri.tryParse(url);
    if (urlUri == null) {
      return false;
    }

    for (final origin in _externallyOpenedOrigins) {
      final originUri = Uri.tryParse(origin);
      if (originUri == null) {
        logger.severe('Invalid externally opened origin format: $origin');
        continue;
      }

      // Compare scheme and host exactly to prevent lookalike attacks
      // (e.g. https://i.bybit.com.evil.com matching https://i.bybit.com).
      if (urlUri.scheme != originUri.scheme || urlUri.host != originUri.host) {
        continue;
      }

      // If the origin specifies a path, the URL path must match it exactly or
      // be nested under it (segment boundary) to prevent path-prefix lookalikes
      // e.g. /authorize/CoinbaseEvil matching /authorize/Coinbase.
      final originPath = originUri.path;
      if (originPath.isNotEmpty && originPath != '/') {
        final urlPath = urlUri.path;
        final normalizedOriginPath = originPath.endsWith('/')
            ? originPath
            : '$originPath/';
        if (urlPath != originPath &&
            !urlPath.startsWith(normalizedOriginPath)) {
          continue;
        }
      }

      return true;
    }

    return false;
  } catch (e) {
    return false;
  }
}

Uri? getStoreUriFromAppUri(Uri uri) {
  final packageId = _playStorePackageByScheme[uri.scheme];
  if (packageId == null) {
    return null;
  }

  return Uri.parse('$_playStoreUrlPrefix$packageId');
}

// dart format off
const _whitelistedOrigins = [
  '*.meshconnect.com',
  '*.getfront.com',
  '*.meshpay.com',
  '*.walletconnect.com',
  '*.walletconnect.org',
  '*.walletlink.org',
  '*.okx.com',
  '*.gemini.com',
  '*.hcaptcha.com',
  '*.robinhood.com',
  '*.google.com',
  'https://meshconnect.com',
  'https://getfront.com',
  'https://walletconnect.com',
  'https://walletconnect.org',
  'https://walletlink.org',
  'https://okx.com',
  'https://gemini.com',
  'https://hcaptcha.com',
  'https://robinhood.com',
  'https://google.com',
  'https://web.getfront.com',
  'https://web.meshconnect.com',
  'https://m.stripe.network',
  'https://js.stripe.com',
  'https://app.usercentrics.eu',
];

// LocalCan hosts for local testing. Allowed in debug builds only.
const _debugWhitelistedOrigins = [
  '*.local',        // LocalCan
  '*.localcan.dev', // LocalCan Public URL
];

const _externallyOpenedOrigins = [
  'https://link.trustwallet.com',   // Trust Wallet
  'https://wallet.uphold.com',      // Uphold
  'https://go.rabby.io/mobile',     // Rabby
  'https://app.binance.com',        // Binance Connect
  'https://web3.okx.com',           // Okx
  'https://base.app',               // Base (in-wallet browser)
  'https://bkcode.vip',             // Bitget Wallet (in-wallet browser)
  'https://bkapp.vip',              // Bitget Wallet (WalletConnect)
  'https://metamask.app.link',      // MetaMask (WalletConnect)
  'https://app.tonkeeper.com',      // Tonkeeper
  'https://branch.wallet.bitcoin.com', // Bitcoin.com Wallet (iOS)
  'https://link.metamask.io',       // MetaMask (in-wallet browser)
  'https://phantom.app',            // Phantom (legacy link)
  'https://phantom.com',            // Phantom
  'https://solflare.com',           // Solflare
  'https://coinbase.com',           // Coinbase
  'https://www.coinbase.com',       // Coinbase
  'https://login.coinbase.com',     // Coinbase
  'https://pay.coinbase.com',       // Coinbase Pay (ramp fallback)
  'https://exodus.com/m/',          // Exodus
  'https://sandbox.meshconnect.com/authorize/Coinbase', // Coinbase on Sandbox
  'https://api.cb-device-intelligence.com',
  'https://i.bybit.com',           // Bybit Pay
  'https://applink.robinhood.com', // Robinhood Connect
  'https://krak.app',              // Kraken Pay
  'https://js.crypto.com',         // Crypto.com Pay
  'https://cash.app',              // Cash App Pay
  'https://link.safepal.io',       // SafePal (WalletConnect)
  'https://app.tangem.com',        // Tangem (WalletConnect)
  'https://wallet.zerion.io',      // Zerion (WalletConnect)
  'https://rnbwapp.com',           // Rainbow (WalletConnect)
  'https://get.zengo.com',         // ZenGo (WalletConnect)
  // Revolut Connect. Prod only: Revolut asked us not to carry their
  // dev/sandbox host in SDK source, so the handoff works against prod Revolut
  // but not against their sandbox.
  'https://ramp.revolut.com',
  // Block explorers for "View transaction". Keep in sync with Link.
  'https://etherscan.io',
  'https://optimistic.etherscan.io',
  'https://sepolia.etherscan.io',
  'https://basescan.org',
  'https://sepolia.basescan.org',
  'https://arbiscan.io',
  'https://bscscan.com',
  'https://polygonscan.com',
  'https://snowtrace.io',
  'https://scrollscan.com',
  'https://blastscan.io',
  'https://lineascan.build',
  'https://explorer.zora.energy',
  'https://explorer.inkonchain.com',
  'https://explorer.arc.io',
  'https://robinhoodchain.blockscout.com',
  'https://solscan.io',
  'https://tronscan.org',
  'https://mempool.space',
  'https://tonviewer.com',
  'https://livenet.xrpl.org',
];
// dart format on

// Matches https://*.meshconnect.com/*/catalog/oauth/redirect/*
final _oAuthRedirectRegex = RegExp(
  r'^https://[^.]+\.meshconnect\.com/.+/catalog/oauth/redirect/.*$',
);

// The Link v3 equivalent: https://api*.meshpay.com/v2/sessions/<id>/child-sessions/<id>:redirect
// Must open externally like its v1/v2 counterpart. The host is whitelisted, so
// without this the redirect renders in the WebView, unloading Link and losing
// the in-flight OAuth session.
// `:redirect` is anchored to the end of the path so a longer sibling endpoint
// (`:redirectSomethingElse`) does not also open externally.
final _mfsOAuthRedirectRegex = RegExp(
  r'^https://api(?:\.[a-z0-9-]+)*\.meshpay\.com'
  r'/v2/sessions/[^/]+/child-sessions/[^/?]+:redirect(?:\?|$)',
);

const _playStoreUrlPrefix = 'https://play.google.com/store/apps/details?id=';

/// Wallet app scheme to Android package id. Used to open the Play Store when
/// the wallet app is not installed.
const _playStorePackageByScheme = {
  'exodus': 'exodusmovement.exodus',
  'safepalwallet': 'io.safepal.wallet',
  'tangem': 'com.tangem.wallet',
  'zerion': 'io.zerion.android',
};

/// Native app URL schemes that may leave the WebView (wallet deep links).
/// Used by `isAppUrlChange` in app_url.dart.
/// Extend when Mesh adds wallet integrations.
const allowedNativeSchemes = {
  'tronlinkoutside',
  'bitcoin',
  'bitcoincom',
  'blockchain-wallet',
  'zengo',
  'okx',
  'okxwallet',
  'uniswap',
  'rainbow',
  'bitkeep',
  'ledgerlive',
  'dfw',
  'exodus',
  'cbwallet',
  'bnc',
  'phantom',
  'trust',
  'metamask',
  'robinhood-wallet',
  'safepalwallet',
  'tangem',
  'zerion',
  // Hosted-QR deposit / pay flows
  'bybit',
  'cryptocom',
  'krakenpay',
  'cashapp',
};
