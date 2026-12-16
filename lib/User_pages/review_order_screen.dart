import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/order_service.dart';
import 'package:breakfast_buddy/core/services/paymob_config.dart';
import 'package:breakfast_buddy/core/services/paymob_hmac.dart';
import 'package:breakfast_buddy/core/services/paymob_service.dart';
import 'package:breakfast_buddy/features/auth/services/user_service.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/checkout/checkout_section_title.dart';
import 'package:breakfast_buddy/widgets/checkout/checkout_item_card.dart';

import 'order_success_screen.dart';
import 'paymob_checkout_screen.dart';

class ReviewOrderScreen extends StatefulWidget {
  const ReviewOrderScreen({super.key});

  @override
  State<ReviewOrderScreen> createState() => _ReviewOrderScreenState();
}

class _ReviewOrderScreenState extends State<ReviewOrderScreen> {
  final _formKey = GlobalKey<FormState>();

  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  final UserService _userService = UserService();
  final OrderService _orderService = OrderService();
  final PaymobService _paymobService = const PaymobService();

  String _customerName = '';
  String _selectedPaymentMethod = PaymobConfig.methodCash;

  bool _isLoadingProfile = true;
  bool _isPlacingOrder = false;

  bool get _isOnlinePayment =>
      _selectedPaymentMethod == PaymobConfig.methodCard ||
      _selectedPaymentMethod == PaymobConfig.methodWallet;

