import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_sdk_flutter/mesh_sdk_flutter.dart';

void main() {
  group('MeshEvent.fromJson', () {
    group('Simple events (no payload)', () {
      test('parses LoadedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'loaded',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<LoadedEvent>());
      });

      test('parses CredentialsEnteredEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'credentialsEntered',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<CredentialsEnteredEvent>());
      });

      test('parses TransferStartedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferStarted',
          'payload': {
            'integrationName': 'Coinbase',
            'integrationType': 'exchange',
          },
        });
        expect(event, isA<TransferStartedEvent>());
        final started = event! as TransferStartedEvent;
        expect(started.integrationName, 'Coinbase');
        expect(started.integrationType, 'exchange');
      });

      test('parses TransferStartedEvent from a flat v2 message', () {
        // v2 messages have no nested 'payload' key: fields live at the root.
        final event = MeshEvent.fromJson({
          'type': 'transferStarted',
          'integrationName': 'Coinbase',
          'integrationType': 'exchange',
        });
        expect(event, isA<TransferStartedEvent>());
        final started = event! as TransferStartedEvent;
        expect(started.integrationName, 'Coinbase');
        expect(started.integrationType, 'exchange');
      });

      test('parses VerifyDonePageEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'verifyDonePage',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<VerifyDonePageEvent>());
      });

      test('parses VerifyWalletRejectedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'verifyWalletRejected',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<VerifyWalletRejectedEvent>());
      });

      test('parses LegalTermsViewedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'legalTermsViewed',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<LegalTermsViewedEvent>());
      });

      test('parses SeeWhatHappenedClickedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'seeWhatHappenedClicked',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<SeeWhatHappenedClickedEvent>());
      });

      test('parses FundingOptionsUpdatedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'fundingOptionsUpdated',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<FundingOptionsUpdatedEvent>());
      });

      test('parses FundingOptionsViewedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'fundingOptionsViewed',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<FundingOptionsViewedEvent>());
      });

      test('parses GasIncreaseWarningEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'gasIncreaseWarning',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<GasIncreaseWarningEvent>());
      });
    });

    group('Events with structured payload', () {
      test('parses IntegrationSelectedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'integrationSelected',
          'payload': {
            'integrationType': 'robinhood',
            'integrationName': 'Robinhood',
          },
        });

        expect(event, isA<IntegrationSelectedEvent>());
        final selected = event! as IntegrationSelectedEvent;
        expect(selected.type, 'robinhood');
        expect(selected.name, 'Robinhood');
      });

      test('parses IntegrationConnectionErrorEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'integrationConnectionError',
          'payload': {'errorMessage': 'Invalid credentials'},
        });

        expect(event, isA<IntegrationConnectionErrorEvent>());
        final error = event! as IntegrationConnectionErrorEvent;
        expect(error.errorMessage, 'Invalid credentials');
      });

      test('parses TransferPreviewedEvent with all fields', () {
        final event = MeshEvent.fromJson({
          'type': 'transferPreviewed',
          'payload': {
            'amount': 100.5,
            'symbol': 'ETH',
            'toAddress': '0x123abc',
            'networkId': 'ethereum',
            'previewId': 'preview-123',
            'networkName': 'Ethereum Mainnet',
            'amountInFiat': 250.75,
            'estimatedNetworkGasFee': {
              'fee': 0.005,
              'feeCurrency': 'ETH',
              'feeInFiat': 12.5,
            },
          },
        });

        expect(event, isA<TransferPreviewedEvent>());
        final preview = event! as TransferPreviewedEvent;
        expect(preview.amount, 100.5);
        expect(preview.symbol, 'ETH');
        expect(preview.toAddress, '0x123abc');
        expect(preview.networkId, 'ethereum');
        expect(preview.previewId, 'preview-123');
        expect(preview.networkName, 'Ethereum Mainnet');
        expect(preview.amountInFiat, 250.75);
        expect(preview.estimatedNetworkGasFee?.fee, 0.005);
        expect(preview.estimatedNetworkGasFee?.feeCurrency, 'ETH');
        expect(preview.estimatedNetworkGasFee?.feeInFiat, 12.5);
      });

      test('parses TransferPreviewedEvent with minimal fields', () {
        final event = MeshEvent.fromJson({
          'type': 'transferPreviewed',
          'payload': {
            'amount': 50,
            'symbol': 'BTC',
            'toAddress': 'bc1q...',
            'networkId': 'bitcoin',
            'previewId': 'preview-456',
          },
        });

        expect(event, isA<TransferPreviewedEvent>());
        final preview = event! as TransferPreviewedEvent;
        expect(preview.amount, 50.0);
        expect(preview.networkName, isNull);
        expect(preview.amountInFiat, isNull);
        expect(preview.estimatedNetworkGasFee, isNull);
      });

      test('parses TransferPreviewedEvent cryptocurrencyFundingOptions', () {
        final event = MeshEvent.fromJson({
          'type': 'transferPreviewed',
          'payload': {
            'amount': 100,
            'symbol': 'USDC',
            'toAddress': '0xabc',
            'networkId': 'ethereum',
            'previewId': 'preview-789',
            'cryptocurrencyFundingOptions': [
              {
                'cryptocurrencyFundingOptionType': 'card',
                'name': 'Visa',
                'usedAmountInFiat': 25.5,
                'cryptocurrencySymbol': 'USDC',
                'fee': {
                  'amountInFiat': 1.5,
                  'fiatSymbol': 'USD',
                  'isInclusive': false,
                },
              },
            ],
          },
        });

        expect(event, isA<TransferPreviewedEvent>());
        final preview = event! as TransferPreviewedEvent;
        expect(preview.cryptocurrencyFundingOptions, hasLength(1));
        final option = preview.cryptocurrencyFundingOptions!.first;
        expect(option.cryptocurrencyFundingOptionType, 'card');
        expect(option.name, 'Visa');
        expect(option.usedAmountInFiat, 25.5);
        expect(option.cryptocurrencySymbol, 'USDC');
        expect(option.fee?.amountInFiat, 1.5);
        expect(option.fee?.fiatSymbol, 'USD');
        expect(option.fee?.isInclusive, false);
      });

      test('parses TransferPreviewErrorEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferPreviewError',
          'payload': {'errorMessage': 'Insufficient balance'},
        });

        expect(event, isA<TransferPreviewErrorEvent>());
        expect(
          (event! as TransferPreviewErrorEvent).errorMessage,
          'Insufficient balance',
        );
      });

      test('parses TransferExecutionErrorEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferExecutionError',
          'payload': {'errorMessage': 'Transaction failed'},
        });

        expect(event, isA<TransferExecutionErrorEvent>());
        expect(
          (event! as TransferExecutionErrorEvent).errorMessage,
          'Transaction failed',
        );
      });

      test('parses TransferInitiatedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferInitiated',
          'payload': {
            'integrationName': 'Coinbase',
            'status': 'pending',
            'integrationType': 'exchange',
          },
        });

        expect(event, isA<TransferInitiatedEvent>());
        final initiated = event! as TransferInitiatedEvent;
        expect(initiated.integrationName, 'Coinbase');
        expect(initiated.status, 'pending');
        expect(initiated.integrationType, 'exchange');
      });

      test('parses TransferExecutedEvent with pending status', () {
        final event = MeshEvent.fromJson({
          'type': 'transferExecuted',
          'payload': {
            'status': 'pending',
            'txId': 'tx-123',
            'fromAddress': '0xfrom',
            'toAddress': '0xto',
            'symbol': 'USDC',
            'amount': 1000,
            'networkId': 'polygon',
          },
        });

        expect(event, isA<TransferExecutedEvent>());
        final executed = event! as TransferExecutedEvent;
        expect(executed.status, TransferExecutedStatus.pending);
        expect(executed.txId, 'tx-123');
        expect(executed.fromAddress, '0xfrom');
        expect(executed.toAddress, '0xto');
        expect(executed.symbol, 'USDC');
        expect(executed.amount, 1000.0);
        expect(executed.networkId, 'polygon');
      });

      test('parses TransferExecutedEvent with success status', () {
        final event = MeshEvent.fromJson({
          'type': 'transferExecuted',
          'payload': {
            'status': 'success',
            'txId': 'tx-456',
            'fromAddress': '0xfrom',
            'toAddress': '0xto',
            'symbol': 'ETH',
            'amount': 0.5,
            'networkId': 'ethereum',
          },
        });

        expect(event, isA<TransferExecutedEvent>());
        expect(
          (event! as TransferExecutedEvent).status,
          TransferExecutedStatus.success,
        );
      });

      test('parses TransferNoEligibleAssetsEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferNoEligibleAssets',
          'payload': {
            'integrationName': 'Binance',
            'integrationType': 'exchange',
            'noAssetsType': 'insufficient_balance',
            'arrayOfTokensHeld': [
              {
                'symbol': 'BTC',
                'amount': 0.001,
                'amountInFiat': 50.0,
                'ineligibilityReason': 'Below minimum',
              },
            ],
          },
        });

        expect(event, isA<TransferNoEligibleAssetsEvent>());
        final noAssets = event! as TransferNoEligibleAssetsEvent;
        expect(noAssets.integrationName, 'Binance');
        expect(noAssets.integrationType, 'exchange');
        expect(noAssets.noAssetsType, 'insufficient_balance');
        expect(noAssets.arrayOfTokensHeld, hasLength(1));
        expect(noAssets.arrayOfTokensHeld.first.symbol, 'BTC');
        expect(noAssets.arrayOfTokensHeld.first.amount, 0.001);
      });

      test('parses WalletMessageSignedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'walletMessageSigned',
          'payload': {
            'signedMessageHash': '0xhash123',
            'message': 'Sign this message',
            'address': '0xwallet',
            'timeStamp': 1699999999,
            'isVerified': true,
          },
        });

        expect(event, isA<WalletMessageSignedEvent>());
        final signed = event! as WalletMessageSignedEvent;
        expect(signed.signedMessageHash, '0xhash123');
        expect(signed.message, 'Sign this message');
        expect(signed.address, '0xwallet');
        expect(signed.timeStamp, 1699999999);
        expect(signed.isVerified, true);
      });

      test('parses ExecuteFundingStepEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'executeFundingStep',
          'payload': {
            'cryptocurrencyFundingOptionType': 'card',
            'status': 'completed',
            'errorMessage': null,
          },
        });

        expect(event, isA<ExecuteFundingStepEvent>());
        final funding = event! as ExecuteFundingStepEvent;
        expect(funding.cryptocurrencyFundingOptionType, 'card');
        expect(funding.status, 'completed');
        expect(funding.errorMessage, isNull);
      });

      test('parses LinkTransferQrGeneratedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'linkTransferQRGenerated',
          'payload': {
            'token': 'USDC',
            'network': 'ethereum',
            'toAddress': '0xrecipient',
            'qrUrl': 'https://qr.example.com/123',
          },
        });

        expect(event, isA<LinkTransferQrGeneratedEvent>());
        final qr = event! as LinkTransferQrGeneratedEvent;
        expect(qr.token, 'USDC');
        expect(qr.network, 'ethereum');
        expect(qr.toAddress, '0xrecipient');
        expect(qr.qrUrl, 'https://qr.example.com/123');
      });
    });

    group('HomePageMethodSelectedEvent', () {
      test('parses with embedded method', () {
        final event = MeshEvent.fromJson({
          'type': 'methodSelected',
          'payload': {'method': 'embedded'},
        });

        expect(event, isA<HomePageMethodSelectedEvent>());
        expect(
          (event! as HomePageMethodSelectedEvent).method,
          HomePageMethod.embedded,
        );
      });

      test('parses with manual method', () {
        final event = MeshEvent.fromJson({
          'type': 'methodSelected',
          'payload': {'method': 'manual'},
        });

        expect(event, isA<HomePageMethodSelectedEvent>());
        expect(
          (event! as HomePageMethodSelectedEvent).method,
          HomePageMethod.manual,
        );
      });

      test('parses with buy method', () {
        final event = MeshEvent.fromJson({
          'type': 'methodSelected',
          'payload': {'method': 'buy'},
        });

        expect(event, isA<HomePageMethodSelectedEvent>());
        expect(
          (event! as HomePageMethodSelectedEvent).method,
          HomePageMethod.buy,
        );
      });

      test('defaults to embedded for unknown method', () {
        final event = MeshEvent.fromJson({
          'type': 'methodSelected',
          'payload': {'method': 'unknown_method'},
        });

        expect(event, isA<HomePageMethodSelectedEvent>());
        expect(
          (event! as HomePageMethodSelectedEvent).method,
          HomePageMethod.embedded,
        );
      });
    });

    group('Raw payload events', () {
      test('parses IntegrationMfaEnteredEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'integrationMfaEntered',
          'payload': {'mfaCode': '123456'},
        });

        expect(event, isA<IntegrationMfaEnteredEvent>());
        expect((event! as IntegrationMfaEnteredEvent).rawPayload, {
          'mfaCode': '123456',
        });
      });

      test('parses IntegrationOAuthStartedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'integrationOAuthStarted',
          'payload': {'provider': 'google'},
        });

        expect(event, isA<IntegrationOAuthStartedEvent>());
      });

      test('parses ConnectionDeclinedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'connectionDeclined',
          'payload': {
            'integrationName': 'Coinbase',
            'reason': 'user_cancelled',
          },
        });

        expect(event, isA<ConnectionDeclinedEvent>());
        final declined = event! as ConnectionDeclinedEvent;
        expect(declined.integrationName, 'Coinbase');
        expect(declined.reason, 'user_cancelled');
        expect(declined.rawPayload, {
          'integrationName': 'Coinbase',
          'reason': 'user_cancelled',
        });
      });

      test('parses TransferDeclinedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'transferDeclined',
          'payload': {'integrationName': 'Coinbase', 'status': 'declined'},
        });

        expect(event, isA<TransferDeclinedEvent>());
        final declined = event! as TransferDeclinedEvent;
        expect(declined.integrationName, 'Coinbase');
        expect(declined.status, 'declined');
        expect(declined.rawPayload, {
          'integrationName': 'Coinbase',
          'status': 'declined',
        });
      });
    });

    group('New v2 events', () {
      test('parses ConnectionUnavailableEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'connectionUnavailable',
          'payload': {'integrationName': 'Coinbase', 'reason': 'maintenance'},
        });

        expect(event, isA<ConnectionUnavailableEvent>());
        final unavailable = event! as ConnectionUnavailableEvent;
        expect(unavailable.integrationName, 'Coinbase');
        expect(unavailable.reason, 'maintenance');
        expect(unavailable.rawPayload, {
          'integrationName': 'Coinbase',
          'reason': 'maintenance',
        });
      });

      test('parses IntegrationMfaRequiredEvent (no payload)', () {
        final event = MeshEvent.fromJson({
          'type': 'integrationMfaRequired',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<IntegrationMfaRequiredEvent>());
      });

      test('parses PageLoadedEvent with the page name', () {
        final payload = {'page': 'catalog'};
        final event = MeshEvent.fromJson({
          'type': 'pageLoaded',
          'payload': payload,
        });
        expect(event, isA<PageLoadedEvent>());
        final pageLoaded = event! as PageLoadedEvent;
        expect(pageLoaded.page, 'catalog');
        expect(pageLoaded.rawPayload, payload);
      });

      test('parses PageLoadedEvent without a page', () {
        final event = MeshEvent.fromJson({
          'type': 'pageLoaded',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<PageLoadedEvent>());
        expect((event! as PageLoadedEvent).page, isNull);
      });

      test('parses HomePageLoadedEvent', () {
        final event = MeshEvent.fromJson({
          'type': 'homePageLoaded',
          'payload': <String, dynamic>{},
        });
        expect(event, isA<HomePageLoadedEvent>());
      });

      test('parses DefiWalletErrorEvent with details', () {
        final event = MeshEvent.fromJson({
          'type': 'defiWalletError',
          'payload': {
            'integrationName': 'MetaMask',
            'errorType': 'verifyMismatch',
            'timeStamp': 1712345678,
            'details': {
              'requestedAddress': '0xrequested',
              'connectedAddress': '0xconnected',
              'requestedNetwork': 'ethereum',
              'connectedNetwork': 'polygon',
            },
          },
        });

        expect(event, isA<DefiWalletErrorEvent>());
        final error = event! as DefiWalletErrorEvent;
        expect(error.integrationName, 'MetaMask');
        expect(error.errorType, 'verifyMismatch');
        expect(error.timeStamp, 1712345678);
        expect(error.requestedAddress, '0xrequested');
        expect(error.connectedAddress, '0xconnected');
        expect(error.requestedNetwork, 'ethereum');
        expect(error.connectedNetwork, 'polygon');
      });

      test('parses DefiWalletErrorEvent when timeStamp is a double', () {
        final event = MeshEvent.fromJson({
          'type': 'defiWalletError',
          'payload': {
            'integrationName': 'MetaMask',
            'errorType': 'timeout',
            'timeStamp': 1712345678.0,
            'details': <String, dynamic>{},
          },
        });

        expect(event, isA<DefiWalletErrorEvent>());
        expect((event! as DefiWalletErrorEvent).timeStamp, 1712345678);
      });
    });

    group('WithdrawalRequestedEvent', () {
      for (final status in ['pending', 'success', 'someFutureStatus']) {
        test('parses status "$status" as sent', () {
          final event = MeshEvent.fromJson({
            'type': 'withdrawalRequested',
            'payload': {'transferId': 'transfer-1', 'status': status},
          });

          expect(event, isA<WithdrawalRequestedEvent>());
          final requested = event! as WithdrawalRequestedEvent;
          expect(requested.transferId, 'transfer-1');
          expect(requested.status, status);
        });
      }

      test('returns null without a transferId', () {
        final event = MeshEvent.fromJson({
          'type': 'withdrawalRequested',
          'payload': {'status': 'pending'},
        });
        expect(event, isNull);
      });
    });

    group('Error handling', () {
      test('returns null for unknown event type', () {
        final event = MeshEvent.fromJson({
          'type': 'unknownEventType',
          'payload': <String, dynamic>{},
        });
        expect(event, isNull);
      });

      test('returns null when type is missing', () {
        final event = MeshEvent.fromJson({'payload': <String, dynamic>{}});
        expect(event, isNull);
      });

      test('returns null when type is null', () {
        final event = MeshEvent.fromJson({
          'type': null,
          'payload': <String, dynamic>{},
        });
        expect(event, isNull);
      });

      test('returns null for malformed payload', () {
        // TransferPreviewed requires specific fields
        final event = MeshEvent.fromJson({
          'type': 'transferPreviewed',
          'payload': {'invalid': 'data'},
        });
        expect(event, isNull);
      });
    });
  });
}
