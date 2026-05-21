import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pay_with_paystack/model/payment_data.dart';
import 'package:provider/provider.dart';
import 'package:pay_with_paystack/pay_with_paystack.dart';
import 'package:bayangida/providers/addressprovider.dart';
import 'package:shimmer/shimmer.dart';
import '../Consumer/home.dart';
import '../providers/addressprovider.dart';
import '../providers/user_provider.dart';
import '../services/checkout_service.dart';
import '../services/delivery_service.dart';
import 'Track.dart';
import 'notificationstatus.dart';

class CheckoutPage extends StatefulWidget {
  @override
  _CheckoutPageState createState() => _CheckoutPageState();
}


class _CheckoutPageState extends State<CheckoutPage> {
  final CheckoutService _checkoutService = CheckoutService();
  final DeliveryService _deliveryService = DeliveryService();
  double _totalPrice = 0.0;
  double _deliveryFee = 0.0;
  bool _isLoading = false;
  bool _hasOutOfStockItems = false;
  bool _paymentInProgress = false;
  bool _calculatingDelivery = false;
  List<Map<String, dynamic>> _cartItems = [];
  String? _selectedAddressId;
  Map<String, dynamic>? _selectedAddress;
  String _deliveryEstimate = 'Calculating...';
  String? _receiverAddress; // Store the receiver address from cart

  @override
  void initState() {
    super.initState();
    _loadCartItems();
  }