  bool get _supportsEmbeddedWebView =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // Load customer profile.
  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoadingProfile = false;
      });

      return;
    }

    try {
      final profile = await _userService.getUserProfile(user.uid);
      final data = profile.data();

      if (!mounted) return;

      setState(() {
        _customerName = data?['name'] ?? user.displayName ?? '';
        _phoneController.text = data?['phone'] ?? '';
        _addressController.text = data?['address'] ?? '';
        _isLoadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _customerName = user.displayName ?? '';
        _isLoadingProfile = false;
      });
    }
  }

  // Place order.
  Future<void> _placeOrder() async {
    if (_isPlacingOrder) return;

    if (!_formKey.currentState!.validate()) return;

    if (_customerName.trim().isEmpty) {
      _showMessage('Customer name is missing. Please check your profile.');
      return;
    }

    final cartProvider = context.read<CartProvider>();
    final items = cartProvider.items.values.toList();

    if (items.isEmpty) {
      _showMessage('Your breakfast bag is empty.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please login before placing your order.');
      return;
    }

    if (_isOnlinePayment && (user.email == null || user.email!.isEmpty)) {
      _showMessage(
        'Your account email is missing. Please update your profile.',
      );
      return;
    }

    if (_isOnlinePayment && !PaymobConfig.isConfigured) {
      _showMessage(
        'Paymob online payment is not configured in this build. '
        'Run with --dart-define-from-file=.env or PAYMOB_API_BASE_URL.',
      );
      return;
    }

    setState(() {
      _isPlacingOrder = true;
    });

    try {
      await _userService.updateDeliveryDetails(
        uid: user.uid,
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
      );

      // Create order in Firestore.
      final orderId = await _orderService.placeOrder(
        customerName: _customerName.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        items: items,
        totalPrice: cartProvider.totalPrice,
        paymentMethod: _selectedPaymentMethod,
      );

      if (!mounted) return;

      // Cash on Delivery.
      if (!_isOnlinePayment) {
        await _completeOrder(orderId: orderId);
        return;
      }

      // Online payment via Paymob (Card or Mobile Wallet).
      await _startPaymobPayment(
        orderId: orderId,
        email: user.email!,
        items: items,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Could not place your order. '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  // Start Paymob online payment (Card or Mobile Wallet).
  Future<void> _startPaymobPayment({
    required String orderId,
    required String email,
    required List<CartItem> items,
  }) async {
    final session = await _paymobService.createCheckoutSession(
      orderId: orderId,
      customerName: _customerName.trim(),
      email: email,
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      items: items,
      paymentMethod: _selectedPaymentMethod,
    );

    if (!mounted) return;

    await _orderService.recordPaymobResult(
      orderId: orderId,
      intentionId: session.intentionId,
      paymobOrderId: session.paymobOrderId,
      attemptId: session.attemptId,
    );

    if (!mounted) return;

    if (_supportsEmbeddedWebView) {
      await _runEmbeddedCheckout(orderId: orderId, session: session);
    } else {
      await _runExternalBrowserCheckout(orderId: orderId, session: session);
    }
  }

  Future<void> _runEmbeddedCheckout({
    required String orderId,
    required PaymobCheckoutSession session,
  }) async {
    // When using a backend webhook, also listen for Firestore confirmation
    // in case the webhook arrives while checkout is completing.
    final webhookCompleter = Completer<String>();
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;

    if (!session.usedDirectTestMode) {
      subscription = FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .snapshots()
          .listen((snapshot) {
            if (!snapshot.exists) return;
            final status = snapshot.data()?['paymentStatus']?.toString();
            if ((status == 'paid' || status == 'failed') &&
                !webhookCompleter.isCompleted) {
              webhookCompleter.complete(status!);
            }
          });
    }

    try {
      final outcome = await Navigator.push<PaymobCallbackOutcome>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymobCheckoutScreen(
            session: session,
            paymentMethod: _selectedPaymentMethod,
          ),
        ),
      );

      if (!mounted) return;

      if (outcome == null ||
          outcome.status == PaymobPaymentOutcomeStatus.cancelled) {
        if (!session.usedDirectTestMode && webhookCompleter.isCompleted) {
          final webhookStatus = await webhookCompleter.future;
          if (webhookStatus == 'paid') {
            await _completeOrder(orderId: orderId);
            return;
          }
        }
        _showMessage('Payment cancelled. Your order is still waiting.');
        return;
      }

      if (outcome.isPaid) {
        await _orderService.recordPaymobResult(
          orderId: orderId,
          intentionId: session.intentionId,
          paymobOrderId: outcome.paymobOrderId ?? session.paymobOrderId,
          attemptId: session.attemptId,
          transactionId: outcome.transactionId,
          paymentStatus: 'paid',
        );

        await _completeOrder(
          orderId: orderId,
          transactionId: outcome.transactionId,
          isTestPayment: session.usedDirectTestMode,
        );
        return;
      }

      if (outcome.status == PaymobPaymentOutcomeStatus.pending) {
        _showMessage(
          'Payment is pending confirmation. Check My Orders for updates.',
        );
        return;
      }

      await _orderService.recordPaymobResult(
        orderId: orderId,
        intentionId: session.intentionId,
        paymobOrderId: outcome.paymobOrderId ?? session.paymobOrderId,
        attemptId: session.attemptId,
        transactionId: outcome.transactionId,
        paymentStatus: 'failed',
      );
      _showMessage(outcome.message);
    } finally {
      await subscription?.cancel();
    }
  }

  Future<void> _runExternalBrowserCheckout({
    required String orderId,
    required PaymobCheckoutSession session,
  }) async {
    final paymentCompleter = Completer<String>();

    final subscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .listen(
          (snapshot) {
            if (!snapshot.exists) return;

            final status = snapshot.data()?['paymentStatus'];

            if ((status == 'paid' || status == 'failed') &&
                !paymentCompleter.isCompleted) {
              paymentCompleter.complete(status.toString());
            }
          },
          onError: (error) {
            if (!paymentCompleter.isCompleted) {
              paymentCompleter.completeError(error);
            }
          },
        );

    try {
      final opened = await launchUrl(
        session.checkoutUri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) {
        throw Exception('Could not open Paymob checkout.');
      }

      if (!mounted) return;

      _showMessage(
        'Complete your Paymob payment in the browser, then return to the app.',
      );

      final result = await paymentCompleter.future.timeout(
        const Duration(minutes: 5),
      );

      if (!mounted) return;

      if (result == 'paid') {
        await _completeOrder(
          orderId: orderId,
          isTestPayment: session.usedDirectTestMode,
        );
      } else {
        _showMessage(
          'Payment was not completed. Your order is still available.',
        );
      }
    } on TimeoutException {
      if (!mounted) return;

      _showMessage(
        'Payment confirmation is taking longer. Check My Orders for updates.',
      );
    } finally {
      await subscription.cancel();
    }
  }

  // Complete order after confirmation.
  Future<void> _completeOrder({
    required String orderId,
    String? transactionId,
    bool isTestPayment = false,
  }) async {
    if (!mounted) return;

    final cartProvider = context.read<CartProvider>();

    try {
      await cartProvider.clearCart();
    } catch (e) {
      debugPrint('Cart clearing error: $e');
    }

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OrderSuccessScreen(
          orderId: orderId,
          paymentMethod: _selectedPaymentMethod,
          transactionId: transactionId,
          isTestPayment: isTestPayment,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cartProvider, child) {
        final items = cartProvider.items.values.toList();

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, color: AppColors.primaryBrown),
            ),
            title: Text(
              'Review Your Order',
              style: GoogleFonts.outfit(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryBrown,
              ),
            ),
            centerTitle: true,
          ),
          body: _isLoadingProfile
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                )
              : items.isEmpty
              ? const Center(child: Text('Your breakfast bag is empty.'))
              : Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDeliveryDetails(),
                        const SizedBox(height: 25),
                        _buildItemsSection(items, cartProvider),
                        const SizedBox(height: 25),
                        _buildPaymentSection(),
                        const SizedBox(height: 25),
                        _buildOrderSummary(cartProvider),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
          bottomNavigationBar: !_isLoadingProfile && items.isNotEmpty
              ? _buildBottomBar()
              : null,
        );
      },
    );
  }

  // Delivery details.
  Widget _buildDeliveryDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CheckoutSectionTitle(title: 'Delivery Details'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.creamBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.peach,
                    child: Icon(
                      Icons.person_outline,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _customerName.isEmpty ? 'Customer' : _customerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkText,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _buildTextField(
                controller: _phoneController,
                label: 'Phone Number',
                hint: 'Enter your phone number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your phone number';
                  }
                  if (value.trim().length < 10) {
                    return 'Please enter a valid phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),
              _buildTextField(
                controller: _addressController,
                label: 'Delivery Address',
                hint: 'Enter your full address',
                icon: Icons.location_on_outlined,
                maxLines: 2,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your address';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Cart items.
  Widget _buildItemsSection(List<CartItem> items, CartProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const CheckoutSectionTitle(title: 'Your Breakfast Bag'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.peach,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Text(
                '${provider.itemCount} items',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...items.map((item) => CheckoutItemCard(item: item)),
      ],
    );
  }

  // Payment methods.
  Widget _buildPaymentSection() {
    final showTestBadge =
        PaymobConfig.canRunDirectTestMode && !PaymobConfig.hasBackend;
    final showWallet = PaymobConfig.hasWallet || PaymobConfig.hasBackend;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const CheckoutSectionTitle(title: 'Payment Method'),
            if (showTestBadge)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Paymob Test',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.creamBorder),
          ),
          child: Column(
            children: [
              _buildPaymentOption(
                title: 'Credit / Debit Card',
                subtitle: 'Pay securely online via Paymob (Visa / Mastercard)',
                icon: Icons.credit_card,
                value: PaymobConfig.methodCard,
              ),
              if (showWallet) ...[
                const SizedBox(height: 12),
                _buildPaymentOption(
                  title: 'Mobile Wallet',
                  subtitle: 'Pay via Paymob Wallet (Vodafone / Orange / e&)',
                  icon: Icons.account_balance_wallet_outlined,
                  value: PaymobConfig.methodWallet,
                ),
              ],
              const SizedBox(height: 12),
              _buildPaymentOption(
                title: 'Cash on Delivery',
                subtitle: 'Pay when your breakfast arrives',
                icon: Icons.payments_outlined,
                value: PaymobConfig.methodCash,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Single payment option.
  Widget _buildPaymentOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required String value,
  }) {
    final isSelected = _selectedPaymentMethod == value;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = value;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.peachLight : AppColors.softCream,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.orange : AppColors.inputBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.peach,
              child: Icon(icon, color: AppColors.primaryBrown, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: isSelected ? AppColors.orange : AppColors.mutedText,
            ),
          ],
        ),
      ),
    );
  }

  // Order summary.
  Widget _buildOrderSummary(CartProvider provider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.creamBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CheckoutSectionTitle(title: 'Order Summary'),
          const SizedBox(height: 18),
          _summaryRow(
            'Subtotal',
            '${provider.totalPrice.toStringAsFixed(0)} EGP',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: AppColors.creamBorder),
          ),
          _summaryRow(
            'Total Amount',
            '${provider.totalPrice.toStringAsFixed(0)} EGP',
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String title, String value, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: isTotal ? 15 : 13,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w400,
            color: AppColors.darkText,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: isTotal ? 19 : 14,
            fontWeight: FontWeight.w700,
            color: isTotal ? AppColors.orange : AppColors.darkText,
          ),
        ),
      ],
    );
  }

  // Reusable text field.
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.darkText,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: AppColors.darkText,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppColors.mutedText,
            ),
            prefixIcon: Icon(icon, size: 19, color: AppColors.secondaryText),
            filled: true,
            fillColor: AppColors.softCream,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: AppColors.inputBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: AppColors.orange),
            ),
          ),
        ),
      ],
    );
  }

  // Place order button.
  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBrown.withOpacity(0.06),
            blurRadius: 15,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        height: 54,
        child: ElevatedButton(
          onPressed: _isPlacingOrder ? null : _placeOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.orange,
            foregroundColor: AppColors.white,
            disabledBackgroundColor: AppColors.lightOrange,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: _isPlacingOrder
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: AppColors.white,
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Place Order',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, size: 18),
                  ],
                ),
        ),
      ),
    );
  }
}
