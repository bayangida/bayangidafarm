// services/cart_cleanup_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// services/cart_cleanup_service.dart
class CartCleanupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Clean expired cart items for a specific user
  Future<void> cleanExpiredCartItems(String? userId) async {
    // Add null check at the beginning
    if (userId == null || userId.isEmpty) {
      print('User ID is null or empty, skipping cart cleanup');
      return;
    }

    try {
      final cartRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('cart');

      final cartSnapshot = await cartRef.get();
      final batch = _firestore.batch();
      bool hasExpiredItems = false;

      for (var cartItem in cartSnapshot.docs) {
        final data = cartItem.data();
        final addedAt = data['addedAt'] as Timestamp?;

        if (addedAt != null && _isExpired(addedAt)) {
          // Get product ID to update sold quantity
          final productId = data['productId'];
          final quantity = data['quantity'] as int? ?? 0;

          // Delete from cart
          batch.delete(cartItem.reference);

          // Update sold quantity in listing
          if (productId != null && quantity > 0) {
            batch.update(
              _firestore.collection('produce_listings').doc(productId),
              {
                'soldQuantity': FieldValue.increment(-quantity),
                'updatedAt': FieldValue.serverTimestamp(),
              },
            );
          }

          hasExpiredItems = true;
        }
      }

      if (hasExpiredItems) {
        await batch.commit();
        print('Expired cart items cleaned for user: $userId');
      }
    } catch (e) {
      print('Error cleaning expired cart items: $e');
    }
  }

  // Clean expired cart items for all users (admin function)
  Future<void> cleanAllExpiredCartItems() async {
    try {
      final usersSnapshot = await _firestore.collection('users').get();

      for (var userDoc in usersSnapshot.docs) {
        await cleanExpiredCartItems(userDoc.id);
      }
    } catch (e) {
      print('Error cleaning all expired cart items: $e');
    }
  }

  bool _isExpired(Timestamp addedAt) {
    final addedTime = addedAt.toDate();
    final now = DateTime.now();
    final difference = now.difference(addedTime);

    // Check if more than 1 hour has passed
    return difference.inHours >= 1;
  }
}