  Future<void> _loadCartItems() async {
    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final cartSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .get();

      if (cartSnapshot.docs.isNotEmpty) {
        _cartItems = await _getCartItemsWithStockInfo(cartSnapshot.docs);

        // Get receiver address from cart items
        if (_cartItems.isNotEmpty) {
          // Check if cart has receiver address
          final firstItem = _cartItems.first;
          if (firstItem['receiverAddress'] != null) {
            _receiverAddress = firstItem['receiverAddress'];
            _calculateDeliveryFeeFromCartAddress();
          } else {
            // If no receiver address in cart, use default address
            await _loadDefaultAddressAndUpdateCart();
          }
        }
      }
    } catch (e) {
      print('Error loading cart items: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  Future<void> _loadDefaultAddressAndUpdateCart() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      // Get default address
      final defaultAddressSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .where('isDefault', isEqualTo: true)
          .limit(1)
          .get();

      if (defaultAddressSnapshot.docs.isNotEmpty) {
        final defaultAddress = defaultAddressSnapshot.docs.first.data();
        final fullAddress = _buildFullAddress(defaultAddress);

        // Update cart with default address
        await _updateCartWithReceiverAddress(defaultAddress, fullAddress);

        setState(() {
          _receiverAddress = fullAddress;
        });

        _calculateDeliveryFeeFromCartAddress();
      }
    } catch (e) {
      print('Error loading default address: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _getCartItemsWithStockInfo(List<QueryDocumentSnapshot> cartItems) async {
    List<Map<String, dynamic>> itemsWithStock = [];

    for (var cartItem in cartItems) {
      final data = cartItem.data() as Map<String, dynamic>;
      final listingDoc = await FirebaseFirestore.instance
          .collection('produce_listings')
          .doc(data['productId'])
          .get();

      if (!listingDoc.exists) {
        itemsWithStock.add({
          ...data,
          'isOutOfStock': true,
          'docId': cartItem.id,
        });
        continue;
      }

      final listingData = listingDoc.data() as Map<String, dynamic>;
      final available = listingData['availableQuantity'] as int? ?? 0;
      final sold = listingData['soldQuantity'] as int? ?? 0;
      final isOutOfStock = sold > available;

      itemsWithStock.add({
        ...data,
        'isOutOfStock': isOutOfStock,
        'docId': cartItem.id,
      });
    }

    return itemsWithStock;
  }

  void _removeItem(String docId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .doc(docId)
          .delete();

      // Remove from local list
      setState(() {
        _cartItems.removeWhere((item) => item['docId'] == docId);
      });
    } catch (e) {
      print('Error removing item: $e');
    }
  }

  // Calculate delivery fee using receiver address from cart
  Future<void> _calculateDeliveryFeeFromCartAddress() async {
    if (_cartItems.isEmpty || _receiverAddress == null) return;

    setState(() {
      _calculatingDelivery = true;
      _deliveryEstimate = 'Calculating...';
    });

    try {
      // Parse the receiver address to extract components
      final addressParts = _receiverAddress!.split(',');
      if (addressParts.length >= 3) {
        final result = await _deliveryService.calculateDeliveryFee(
          destinationAddress: addressParts[0].trim(),
          destinationCity: addressParts[1].trim(),
          destinationState: addressParts[2].trim(),
        );

        setState(() {
          _deliveryFee = result.deliveryFee;
          _deliveryEstimate = result.estimatedTime;
        });
      } else {
        // Fallback if address format is unexpected
        setState(() {
          _deliveryFee = 600.0;
          _deliveryEstimate = 'Standard delivery';
        });
      }
    } catch (e) {
      print('Error calculating delivery fee: $e');
      // Fallback to default fee
      setState(() {
        _deliveryFee = 600.0;
        _deliveryEstimate = 'Standard delivery';
      });
    } finally {
      setState(() => _calculatingDelivery = false);
    }
  }

  // Calculate delivery fee when new address is selected
  Future<void> _calculateDeliveryFee(Map<String, dynamic> address) async {
    if (_cartItems.isEmpty) return;

    setState(() {
      _calculatingDelivery = true;
      _deliveryEstimate = 'Calculating...';
    });

    try {
      final result = await _deliveryService.calculateDeliveryFee(
        destinationAddress: address['address'],
        destinationCity: address['city'],
        destinationState: address['state'],
      );

      setState(() {
        _deliveryFee = result.deliveryFee;
        _deliveryEstimate = result.estimatedTime;
        _selectedAddress = address;
      });

      // Update receiver address in cart with new selected address
      await _updateCartReceiverAddress(address);
    } catch (e) {
      print('Error calculating delivery fee: $e');
      // Fallback to default fee
      setState(() {
        _deliveryFee = 600.0;
        _deliveryEstimate = 'Standard delivery';
      });
    } finally {
      setState(() => _calculatingDelivery = false);
    }
  }

  // Update receiver address in all cart items
  Future<void> _updateCartReceiverAddress(Map<String, dynamic> address) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final cartSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .get();

      final batch = FirebaseFirestore.instance.batch();
      final fullAddress = _buildFullAddress(address);

      for (var cartItem in cartSnapshot.docs) {
        batch.update(cartItem.reference, {
          'receiverAddress': fullAddress,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      // Update local receiver address
      setState(() {
        _receiverAddress = fullAddress;
      });

      print('Updated receiver address in ${cartSnapshot.docs.length} cart items');
    } catch (e) {
      print('Error updating cart receiver address: $e');
    }
  }
  Future<void> _handleAddressSelected(String? addressId, String fullAddress) async {
    if (addressId == null) return;

    setState(() {
      _receiverAddress = fullAddress;
    });

    // Recalculate delivery fee with new address
    await _calculateDeliveryFeeFromSelectedAddress(addressId, fullAddress);
  }

  // Calculate delivery fee using selected address
  Future<void> _calculateDeliveryFeeFromSelectedAddress(String addressId, String fullAddress) async {
    if (_cartItems.isEmpty) return;

    setState(() {
      _calculatingDelivery = true;
      _deliveryEstimate = 'Calculating...';
    });

    try {
      // Get address details from Firestore
      final userId = FirebaseAuth.instance.currentUser?.uid;
      final addressDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId!)
          .collection('addresses')
          .doc(addressId)
          .get();

      if (addressDoc.exists) {
        final addressData = addressDoc.data()!;

        final result = await _deliveryService.calculateDeliveryFee(
          destinationAddress: addressData['address'],
          destinationCity: addressData['city'],
          destinationState: addressData['state'],
        );

        setState(() {
          _deliveryFee = result.deliveryFee;
          _deliveryEstimate = result.estimatedTime;
        });

        print('Delivery fee recalculated: N${_deliveryFee} for $fullAddress');
      }
    } catch (e) {
      print('Error calculating delivery fee: $e');
      // Fallback to default fee
      setState(() {
        _deliveryFee = 600.0;
        _deliveryEstimate = 'Standard delivery';
      });
    } finally {
      setState(() => _calculatingDelivery = false);
    }
  }

  // Update cart with receiver address
  Future<void> _updateCartWithReceiverAddress(Map<String, dynamic> address, String fullAddress) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final cartSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .get();

      final batch = FirebaseFirestore.instance.batch();

      for (var cartItem in cartSnapshot.docs) {
        batch.update(cartItem.reference, {
          'receiverAddress': fullAddress,
          'receiverAddressId': address['id'] ?? '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      print('Updated ${cartSnapshot.docs.length} cart items with receiver address: $fullAddress');
    } catch (e) {
      print('Error updating cart with receiver address: $e');
    }
  }

  String _buildFullAddress(Map<String, dynamic> address) {
    final parts = [
      address['address'],
      address['city'],
      address['state'],
      address['zipCode'],
      address['country'],
    ].where((part) => part != null && part.isNotEmpty).toList();

    return parts.join(', ');
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Header(
        onAddressSelected: _handleAddressSelected, // Use the new method


          ),
          Expanded(
            child: _buildContent(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: BottomNavigationBarComponent(isOrdersActive: true),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_cartItems.isEmpty) {
      return _buildEmptyState();
    }

    // Calculate product total
    _totalPrice = 0.0;
    _hasOutOfStockItems = false;

    for (var item in _cartItems) {
      _totalPrice += (item['price'] as num).toDouble() * (item['quantity'] as int);
      if (item['isOutOfStock'] as bool) {
        _hasOutOfStockItems = true;
      }
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ItemsSection(
            items: _cartItems,
            onRemove: _removeItem,
          ),
          SizedBox(height: 16),
          if (_hasOutOfStockItems)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Some items in your cart are out of stock. Please remove them to proceed.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: Colors.red,
                ),
              ),
            ),
          TotalSection(
            totalPrice: _totalPrice,
            deliveryFee: _deliveryFee,
            deliveryEstimate: _deliveryEstimate,
            hasOutOfStockItems: _hasOutOfStockItems,
            calculatingDelivery: _calculatingDelivery,
            hasValidAddress: _receiverAddress != null,
            onCheckout: () => _processPayment(context),
            paymentInProgress: _paymentInProgress,
          ),
          SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      itemCount: 3,
      itemBuilder: (context, index) {
        return Container(
          margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 20,
                        color: Colors.white,
                      ),
                      SizedBox(height: 8),
                      Container(
                        width: 150,
                        height: 16,
                        color: Colors.white,
                      ),
                      SizedBox(height: 16),
                      Container(
                        width: 100,
                        height: 20,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 64,
            color: Color(0xFF94A3B8),
          ),
          SizedBox(height: 16),
          Text(
            'Your cart is empty',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Add some items to get started',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: Color(0xFF475569),
            ),
          ),
          SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Continue Shopping',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _processPayment(BuildContext context) async {
    if (_hasOutOfStockItems || _receiverAddress == null) return;

    setState(() => _paymentInProgress = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not logged in');

      final userProvider = Provider.of<UserProvider>(context, listen: false);

      await userProvider.fetchUserDetails();

      if (userProvider.email == null || userProvider.email!.isEmpty) {
        throw Exception('User email not found');
      }

      final uniqueTransRef = PayWithPayStack().generateUuidV4();
      final totalAmount = (_totalPrice + _deliveryFee);

      // Create a completer to handle the payment result
      final completer = Completer<bool>();

      PayWithPayStack().now(
          context: context,
          secretKey: "sk_live_c77ee7501e6490d3e7b958f44a1de06525f431d7",
          customerEmail: userProvider.email!,
          reference: uniqueTransRef,
          currency: "NGN",
          amount: totalAmount.toDouble(),
          callbackUrl: "https://bayangidafarms.com",
          transactionCompleted: (paymentData) async {
            debugPrint("Transaction completed: ${paymentData.toString()}");

            try {
              // Create order after successful payment using receiver address from cart
              await _checkoutService.createOrderFromCart(
                paymentReference: uniqueTransRef,
                receiverAddress: _receiverAddress!, // Pass receiver address from cart
                deliveryFee: _deliveryFee,
              );

              completer.complete(true);
            } catch (e) {
              debugPrint("Error creating order: $e");
              completer.complete(false);
            }
          },
          transactionNotCompleted: (reason) {
            debugPrint("Transaction failed: $reason");
            completer.complete(false);
          }
      );

      // Wait for the payment to complete
      final paymentSuccessful = await completer.future;

      if (paymentSuccessful) {
        // Clear cart after successful order creation
        await _clearCart();

        final ordersSnapshot = await FirebaseFirestore.instance
            .collection('orders')
            .where('buyerId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();

        String orderId = '';
        if (ordersSnapshot.docs.isNotEmpty) {
          orderId = ordersSnapshot.docs.first.id;
        }

        // Navigate to tracking page with order ID
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => TrackDeliveryPage(orderId: orderId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed. Please try again.')),
        );
      }
    } catch (e) {
      debugPrint("Payment error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payment error: ${e.toString()}')),
      );
    } finally {
      setState(() => _paymentInProgress = false);
    }
  }

  Future<void> _clearCart() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final cartCollection = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart');

      final cartSnapshot = await cartCollection.get();

      // Delete all cart items
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in cartSnapshot.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();

      // Clear local cart items
      setState(() {
        _cartItems.clear();
      });

    } catch (e) {
      debugPrint("Error clearing cart: $e");
      // Don't throw error here as order was already created
    }
  }
}

