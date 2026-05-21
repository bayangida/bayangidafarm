import 'package:bayangida/Consumer/notificationstatus.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import '../Consumer/home.dart';
import '../providers/addressprovider.dart';
import '../providers/user_provider.dart';
import '../Consumer/checkout.dart';

class CartPage extends StatefulWidget {
  @override
  _CartPageState createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final CheckoutService _checkoutService = CheckoutService();
  double _totalPrice = 0.0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Clean up old cart items when the page loads
    _cleanupOldCartItems();
  }

  Future<void> _cleanupOldCartItems() async {
    final user = Provider.of<UserProvider>(context, listen: false);

    try {
      final oneHourAgo = DateTime.now().subtract(Duration(hours: 1));

      final oldCartItems = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .where('createdAt', isLessThan: oneHourAgo)
          .get();

      if (oldCartItems.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();

        for (var doc in oldCartItems.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final productId = data['productId'];
          final quantity = data['quantity'] as int? ?? 0;

          // Delete from cart
          batch.delete(doc.reference);

          // Restore sold quantity in listing
          if (quantity > 0) {
            batch.update(
              FirebaseFirestore.instance.collection('produce_listings').doc(productId),
              {
                'soldQuantity': FieldValue.increment(-quantity),
                'updatedAt': FieldValue.serverTimestamp(),
              },
            );
          }
        }

        await batch.commit();
        print('Cleaned up ${oldCartItems.docs.length} old cart items');
      }
    } catch (e) {
      print('Error cleaning up old cart items: $e');
    }
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      itemCount: 3, // Show 3 skeleton items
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

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserProvider>(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Header(
            onAddressSelected: (addressId, fullAddress) {
              // Update cart items with the selected receiver address
              _updateCartWithReceiverAddress(fullAddress);
            },
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .collection('cart')
                  .snapshots(),
              builder: (context, cartSnapshot) {
                if (cartSnapshot.connectionState == ConnectionState.waiting) {
                  return _buildShimmerLoading();
                }

                if (!cartSnapshot.hasData || cartSnapshot.data!.docs.isEmpty) {
                  return Center(
                      child: Text(
                        'Your cart is empty',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          color: Color(0xFF475569),
                        ),
                      ));
                }

                // Calculate total price
                _totalPrice = 0.0;
                cartSnapshot.data!.docs.forEach((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  _totalPrice += (data['price'] as num).toDouble() * (data['quantity'] as int);
                });

                return ListView.builder(
                  itemCount: cartSnapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final cartItem = cartSnapshot.data!.docs[index];
                    final data = cartItem.data() as Map<String, dynamic>;

                    // Check if item is older than 1 hour
                    final createdAt = data['createdAt'] as Timestamp?;
                    final isExpired = createdAt != null &&
                        DateTime.now().difference(createdAt.toDate()).inHours >= 1;

                    if (isExpired) {
                      // This item will be automatically removed in the next cleanup
                      // For now, we'll show it as out of stock
                      return CartItem(
                        cartItemId: cartItem.id,
                        productName: data['productName'],
                        farmerName: data['farmerName'],
                        price: (data['price'] as num).toDouble(),
                        imageUrl: data['imageUrl'],
                        quantity: data['quantity'],
                        isOutOfStock: true,
                        isExpired: true,
                        onQuantityChanged: (newQuantity) async {
                          await _updateCartItemQuantity(
                            cartItem.reference,
                            newQuantity,
                            productId: data['productId'],
                          );
                        },
                        onRemove: () {
                          _removeFromCart(cartItem.reference, productId: data['productId']);
                        },
                      );
                    }

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('produce_listings')
                          .doc(data['productId'])
                          .get(),
                      builder: (context, listingSnapshot) {
                        if (listingSnapshot.connectionState == ConnectionState.waiting) {
                          return _buildCartItemShimmer();
                        }

                        if (!listingSnapshot.hasData || !listingSnapshot.data!.exists) {
                          return CartItem(
                            cartItemId: cartItem.id,
                            productName: data['productName'],
                            farmerName: data['farmerName'],
                            price: (data['price'] as num).toDouble(),
                            imageUrl: data['imageUrl'],
                            quantity: data['quantity'],
                            isOutOfStock: true,
                            onQuantityChanged: (newQuantity) async {
                              await _updateCartItemQuantity(
                                cartItem.reference,
                                newQuantity,
                                productId: data['productId'],
                              );
                            },
                            onRemove: () {
                              _removeFromCart(cartItem.reference, productId: data['productId']);
                            },
                          );
                        }

                        final listingData = listingSnapshot.data!.data() as Map<String, dynamic>;
                        final available = listingData['availableQuantity'] as int? ?? 0;
                        final sold = listingData['soldQuantity'] as int? ?? 0;
                        final isOutOfStock = sold > available;

                        return CartItem(
                          cartItemId: cartItem.id,
                          productName: data['productName'],
                          farmerName: data['farmerName'],
                          price: (data['price'] as num).toDouble(),
                          imageUrl: data['imageUrl'],
                          quantity: data['quantity'],
                          isOutOfStock: isOutOfStock,
                          maxQuantity: (available - sold + (data['quantity'] as num).toInt()).toInt(),
                          onQuantityChanged: (newQuantity) async {
                            await _updateCartItemQuantity(
                              cartItem.reference,
                              newQuantity,
                              productId: data['productId'],
                            );
                          },
                          onRemove: () {
                            _removeFromCart(cartItem.reference, productId: data['productId']);
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          TotalSection(
            totalPrice: _totalPrice,
            isLoading: _isLoading,
            onCheckout: () async {
              if (_isLoading) return;
              setState(() => _isLoading = true);

              // First validate all items in cart
              final isValid = await _validateCartItems();

              if (isValid) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CheckoutPage()),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Some items in your cart are no longer available')),
                );
              }

              setState(() => _isLoading = false);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: BottomNavigationBarComponent(isOrdersActive: true),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItemShimmer() {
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
  }

  Future<void> _updateCartWithReceiverAddress(String fullAddress) async {
    final user = Provider.of<UserProvider>(context, listen: false);

    try {
      final cartSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .get();

      final batch = FirebaseFirestore.instance.batch();

      for (var cartItem in cartSnapshot.docs) {
        batch.update(cartItem.reference, {
          'receiverAddress': fullAddress,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      print('Updated ${cartSnapshot.docs.length} cart items with receiver address');
    } catch (e) {
      print('Error updating cart with receiver address: $e');
    }
  }

  Future<bool> _validateCartItems() async {
    final user = Provider.of<UserProvider>(context, listen: false);
    final cartSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('cart')
        .get();

    for (var cartItem in cartSnapshot.docs) {
      final data = cartItem.data() as Map<String, dynamic>;

      // Check if item is expired
      final createdAt = data['createdAt'] as Timestamp?;
      final isExpired = createdAt != null &&
          DateTime.now().difference(createdAt.toDate()).inHours >= 1;

      if (isExpired) {
        return false;
      }

      final listingDoc = await FirebaseFirestore.instance
          .collection('produce_listings')
          .doc(data['productId'])
          .get();

      if (!listingDoc.exists) {
        return false;
      }

      final listingData = listingDoc.data() as Map<String, dynamic>;
      final available = listingData['availableQuantity'] as int? ?? 0;
      final sold = listingData['soldQuantity'] as int? ?? 0;

      if (sold > available) {
        return false;
      }
    }

    return true;
  }

  Future<void> _updateCartItemQuantity(
      DocumentReference ref,
      int newQuantity, {
        required String productId,
      }) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      // Get current listing data
      final listingDoc = await FirebaseFirestore.instance
          .collection('produce_listings')
          .doc(productId)
          .get();

      if (!listingDoc.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Product no longer available')),
        );
        await ref.delete();
        return;
      }

      final listingData = listingDoc.data() as Map<String, dynamic>;
      final available = listingData['availableQuantity'] as int? ?? 0;
      final sold = listingData['soldQuantity'] as int? ?? 0;

      // Get current cart quantity
      final cartDoc = await ref.get();
      final currentCartQuantity = cartDoc.exists
          ? (cartDoc.data() as Map<String, dynamic>)['quantity'] as int? ?? 0
          : 0;

      // Calculate net change
      final quantityChange = newQuantity - currentCartQuantity;

      // Check if new quantity would exceed available stock
      if (sold + quantityChange > available) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Not enough stock available')),
        );
        return;
      }

      // Start batch write
      final batch = FirebaseFirestore.instance.batch();

      if (newQuantity > 0) {
        batch.update(ref, {
          'quantity': newQuantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        batch.delete(ref);
      }

      // Update sold quantity in listing
      batch.update(listingDoc.reference, {
        'soldQuantity': FieldValue.increment(quantityChange),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update cart: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _removeFromCart(DocumentReference ref, {required String productId}) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      // Get current cart quantity
      final cartDoc = await ref.get();
      if (!cartDoc.exists) return;

      final currentCartQuantity = (cartDoc.data() as Map<String, dynamic>)['quantity'] as int? ?? 0;
      if (currentCartQuantity == 0) {
        await ref.delete();
        return;
      }

      // Start batch write
      final batch = FirebaseFirestore.instance.batch();

      // Delete from cart
      batch.delete(ref);

      // Update sold quantity in listing
      batch.update(
        FirebaseFirestore.instance.collection('produce_listings').doc(productId),
        {
          'soldQuantity': FieldValue.increment(-currentCartQuantity),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      await batch.commit();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove item: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }
}

class CartItem extends StatefulWidget {
  final String cartItemId;
  final String productName;
  final String farmerName;
  final double price;
  final String imageUrl;
  final int quantity;
  final bool isOutOfStock;
  final bool isExpired;
  final int? maxQuantity;
  final Function(int) onQuantityChanged;
  final Function() onRemove;

  const CartItem({
    required this.cartItemId,
    required this.productName,
    required this.farmerName,
    required this.price,
    required this.imageUrl,
    required this.quantity,
    required this.isOutOfStock,
    this.isExpired = false,
    this.maxQuantity,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  @override
  _CartItemState createState() => _CartItemState();
}

class _CartItemState extends State<CartItem> {
  late int _quantity;

  @override
  void initState() {
    super.initState();
    _quantity = widget.quantity;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      padding: EdgeInsets.all(2),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  image: DecorationImage(
                    image: _getImageProvider(widget.imageUrl),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              if (widget.isOutOfStock || widget.isExpired)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    color: widget.isExpired ? Colors.orange : Colors.red,
                    child: Center(
                      child: Text(
                        widget.isExpired ? 'EXPIRED' : 'OUT OF STOCK',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 1,
                left: 4,
                child: Container(
                  height: 36,
                  width: 36,
                  decoration: const BoxDecoration(
                    color: Color(0xFF9EF84A),
                    shape: BoxShape.circle,
                  ),
                  child: InkWell(
                    onTap: widget.onRemove,
                    borderRadius: BorderRadius.circular(18),
                    child: Center(
                      child: Image.asset(
                        'assets/images/Delete.png',
                        height: 20,
                        width: 20,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              )
            ],
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  widget.productName,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.location_on, color: Color(0xFF0B7F40), size: 16),
                    Expanded(
                      child: Text(
                        widget.farmerName,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 17),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'N${_formatPrice(widget.price)}',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: QuantityControls(
                        quantity: _quantity,
                        isOutOfStock: widget.isOutOfStock || widget.isExpired,
                        maxQuantity: widget.maxQuantity,
                        onIncrement: () {
                          if (widget.isOutOfStock || widget.isExpired) return;
                          final newQuantity = _quantity + 1;
                          if (widget.maxQuantity != null && newQuantity > widget.maxQuantity!) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Maximum available quantity reached')),
                            );
                            return;
                          }
                          setState(() => _quantity = newQuantity);
                          widget.onQuantityChanged(newQuantity);
                        },
                        onDecrement: () {
                          if (widget.isExpired) return;
                          final newQuantity = _quantity > 1 ? _quantity - 1 : 1;
                          setState(() => _quantity = newQuantity);
                          widget.onQuantityChanged(newQuantity);
                        },
                      ),
                    ),
                  ],
                ),
                if (widget.isExpired)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      'This item has expired and will be removed',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: Colors.orange,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider _getImageProvider(String imageUrl) {
    if (imageUrl.isNotEmpty && imageUrl.startsWith('http')) {
      return NetworkImage(imageUrl);
    } else {
      // Use a simple color placeholder instead of external URL
      return AssetImage('assets/images/placeholder.png');
    }
  }

  String _formatPrice(double price) {
    return price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},'
    );
  }
}

class QuantityControls extends StatelessWidget {
  final int quantity;
  final bool isOutOfStock;
  final int? maxQuantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  const QuantityControls({
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
    this.isOutOfStock = false,
    this.maxQuantity,
  });

  @override
  Widget build(BuildContext context) {
    final canIncrement = !isOutOfStock && (maxQuantity == null || quantity < maxQuantity!);

    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.remove_circle,
              color: isOutOfStock ? Colors.grey : Color(0xFF0B7F40),
              size: 30),
          onPressed: isOutOfStock ? null : onDecrement,
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: Color(0xFF9EF84A),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$quantity',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        IconButton(
          icon: Icon(Icons.add_circle,
              color: !canIncrement ? Colors.grey : Color(0xFF0B7F40),
              size: 30),
          onPressed: canIncrement ? onIncrement : null,
        ),
      ],
    );
  }
}

class TotalSection extends StatelessWidget {
  final double totalPrice;
  final bool isLoading;
  final VoidCallback onCheckout;

  const TotalSection({
    required this.totalPrice,
    this.isLoading = false,
    required this.onCheckout,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total  N${_formatPrice(totalPrice)}',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          ElevatedButton(
            onPressed: isLoading ? null : onCheckout,
            style: ElevatedButton.styleFrom(
              backgroundColor: isLoading ? Colors.grey : Color(0xFF0B7F40),
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: isLoading
                ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : Text(
              'Checkout',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white,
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

          Padding(
            padding: EdgeInsets.only(
                top: 1.0,
                bottom: 190,
                right: 5
            ),
            child: Center(
              child: Text(
                'Cart',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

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
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
        final defaultAddress = _addresses.firstWhere(
              (addr) => addr['isDefault'] == true,
          orElse: () => _addresses.isNotEmpty ? _addresses.first : {},
        );

        if (defaultAddress.isNotEmpty) {
          _selectedAddressId = defaultAddress['id'];
          final fullAddress = _buildAddressText(_selectedAddressId!);
          widget.onAddressSelected(_selectedAddressId, fullAddress);
        }
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading addresses: ${e.toString()}')),
      );
    }
  }

  Future<void> _setDefaultAddress(String addressId) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    try {
      // First, remove default from all addresses
      final batch = FirebaseFirestore.instance.batch();

      final addressesSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();

      for (var doc in addressesSnapshot.docs) {
        batch.update(doc.reference, {
          'isDefault': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Then set the selected address as default
      batch.update(
        FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('addresses')
            .doc(addressId),
        {
          'isDefault': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      await batch.commit();

      // Update local state
      setState(() {
        for (var address in _addresses) {
          address['isDefault'] = address['id'] == addressId;
        }
      });

      print('Default address updated to: $addressId');
    } catch (e) {
      print('Error setting default address: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to set default address')),
      );
    }
  }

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
          'receiverAddressId': addressId, // Store the address ID as well
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      print('Updated ${cartSnapshot.docs.length} cart items with receiver address');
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
        title: Text('Select Address'),
        content: Container(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _addresses.length,
            itemBuilder: (context, index) {
              final address = _addresses[index];
              final isSelected = address['id'] == _selectedAddressId;
              final isDefault = address['isDefault'] == true;

              return Card(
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
                  subtitle: Text(
                    '${address['state']}, ${address['country']}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                    ),
                  ),
                  trailing: isSelected ? Icon(Icons.check, color: Color(0xFF0B7F40)) : null,
                  onTap: () async {
                    final addressId = address['id'];
                    final fullAddress = _buildAddressText(addressId);

                    // Set as default address in user directory
                    await _setDefaultAddress(addressId);

                    // Update cart with receiver address
                    await _updateCartWithReceiverAddress(addressId, fullAddress);

                    // Update local state
                    setState(() {
                      _selectedAddressId = addressId;
                    });

                    // Notify parent widget
                    widget.onAddressSelected(addressId, fullAddress);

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
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _showEditAddressDialog();
            },
            child: Text('Add New'),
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
              'Add Address',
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
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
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
                Text(
                  'Selected Address:',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  _buildAddressText(_selectedAddressId!),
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
                'Edit',
                style: TextStyle(
                  fontFamily: 'Poppins',
                ),
              ),
            ),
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

  String _buildAddressText(String addressId) {
    final address = _addresses.firstWhere(
          (addr) => addr['id'] == addressId,
      orElse: () => {},
    );

    if (address.isEmpty) return '';

    return [
      address['address'],
      address['city'],
      address['state'],
      address['zipCode'],
      address['country'],
    ].where((part) => part != null && part.isNotEmpty).join(', ');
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