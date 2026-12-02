import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/src/util/constants.dart';

void main() {
  group('isExternallyOpenedOrigin', () {
    test('Returns true for WalletConnect hosts of SafePal, Tangem, Zerion, '
        'Rainbow and ZenGo', () {
      for (final url in [
        'https://link.safepal.io/wc?uri=wc%3Aabc',
        'https://app.tangem.com/wc?uri=wc%3Aabc',
        'https://wallet.zerion.io/wc?uri=wc%3Aabc',
        'https://rnbwapp.com/wc?uri=wc%3Aabc',
        'https://get.zengo.com/wc?uri=wc%3Aabc',
      ]) {
        expect(isExternallyOpenedOrigin(url), isTrue, reason: url);
      }
      expect(
        isExternallyOpenedOrigin('https://link.safepal.io.evil.com/'),
        isFalse,
      );
    });

    test('Returns true for block explorer transaction links', () {
      for (final url in [
        'https://etherscan.io/tx/0xabc',
        'https://optimistic.etherscan.io/tx/0xabc',
        'https://sepolia.etherscan.io/tx/0xabc',
        'https://basescan.org/tx/0xabc',
        'https://sepolia.basescan.org/tx/0xabc',
        'https://arbiscan.io/tx/0xabc',
        'https://bscscan.com/tx/0xabc',
        'https://polygonscan.com/tx/0xabc',
        'https://snowtrace.io/tx/0xabc',
        'https://scrollscan.com/tx/0xabc',
        'https://blastscan.io/tx/0xabc',
        'https://lineascan.build/tx/0xabc',
        'https://explorer.zora.energy/tx/0xabc',
        'https://explorer.inkonchain.com/tx/0xabc',
        'https://explorer.arc.io/tx/0xabc',
        'https://robinhoodchain.blockscout.com/tx/0xabc',
        'https://solscan.io/tx/abc',
        'https://tronscan.org/#/transaction/abc',
        'https://mempool.space/tx/abc',
        'https://mempool.space/testnet4/tx/abc',
        'https://tonviewer.com/transaction/abc',
        'https://livenet.xrpl.org/transactions/abc',
      ]) {
        expect(isExternallyOpenedOrigin(url), isTrue, reason: url);
      }
      for (final url in [
        'https://basescan.org.evil.com/tx/0xabc',
        'http://basescan.org/tx/0xabc',
      ]) {
        expect(isExternallyOpenedOrigin(url), isFalse, reason: url);
      }
    });

    test('Returns true for whitelisted origins', () {
      expect(
        isExternallyOpenedOrigin('https://link.trustwallet.com/something'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://coinbase.com/something'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://www.coinbase.com/something'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://login.coinbase.com/something'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://pay.coinbase.com/something'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin(
          'https://api.cb-device-intelligence.com/something',
        ),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin(
          'https://exodus.com/m/wc?uri=wc%3A935389b9989400492b52a78a14f5a514',
        ),
        isTrue,
      );
      expect(isExternallyOpenedOrigin('https://i.bybit.com/1TYabIso'), isTrue);
      expect(
        isExternallyOpenedOrigin('https://krak.app/request/abc123'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin(
          'https://js.crypto.com/sdk/payments/checkout/set_wallet?id=abc',
        ),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://cash.app/launch/abc123'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://ramp.revolut.com/order/abc123'),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin(
          'https://applink.robinhood.com/u/connect?applicationId=abc',
        ),
        isTrue,
      );
    });

    // The real value the backend serves for MetaMask's in-wallet browser, so a
    // change to the catalog shows up here.
    test('Returns true for the MetaMask in-wallet browser link', () {
      expect(
        isExternallyOpenedOrigin(
          'https://link.metamask.io/dapp/link.meshconnect.com/dapp/eyJhIjoiYiJ9',
        ),
        isTrue,
      );
    });

    // The real values the backend serves for these wallets on Android.
    test('Returns true for the Base in-wallet browser link', () {
      expect(
        isExternallyOpenedOrigin(
          'https://base.app/app/https%3A%2F%2Flink.meshconnect.com',
        ),
        isTrue,
      );
    });

    test('Returns true for the Bitget Wallet links', () {
      expect(
        isExternallyOpenedOrigin(
          'https://bkcode.vip?action=dapp&url=https%3A%2F%2Flink.meshconnect.com',
        ),
        isTrue,
      );
      expect(
        isExternallyOpenedOrigin('https://bkapp.vip/wc?uri=wc%3Aabc'),
        isTrue,
      );
    });

    test('Returns false for Base and Bitget lookalikes', () {
      expect(isExternallyOpenedOrigin('https://evilbase.app/app/x'), isFalse);
      expect(
        isExternallyOpenedOrigin('https://base.app.evil.com/app/x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://bkcode.vip.evil.com/?url=x'),
        isFalse,
      );
      expect(isExternallyOpenedOrigin('http://bkapp.vip/wc'), isFalse);
    });

    // The values the wallet catalog serves for these wallets.
    test('Returns true for the Tonkeeper link', () {
      expect(
        isExternallyOpenedOrigin(
          'https://app.tonkeeper.com/dapp/https%3A%2F%2Flink.meshconnect.com',
        ),
        isTrue,
      );
    });

    test('Returns true for the Bitcoin.com Wallet link on iOS', () {
      expect(
        isExternallyOpenedOrigin(
          'https://branch.wallet.bitcoin.com/?uri=wc%3Aabc',
        ),
        isTrue,
      );
    });

    test('Returns false for Tonkeeper and Bitcoin.com lookalikes', () {
      expect(isExternallyOpenedOrigin('https://tonkeeper.com/dapp/x'), isFalse);
      expect(
        isExternallyOpenedOrigin('https://app.tonkeeper.com.evil.com/dapp/x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://evilapp.tonkeeper.com/dapp/x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('http://app.tonkeeper.com/dapp/x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://wallet.bitcoin.com/?uri=x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://branch.wallet.bitcoin.com.evil.com/'),
        isFalse,
      );
    });

    test(
      'Returns true for the Phantom links (phantom.app and phantom.com)',
      () {
        expect(
          isExternallyOpenedOrigin('https://phantom.app/ul/browse/x'),
          isTrue,
        );
        expect(
          isExternallyOpenedOrigin('https://phantom.com/ul/browse/x'),
          isTrue,
        );
      },
    );

    test('Returns false for Phantom lookalikes', () {
      expect(
        isExternallyOpenedOrigin('https://phantom.com.evil.com/ul/browse/x'),
        isFalse,
      );
      expect(isExternallyOpenedOrigin('https://evilphantom.com/ul/x'), isFalse);
      expect(isExternallyOpenedOrigin('http://phantom.com/ul/x'), isFalse);
    });

    test('Returns false for about:blank', () {
      expect(isExternallyOpenedOrigin('about:blank'), isFalse);
    });

    test('Returns false for non-whitelisted origins', () {
      expect(isExternallyOpenedOrigin('https://example.com'), isFalse);
      expect(isExternallyOpenedOrigin('http://meshconnect.com'), isFalse);
      expect(isExternallyOpenedOrigin('ftp://getfront.com'), isFalse);
      expect(isExternallyOpenedOrigin('meshconnect://'), isFalse);
    });

    test('Returns false for lookalike domains (host-prefix attack)', () {
      expect(
        isExternallyOpenedOrigin('https://i.bybit.com.evil.com/path'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://cash.app.evil.com/launch/abc'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://link.trustwallet.com.evil.com/wc'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://link.metamask.io.evil.com/dapp/x'),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://ramp.revolut.com.evil.com/order/1'),
        isFalse,
      );
    });

    test('Returns false for lookalike paths (path-prefix attack)', () {
      expect(
        isExternallyOpenedOrigin(
          'https://sandbox.meshconnect.com/authorize/CoinbaseEvil',
        ),
        isFalse,
      );
      expect(
        isExternallyOpenedOrigin('https://go.rabby.io/mobileEvil/path'),
        isFalse,
      );
    });

    group('OAuth redirect regex', () {
      test('Returns true for matching subdomain and path', () {
        expect(
          isExternallyOpenedOrigin(
            'https://integration-api.meshconnect.com/api/v1/catalog/oauth/redirect/coinbase',
          ),
          isTrue,
        );
        expect(
          isExternallyOpenedOrigin(
            'https://sandbox-api.meshconnect.com/api/v1/catalog/oauth/redirect/some-provider',
          ),
          isTrue,
        );
      });

      test(
        'Returns true for variable path prefix before /catalog/oauth/redirect/',
        () {
          expect(
            isExternallyOpenedOrigin(
              'https://integration-api.meshconnect.com/api/v2/catalog/oauth/redirect/coinbase',
            ),
            isTrue,
          );
          expect(
            isExternallyOpenedOrigin(
              'https://integration-api.meshconnect.com/v3/catalog/oauth/redirect/coinbase',
            ),
            isTrue,
          );
          expect(
            isExternallyOpenedOrigin(
              'https://sandbox-api.meshconnect.com/some/nested/path/catalog/oauth/redirect/provider',
            ),
            isTrue,
          );
        },
      );

      test('Returns false when path does not match', () {
        expect(
          isExternallyOpenedOrigin(
            'https://integration-api.meshconnect.com/api/v1/catalog/oauth/other',
          ),
          isFalse,
        );
        expect(
          isExternallyOpenedOrigin(
            'https://integration-api.meshconnect.com/api/v1/catalog/oauth/redirect',
          ),
          isFalse,
        );
      });

      test('Returns false for non-meshconnect.com domains', () {
        expect(
          isExternallyOpenedOrigin(
            'https://integration-api.evil.com/api/v1/catalog/oauth/redirect/x',
          ),
          isFalse,
        );
        expect(
          isExternallyOpenedOrigin(
            'https://integration-api.meshconnect.com.evil.com/api/v1/catalog/oauth/redirect/x',
          ),
          isFalse,
        );
      });

      test('Returns false for bare meshconnect.com (no subdomain)', () {
        expect(
          isExternallyOpenedOrigin(
            'https://meshconnect.com/api/v1/catalog/oauth/redirect/x',
          ),
          isFalse,
        );
      });
    });

    group('MFS (Link v3) OAuth redirect regex', () {
      test('Returns true for child-session redirect URLs', () {
        expect(
          isExternallyOpenedOrigin(
            'https://api.meshpay.com/v2/sessions/a/child-sessions/b:redirect',
          ),
          isTrue,
        );
        expect(
          isExternallyOpenedOrigin(
            'https://api.sandbox.meshpay.com/v2/sessions/a/child-sessions/b:redirect?t=1',
          ),
          isTrue,
        );
      });

      test('Returns false for :redirect prefix lookalikes', () {
        expect(
          isExternallyOpenedOrigin(
            'https://api.meshpay.com/v2/sessions/a/child-sessions/b:redirectevil',
          ),
          isFalse,
        );
      });

      test('Returns false for non-api or non-meshpay.com hosts', () {
        expect(
          isExternallyOpenedOrigin(
            'https://link.meshpay.com/v2/sessions/a/child-sessions/b:redirect',
          ),
          isFalse,
        );
        expect(
          isExternallyOpenedOrigin(
            'https://api.meshpay.com.evil.com/v2/sessions/a/child-sessions/b:redirect',
          ),
          isFalse,
        );
      });
    });
  });
}
