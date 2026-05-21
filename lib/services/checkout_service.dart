import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CheckoutService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> createOrderFromCart({
    required String paymentReference,
    required String addressId,
    required double deliveryFee, // Add delivery fee parameter
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) throw Exception('User not logged in');

    // Get the selected address
    final addressDoc = await _firestore
        .collection('users')
        .doc(userId)
        .collection('addresses')
        .doc(addressId)
        .get();

    if (!addressDoc.exists) {
      throw Exception('Selected address not found');
    }

    final address = addressDoc.data()!;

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

      // Calculate total amount for this farmer's order
      final double itemsTotal = items.fold(0.0, (sum, item) {
        final data = item.data() as Map<String, dynamic>;
        return sum + (data['price'] as num).toDouble() * (data['quantity'] as int);
      });

      // Calculate delivery fee per farmer (distribute total delivery fee proportionally)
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
            'unit': data['unit'] ?? 'kg', // Include unit if available
          };
        }).toList(),
        'itemsTotal': itemsTotal,
        'deliveryFee': farmerDeliveryFee,
        'totalAmount': itemsTotal + farmerDeliveryFee,
        'address': {
          'addressId': addressId,
          'fullAddress': _buildFullAddress(address),
          'street': address['address'],
          'city': address['city'],
          'state': address['state'],
          'zipCode': address['zipCode'],
          'country': address['country'],
          'landmark': address['landmark'] ?? '',
          'phoneNumber': address['phoneNumber'] ?? '',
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

      // Send notification to farmer (optional)
      await _notifyFarmer(farmerId, orderRef.id);
    }
  }

  // Calculate delivery fee distribution per farmer
  double _calculateFarmerDeliveryFee({
    required double itemsTotal,
    required double totalDeliveryFee,
    required double totalCartValue,
  }) {
    if (totalCartValue == 0) return 0.0;

    // Distribute delivery fee proportionally based on order value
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
    ].where((part) => part != null && part.isNotEmpty).toList();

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

      // Use transaction-like update to ensure data consistency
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
    // Add 2-5 days for delivery
    final deliveryDate = now.add(Duration(days: 2 + (DateTime.now().microsecondsSinceEpoch % 4)));
    return Timestamp.fromDate(deliveryDate);
  }

  // Notify farmer about new order (optional)
  Future<void> _notifyFarmer(String farmerId, String orderId) async {
    try {
      await _firestore
          .collection('users')
          .doc(farmerId)
          .collection('notifications')
          .add({
        'type': 'new_order',
        'orderId': orderId,
        'message': 'You have received a new order!',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error notifying farmer: $e');
      // Don't throw error as this shouldn't block order creation
    }
  }

  // Optional: Method to validate cart items before checkout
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

  // Optional: Method to get order summary for confirmation
  Future<Map<String, dynamic>> getOrderSummary({
    required String addressId,
    required double deliveryFee,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) throw Exception('User not logged in');

    final cartSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('cart')
        .get();

    final addressDoc = await _firestore
        .collection('users')
        .doc(userId)
        .collection('addresses')
        .doc(addressId)
        .get();

    final double itemsTotal = await _getTotalCartValue(cartSnapshot.docs);
    final double totalAmount = itemsTotal + deliveryFee;

    return {
      'itemsCount': cartSnapshot.docs.length,
      'itemsTotal': itemsTotal,
      'deliveryFee': deliveryFee,
      'totalAmount': totalAmount,
      'address': addressDoc.data(),
      'estimatedDelivery': _calculateEstimatedDelivery().toDate().toString(),
    };
  }
}