// Updated Header to show receiver address from cart
class Header extends StatelessWidget {
  final Function(String?, String) onAddressSelected;


  const Header({Key? key, required this.onAddressSelected}) : super(key: key);


  @override
  Widget build(BuildContext context) {
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);

    return Container(
      color: Color(0xFF042E22),
      height: 386,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Back button aligned to the left
          Padding(
            padding: EdgeInsets.only(
              top: 1.0,
              bottom: 190,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: Color(0xFF0B7F40),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: Color(0xFF9EF84A),
                    size: 24,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),

          // Centered title
          Padding(
            padding: EdgeInsets.only(
                top: 1.0,
                bottom: 190,
                right: 5
            ),
            child: Center(
              child: Text(
                'Checkout',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          // Notification icon aligned to the right
          Padding(
            padding: EdgeInsets.only(
              top: 1.0,
              bottom: 190,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => NotificationsPage()),
                  );
                },
                child: Icon(
                  Icons.notifications,
                  color: Color(0xFF9EF84A),
                  size: 28,
                ),
              ),
            ),
          ),

          // Address section positioned below the header icons
          Positioned(
            top: 130,
            left: 0,
            right: 0,
            bottom: 1,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: AddressSection(
    onAddressSelected: (addressId, fullAddress) {
    addressProvider.setSelectedAddress(addressId);
    onAddressSelected(addressId, fullAddress);

    }  ),
          ),
          ) ],
      ),
    );
  }
}

// Updated AddressSection to show receiver address from cart
class AddressSection extends StatefulWidget {
  final Function(String?, String) onAddressSelected;

  const AddressSection({Key? key, required this.onAddressSelected}) : super(key: key);

