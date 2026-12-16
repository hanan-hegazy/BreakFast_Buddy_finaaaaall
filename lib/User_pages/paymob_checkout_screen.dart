import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/paymob_config.dart';
import 'package:breakfast_buddy/core/services/paymob_hmac.dart';
import 'package:breakfast_buddy/core/services/paymob_service.dart';

/// In-app Paymob Unified Checkout WebView.
///
/// Displays Paymob's hosted checkout page and intercepts Paymob's redirect
/// back to [PaymobConfig.redirectionUrl] to return a verified
/// [PaymobCallbackOutcome] to the checkout screen.
class PaymobCheckoutScreen extends StatefulWidget {
  final PaymobCheckoutSession session;
  final String paymentMethod;

  const PaymobCheckoutScreen({
    super.key,
    required this.session,
    required this.paymentMethod,
  });

  @override
  State<PaymobCheckoutScreen> createState() => _PaymobCheckoutScreenState();
}

class _PaymobCheckoutScreenState extends State<PaymobCheckoutScreen> {
  late final WebViewController _controller;

  int _progress = 0;
  bool _finished = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
            });
          },
          onPageStarted: (url) {
            _handlePossibleCallback(url);
          },
          onNavigationRequest: (request) {
            if (_handlePossibleCallback(request.url)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            if (_finished || !mounted) return;
            if (error.isForMainFrame == true) {
              setState(() {
                _loadError = error.description;
              });
            }
          },
        ),
      )
      ..loadRequest(widget.session.checkoutUri);
  }

  bool _handlePossibleCallback(String rawUrl) {
    if (_finished) return true;

    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return false;

    if (!PaymobCallbackParser.isCallbackUri(
      uri,
      redirectionUrl: PaymobConfig.redirectionUrl,
    )) {
      return false;
    }

    _finished = true;

    final outcome = PaymobCallbackParser.parse(
      uri,
      hmacSecret: widget.session.usedDirectTestMode
          ? PaymobConfig.hmacSecret
          : null,
    );

    if (mounted) {
      Navigator.of(context).pop(outcome);
    }
    return true;
  }

  Future<void> _confirmCancel() async {
    if (_finished) return;

    final cancel = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Cancel payment?',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBrown,
            ),
          ),
          content: Text(
            'Your order will remain unpaid until you complete checkout.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.6,
              color: AppColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Continue paying',
                style: TextStyle(color: AppColors.orange),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.secondaryText),
              ),
            ),
          ],
        );
      },
    );

    if (cancel == true && mounted && !_finished) {
      _finished = true;
      Navigator.of(context).pop(
        const PaymobCallbackOutcome(
          status: PaymobPaymentOutcomeStatus.cancelled,
          message: 'Payment was cancelled.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmCancel();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            onPressed: _confirmCancel,
            icon: const Icon(Icons.close, color: AppColors.primaryBrown),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Paymob ${widget.paymentMethod}',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBrown,
                ),
              ),
              if (widget.session.usedDirectTestMode) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.peach,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'TEST',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.orange,
                    ),
                  ),
                ),
              ],
            ],
          ),
          centerTitle: true,
        ),
        body: Column(
          children: [
            if (_progress < 100)
              LinearProgressIndicator(
                value: _progress / 100.0,
                backgroundColor: AppColors.peach,
                color: AppColors.orange,
                minHeight: 3,
              ),
            Expanded(
              child: _loadError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.wifi_off_outlined,
                              size: 46,
                              color: AppColors.secondaryText,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Could not load Paymob checkout.',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryBrown,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _loadError!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: AppColors.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _loadError = null;
                                  _progress = 0;
                                });
                                _controller.loadRequest(
                                  widget.session.checkoutUri,
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.orange,
                                foregroundColor: AppColors.white,
                                shape: const StadiumBorder(),
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : WebViewWidget(controller: _controller),
            ),
          ],
        ),
      ),
    );
  }
}