  @override
  _AddressSectionState createState() => _AddressSectionState();
}

class _AddressSectionState extends State<AddressSection> {
  String? _selectedAddressId;
  List<Map<String, dynamic>> _addresses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAddresses();
  }

  Future<void> _fetchAddresses() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .orderBy('isDefault', descending: true) // Default addresses first
          .get();

      setState(() {
        _addresses = snapshot.docs.map((doc) {
          return {
            'id': doc.id,
            ...doc.data(),
          };
        }).toList();
        _isLoading = false;

        // Select the default address if available
        if (_addresses.isNotEmpty) {
          final defaultAddress = _addresses.firstWhere(
                (addr) => addr['isDefault'] == true,
            orElse: () => _addresses.first,
          );

          _selectedAddressId = defaultAddress['id'];
          final fullAddress = _buildAddressText(defaultAddress);
          widget.onAddressSelected(_selectedAddressId, fullAddress);

          // Update cart with default address immediately
          _updateCartWithReceiverAddress(_selectedAddressId!, fullAddress);
        }
      });
    } catch (e) {
      setState(() => _isLoading = false);
      print('Error loading addresses: $e');
    }
  }

  // Set selected address as default and update cart
  Future<void> _setSelectedAddressAsDefault(String addressId, String fullAddress) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    setState(() => _isLoading = true);

    try {
      // First, remove default from all addresses
      final addressesSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();

      final batch = FirebaseFirestore.instance.batch();

      for (var doc in addressesSnapshot.docs) {
        batch.update(doc.reference, {
          'isDefault': doc.id == addressId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      // Update local state
      setState(() {
        for (var address in _addresses) {
          address['isDefault'] = address['id'] == addressId;
        }
        _selectedAddressId = addressId;
      });

      // Update cart with the new address
      await _updateCartWithReceiverAddress(addressId, fullAddress);

      print('Default address updated to: $addressId and cart updated');
    } catch (e) {
      print('Error setting default address: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to set default address')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Update cart with receiver address
  Future<void> _updateCartWithReceiverAddress(String addressId, String fullAddress) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    try {
      final cartSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('cart')
          .get();

      final batch = FirebaseFirestore.instance.batch();

      for (var cartItem in cartSnapshot.docs) {
        batch.update(cartItem.reference, {
          'receiverAddress': fullAddress,
          'receiverAddressId': addressId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      print('Updated ${cartSnapshot.docs.length} cart items with receiver address: $fullAddress');

      // Notify parent widget to recalculate delivery fee
      widget.onAddressSelected(addressId, fullAddress);
    } catch (e) {
      print('Error updating cart with receiver address: $e');
    }
  }

  void _showEditAddressDialog({Map<String, dynamic>? address}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(address == null ? 'Add New Address' : 'Edit Address'),
        content: SingleChildScrollView(
          child: AddressEditForm(
            addressId: address?['id'],
            initialAddress: address?['address'],
            initialCity: address?['city'],
            initialState: address?['state'],
            initialZipCode: address?['zipCode'],
            initialCountry: address?['country'],
            isDefault: address?['isDefault'] ?? false,
            onSaved: () {
              _fetchAddresses(); // Refresh addresses after saving
              Navigator.pop(context);
            },
          ),
        ),
      ),
    );
  }

  void _showAddressSelectionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Select Delivery Address'),
        content: Container(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _addresses.length,
            itemBuilder: (context, index) {
              final address = _addresses[index];
              final isSelected = address['id'] == _selectedAddressId;
              final isDefault = address['isDefault'] == true;
              final fullAddress = _buildAddressText(address);

              return Card(
                margin: EdgeInsets.symmetric(vertical: 4),
                color: isSelected ? Color(0xFF0B7F40).withOpacity(0.1) : Colors.white,
                child: ListTile(
                  leading: isDefault
                      ? Icon(Icons.star, color: Color(0xFF9EF84A))
                      : Icon(Icons.location_on, color: Color(0xFF0B7F40)),
                  title: Text(
                    '${address['address']}, ${address['city']}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${address['state']}, ${address['country']}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                        ),
                      ),
                      if (isDefault)
                        Text(
                          'Default Address',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: Color(0xFF0B7F40),
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                  trailing: isSelected ? Icon(Icons.check, color: Color(0xFF0B7F40)) : null,
                  onTap: () async {
                    final addressId = address['id'];
                    final fullAddress = _buildAddressText(address);

                    // Set the selected address as default immediately
                    await _setSelectedAddressAsDefault(addressId, fullAddress);

                    Navigator.pop(context);
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFF0B7F40))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showEditAddressDialog();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
            ),
            child: Text('Add New Address', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildAddressShimmer();
    }

    if (_addresses.isEmpty) {
      return Column(
        children: [
          Text(
            'No addresses saved yet',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 8),
          ElevatedButton(
            onPressed: () => _showEditAddressDialog(),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
            ),
            child: Text(
              'Add Your First Address',
              style: TextStyle(
                fontFamily: 'Poppins',
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    final selectedAddress = _selectedAddressId != null
        ? _addresses.firstWhere(
          (addr) => addr['id'] == _selectedAddressId,
      orElse: () => {},
    )
        : {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Address Selection Button
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Color(0xFF0B3D3A).withOpacity(0.8),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Color(0xFF0B7F40),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _showAddressSelectionDialog,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: Color(0xFF9EF84A),
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Delivery Address',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              color: Color(0xFF9EF84A),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          if (selectedAddress.isNotEmpty)
                            Text(
                              '${selectedAddress['address']}, ${selectedAddress['city']}',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                color: Colors.white,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (selectedAddress.isNotEmpty && selectedAddress['isDefault'] == true)
                            Text(
                              'Default Address',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: Color(0xFF9EF84A),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_drop_down,
                      color: Color(0xFF9EF84A),
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        SizedBox(height: 12),

        // Selected Address Details
        if (selectedAddress.isNotEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Color(0xFF0B3D3A).withOpacity(0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Color(0xFF9EF84A), size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Selected Delivery Address:',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (selectedAddress['isDefault'] == true) ...[
                      SizedBox(width: 8),
                      Icon(Icons.star, color: Color(0xFF9EF84A), size: 16),
                      Text(
                        'Default',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: Color(0xFF9EF84A),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  _buildAddressText(selectedAddress),
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

        SizedBox(height: 12),

        // Action Buttons
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => _showEditAddressDialog(
                address: selectedAddress.isNotEmpty ? Map<String, dynamic>.from(selectedAddress) : null,
              ),
              style: TextButton.styleFrom(
                foregroundColor: Color(0xFF9EF84A),
              ),
              child: Text(
                'Edit Address',
                style: TextStyle(
                  fontFamily: 'Poppins',
                ),
              ),
            ),
            SizedBox(width: 8),
            TextButton(
              onPressed: () => _showEditAddressDialog(),
              style: TextButton.styleFrom(
                foregroundColor: Color(0xFF9EF84A),
              ),
              child: Text(
                'Add New',
                style: TextStyle(
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAddressShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          SizedBox(height: 12),
          Container(
            width: 120,
            height: 16,
            color: Colors.white,
          ),
          SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 14,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  String _buildAddressText(Map<dynamic, dynamic> address) {
    if (address.isEmpty) return '';

    return [
      address['address'],
      address['city'],
      address['state'],
      address['zipCode'],
      address['country'],
    ].where((part) => part != null && part.toString().isNotEmpty).join(', ');
  }}
// Updated TotalSection to use receiver address from cart
class TotalSection extends StatelessWidget {
  final double totalPrice;
  final double deliveryFee;
  final String deliveryEstimate;
  final bool hasOutOfStockItems;
  final bool calculatingDelivery;
  final bool hasValidAddress;
  final VoidCallback onCheckout;
  final bool paymentInProgress;

  const TotalSection({
    required this.totalPrice,
    required this.deliveryFee,
    required this.deliveryEstimate,
    required this.hasOutOfStockItems,
    required this.calculatingDelivery,
    required this.hasValidAddress,
    required this.onCheckout,
    required this.paymentInProgress,
  });

  @override
  Widget build(BuildContext context) {
    final canCheckout = !hasOutOfStockItems &&
        hasValidAddress &&
        !calculatingDelivery &&
        !paymentInProgress;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Purchase',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF0B7F40),
                ),
              ),
              Text(
                'N${_formatPrice(totalPrice)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0B7F40),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Delivery',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF0B7F40),
                    ),
                  ),
                  if (deliveryEstimate.isNotEmpty)
                    Text(
                      deliveryEstimate,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),
                ],
              ),
              calculatingDelivery
                  ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0B7F40)),
                ),
              )
                  : Text(
                'N${_formatPrice(deliveryFee)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0B7F40),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                'N${_formatPrice(totalPrice + deliveryFee)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0B7F40),
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          if (!hasValidAddress)
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Please select a delivery address',
                style: TextStyle(
                  color: Colors.orange,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: canCheckout ? onCheckout : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: canCheckout ? Color(0xFF0B7F40) : Colors.grey,
                padding: EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: paymentInProgress
                  ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
                  : Text(
                'Make Payment',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatPrice(double price) {
    return price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},'
    );
  }
}

// Updated CheckoutService
class CheckoutService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> createOrderFromCart({
    required String paymentReference,
    required String receiverAddress,
    required double deliveryFee,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) throw Exception('User not logged in');

    // Get cart items
    final cartSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('cart')
        .get();

    if (cartSnapshot.docs.isEmpty) {
      throw Exception('Cart is empty');
    }

    // Group items by farmer
    final ordersByFarmer = <String, List<QueryDocumentSnapshot>>{};

    for (final item in cartSnapshot.docs) {
      final data = item.data();
      final farmerId = data['farmerId'] as String;
      ordersByFarmer.putIfAbsent(farmerId, () => []).add(item);
    }

    // Create orders for each farmer
    for (final farmerId in ordersByFarmer.keys) {
      final items = ordersByFarmer[farmerId]!;
      final firstItem = items.first.data() as Map<String, dynamic>;

      // Get farmer's address
      final farmerAddress = await _getFarmerAddress(farmerId);

      // Calculate total amount for this farmer's order
      final double itemsTotal = items.fold(0.0, (sum, item) {
        final data = item.data() as Map<String, dynamic>;
        return sum + (data['price'] as num).toDouble() * (data['quantity'] as int);
      });

      // Calculate delivery fee per farmer
      final double farmerDeliveryFee = _calculateFarmerDeliveryFee(
        itemsTotal: itemsTotal,
        totalDeliveryFee: deliveryFee,
        totalCartValue: await _getTotalCartValue(cartSnapshot.docs),
      );

      final orderRef = _firestore.collection('orders').doc();

      final orderData = {
        'orderId': orderRef.id,
        'buyerId': userId,
        'buyerName': _auth.currentUser?.displayName ?? 'Anonymous',
        'buyerEmail': _auth.currentUser?.email,
        'sellerId': farmerId,
        'sellerName': firstItem['farmerName'],
        'status': 'pending',
        'paymentStatus': 'paid',
        'paymentReference': paymentReference,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'items': items.map((item) {
          final data = item.data() as Map<String, dynamic>;
          return {
            'productId': data['productId'],
            'productName': data['productName'],
            'productImage': data['imageUrl'],
            'price': data['price'],
            'quantity': data['quantity'],
            'unit': data['unit'] ?? 'kg',
          };
        }).toList(),
        'itemsTotal': itemsTotal,
        'deliveryFee': farmerDeliveryFee,
        'totalAmount': itemsTotal + farmerDeliveryFee,

        // Address Information - Both Farmer and Receiver
        'receiverAddress': receiverAddress, // Customer's address

        // Detailed address breakdown for both

          'address': {
            'fullAddress': farmerAddress['fullAddress'] ?? '',
            'street': farmerAddress['address'] ?? '',
            'city': farmerAddress['city'] ?? '',
            'state': farmerAddress['state'] ?? '',
            'zipCode': farmerAddress['zipCode'] ?? '',
            'country': farmerAddress['country'] ?? '',
            'landmark': farmerAddress['landmark'] ?? '',
            'phoneNumber': farmerAddress['phoneNumber'] ?? '',
          },


        'orderType': 'cart_checkout',
        'deliveryStatus': 'pending',
        'estimatedDelivery': _calculateEstimatedDelivery(),
      };

      await orderRef.set(orderData);

      // Update product quantities and track sales
      await _updateProductQuantities(items);

      // Clear cart items for this farmer
      final batch = _firestore.batch();
      for (final item in items) {
        batch.delete(item.reference);
      }
      await batch.commit();

      // Send notification to farmer
      await _notifyFarmer(farmerId, orderRef.id);
    }
  }

  // Get farmer's address from their profile
  Future<Map<String, dynamic>> _getFarmerAddress(String farmerId) async {
    try {
      final farmerDoc = await _firestore
          .collection('users')
          .doc(farmerId)
          .get();

      if (!farmerDoc.exists) {
        throw Exception('Farmer not found');
      }

      final farmerData = farmerDoc.data()!;

      // Get farmer's default address or first address
      final addressesSnapshot = await _firestore
          .collection('users')
          .doc(farmerId)
          .collection('addresses')
          .where('isDefault', isEqualTo: true)
          .get();

      Map<String, dynamic> addressData;

      if (addressesSnapshot.docs.isNotEmpty) {
        // Use default address
        addressData = addressesSnapshot.docs.first.data();
      } else {
        // Get first address if no default
        final allAddresses = await _firestore
            .collection('users')
            .doc(farmerId)
            .collection('addresses')
            .limit(1)
            .get();

        if (allAddresses.docs.isNotEmpty) {
          addressData = allAddresses.docs.first.data();
        } else {
          // Fallback to farmer's basic location info
          addressData = {
            'address': farmerData['address'] ?? '',
            'city': farmerData['city'] ?? '',
            'state': farmerData['state'] ?? '',
            'zipCode': farmerData['zipCode'] ?? '',
            'country': farmerData['country'] ?? 'Nigeria',
            'phoneNumber': farmerData['phoneNumber'] ?? '',
          };
        }
      }

      // Build full address string
      final fullAddress = _buildFullAddress(addressData);

      return {
        ...addressData,
        'fullAddress': fullAddress,
      };
    } catch (e) {
      print('Error getting farmer address: $e');
      // Return empty address as fallback
      return {
        'fullAddress': 'Address not available',
        'address': '',
        'city': '',
        'state': '',
        'zipCode': '',
        'country': 'Nigeria',
        'phoneNumber': '',
      };
    }
  }

  // Calculate delivery fee distribution per farmer
  double _calculateFarmerDeliveryFee({
    required double itemsTotal,
    required double totalDeliveryFee,
    required double totalCartValue,
  }) {
    if (totalCartValue == 0) return 0.0;

    final double proportion = itemsTotal / totalCartValue;
    return (totalDeliveryFee * proportion).roundToDouble();
  }

  // Get total value of all items in cart
  Future<double> _getTotalCartValue(List<QueryDocumentSnapshot> cartItems) async {
    double total = 0.0;

    for (final item in cartItems) {
      final data = item.data() as Map<String, dynamic>;
      total += (data['price'] as num).toDouble() * (data['quantity'] as int);
    }

    return total;
  }

  // Build full address string
  String _buildFullAddress(Map<String, dynamic> address) {
    final parts = [
      address['address'],
      address['city'],
      address['state'],
      address['zipCode'],
      address['country'],
    ].where((part) => part != null && part.toString().isNotEmpty).toList();

    return parts.join(', ');
  }

  // Update product quantities after purchase
  Future<void> _updateProductQuantities(List<QueryDocumentSnapshot> items) async {
    final batch = _firestore.batch();

    for (final item in items) {
      final data = item.data() as Map<String, dynamic>;
      final productId = data['productId'];
      final quantity = data['quantity'] as int;

      final productRef = _firestore.collection('produce_listings').doc(productId);

      batch.update(productRef, {
        'soldQuantity': FieldValue.increment(quantity),
        'availableQuantity': FieldValue.increment(-quantity),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  // Calculate estimated delivery date
  Timestamp _calculateEstimatedDelivery() {
    final now = DateTime.now();
    final deliveryDate = now.add(Duration(days: 2 + (DateTime.now().microsecondsSinceEpoch % 4)));
    return Timestamp.fromDate(deliveryDate);
  }

  // Notify farmer about new order
// Notify farmer about new order
// In CheckoutService class - Update the _notifyFarmer method
  Future<void> _notifyFarmer(String farmerId, String orderId) async {
    try {
      // Get order details for the notification message
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) return;

      final orderData = orderDoc.data()!;

      await _firestore.collection('notifications').add({
        'userId': farmerId,
        'type': 'new_order',  // Important: This type will differentiate from produce listing notifications
        'orderId': orderId,
        'title': 'New Order Received!',
        'message': 'You have received a new order #${orderId.substring(0, 8)}',
        'status': 'unread',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'orderData': {
          'orderId': orderId,
          'buyerName': orderData['buyerName'] ?? 'Customer',
          'totalAmount': orderData['totalAmount'] ?? 0,
          'status': orderData['status'] ?? 'pending',
          'itemsCount': (orderData['items'] as List).length,
        }
      });

      print('Order notification sent to farmer: $farmerId for order: $orderId');
    } catch (e) {
      print('Error notifying farmer: $e');
    }
  }  // Optional: Method to validate cart items before checkout
  Future<Map<String, dynamic>> validateCartBeforeCheckout() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) throw Exception('User not logged in');

    final cartSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('cart')
        .get();

    final List<String> outOfStockItems = [];
    final List<String> priceChangedItems = [];
    double totalAmount = 0.0;

    for (final item in cartSnapshot.docs) {
      final cartData = item.data();
      final productId = cartData['productId'];

      // Check product availability and current price
      final productDoc = await _firestore
          .collection('produce_listings')
          .doc(productId)
          .get();

      if (!productDoc.exists) {
        outOfStockItems.add(cartData['productName']);
        continue;
      }

      final productData = productDoc.data()!;
      final availableQuantity = productData['availableQuantity'] as int? ?? 0;
      final currentPrice = (productData['price'] as num).toDouble();
      final cartPrice = (cartData['price'] as num).toDouble();
      final quantity = cartData['quantity'] as int;

      // Check stock
      if (availableQuantity < quantity) {
        outOfStockItems.add(cartData['productName']);
      }

      // Check price changes
      if (currentPrice != cartPrice) {
        priceChangedItems.add(cartData['productName']);
      }

      totalAmount += currentPrice * quantity;
    }

    return {
      'isValid': outOfStockItems.isEmpty && priceChangedItems.isEmpty,
      'outOfStockItems': outOfStockItems,
      'priceChangedItems': priceChangedItems,
      'totalAmount': totalAmount,
      'totalItems': cartSnapshot.docs.length,
    };
  }
}
// Keep the existing ItemsSection, CheckoutItem, and AddressEditForm classes unchanged
class ItemsSection extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final Function(String) onRemove;

  const ItemsSection({
    required this.items,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Items',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              SizedBox(width: 5,),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Color(0xFF9EF84A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${items.length}',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 2),
        ListView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final data = items[index];
            return CheckoutItem(
              productName: data['productName'],
              farmerName: data['farmerName'],
              price: (data['price'] as num).toDouble(),
              quantity: data['quantity'],
              imageUrl: data['imageUrl'],
              isOutOfStock: data['isOutOfStock'],
              onRemove: () => onRemove(data['docId']),
            );
          },
        ),
      ],
    );
  }
}

class CheckoutItem extends StatelessWidget {
  final String productName;
  final String farmerName;
  final double price;
  final int quantity;
  final String imageUrl;
  final bool isOutOfStock;
  final VoidCallback onRemove;

  const CheckoutItem({
    required this.productName,
    required this.farmerName,
    required this.price,
    required this.quantity,
    required this.imageUrl,
    required this.isOutOfStock,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isOutOfStock ? Colors.grey.withOpacity(0.1) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: isOutOfStock ? Border.all(color: Colors.red) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  image: DecorationImage(
                    image: NetworkImage(imageUrl.isNotEmpty
                        ? imageUrl
                        : 'https://via.placeholder.com/60'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              if (isOutOfStock)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.3),
                    child: Center(
                      child: Text(
                        'OUT OF STOCK',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isOutOfStock ? Colors.grey : Color(0xFF9EF84A),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$quantity',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isOutOfStock ? Colors.grey : Color(0xFF1E293B),
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.location_on,
                        color: isOutOfStock ? Colors.grey : Color(0xFF0B7F40),
                        size: 16),
                    Text(
                      farmerName,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: isOutOfStock ? Colors.grey : Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            children: [
              Text(
                'N${_formatPrice(price * quantity)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isOutOfStock ? Colors.grey : Color(0xFF0B7F40),
                ),
              ),
              if (isOutOfStock)
                TextButton(
                  onPressed: onRemove,
                  child: Text(
                    'Remove',
                    style: TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatPrice(double price) {
    return price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},'
    );
  }
}

// Keep the AddressEditForm class exactly the same as before
class AddressEditForm extends StatefulWidget {
  final String? addressId;
  final String? initialAddress;
  final String? initialCity;
  final String? initialState;
  final String? initialZipCode;
  final String? initialCountry;
  final bool isDefault;
  final VoidCallback onSaved;

  const AddressEditForm({
    Key? key,
    this.addressId,
    this.initialAddress,
    this.initialCity,
    this.initialState,
    this.initialZipCode,
    this.initialCountry,
    this.isDefault = false,
    required this.onSaved,
  }) : super(key: key);

  @override
  _AddressEditFormState createState() => _AddressEditFormState();
}

class _AddressEditFormState extends State<AddressEditForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _zipCodeController;
  late TextEditingController _countryController;
  bool _isLoading = false;
  bool _setAsDefault = false;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.initialAddress ?? '');
    _cityController = TextEditingController(text: widget.initialCity ?? '');
    _stateController = TextEditingController(text: widget.initialState ?? '');
    _zipCodeController = TextEditingController(text: widget.initialZipCode ?? '');
    _countryController = TextEditingController(text: widget.initialCountry ?? '');
    _setAsDefault = widget.isDefault;
  }

  @override
  void dispose() {
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipCodeController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _saveAddress() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      final addressData = {
        'address': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _stateController.text.trim(),
        'zipCode': _zipCodeController.text.trim(),
        'country': _countryController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_setAsDefault) {
        // If setting as default, first remove default from all other addresses
        final addressesSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('addresses')
            .get();

        final batch = FirebaseFirestore.instance.batch();

        for (var doc in addressesSnapshot.docs) {
          batch.update(doc.reference, {
            'isDefault': false,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        addressData['isDefault'] = true;

        if (widget.addressId == null) {
          // Add new address
          addressData['createdAt'] = FieldValue.serverTimestamp();
          final newDocRef = FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('addresses')
              .doc();
          batch.set(newDocRef, addressData);
        } else {
          // Update existing address
          batch.update(
            FirebaseFirestore.instance
                .collection('users')
                .doc(userId)
                .collection('addresses')
                .doc(widget.addressId),
            addressData,
          );
        }

        await batch.commit();
      } else {
        // Not setting as default, just save normally
        if (widget.addressId == null) {
          // Add new address
          addressData['createdAt'] = FieldValue.serverTimestamp();
          addressData['isDefault'] = false;
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('addresses')
              .add(addressData);
        } else {
          // Update existing address
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('addresses')
              .doc(widget.addressId)
              .update(addressData);
        }
      }

      widget.onSaved();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving address: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _addressController,
            decoration: InputDecoration(
              labelText: 'Address',
              labelStyle: TextStyle(color: Color(0xFF0B3D3A)),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
            ),
            style: TextStyle(color: Colors.black),
            validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          ),
          TextFormField(
            controller: _cityController,
            decoration: InputDecoration(
              labelText: 'City',
              labelStyle: TextStyle(color: Color(0xFF0B3D3A)),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
            ),
            style: TextStyle(color: Colors.black),
            validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          ),
          TextFormField(
            controller: _stateController,
            decoration: InputDecoration(
              labelText: 'State',
              labelStyle: TextStyle(color: Color(0xFF0B3D3A)),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
            ),
            style: TextStyle(color: Colors.black),
            validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          ),
          TextFormField(
            controller: _zipCodeController,
            decoration: InputDecoration(
              labelText: 'Zip Code',
              labelStyle: TextStyle(color: Color(0xFF0B3D3A)),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
            ),
            keyboardType: TextInputType.number,
            style: TextStyle(color: Colors.black),
            validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          ),
          TextFormField(
            controller: _countryController,
            decoration: InputDecoration(
              labelText: 'Country',
              labelStyle: TextStyle(color: Color(0xFF0B3D3A)),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
            ),
            style: TextStyle(color: Colors.black),
            validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          ),
          SizedBox(height: 16),
          CheckboxListTile(
            title: Text(
              'Set as default address',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Colors.black,
              ),
            ),
            value: _setAsDefault,
            onChanged: (value) {
              setState(() {
                _setAsDefault = value ?? false;
              });
            },
            activeColor: Color(0xFF0B7F40),
          ),
          SizedBox(height: 20),
          ElevatedButton(
            onPressed: _isLoading ? null : _saveAddress,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 24),
            ),
            child: _isLoading
                ? CircularProgressIndicator()
                : Text('Save Address', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}