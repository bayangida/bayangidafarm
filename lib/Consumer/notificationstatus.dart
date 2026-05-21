import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'Track.dart';

class NotificationsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF042E22),
      body: Column(
        children: [
          // Header Section - Fixed positioning
          Container(
            color: const Color(0xFF042E22),
            padding: const EdgeInsets.only(top: 54, bottom: 16, left: 16, right: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Back Button
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xFF9EF84A),
                    shape: BoxShape.circle,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.arrow_back, size: 20),
                      ),
                    ),
                  ),
                ),
                // Centered Title
                const Text(
                  'Notifications',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                // Empty container for balanced spacing
                Container(
                  width: 32,
                  height: 32,
                ),
              ],
            ),
          ),
          // Notifications List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('notifications')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF9EF84A)),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No notifications yet',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final notification = snapshot.data!.docs[index];
                    final data = notification.data() as Map<String, dynamic>;

                    return _NotificationCard(
                      notification: data,
                      notificationId: notification.id,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final Map<String, dynamic> notification;
  final String notificationId;

  const _NotificationCard({
    required this.notification,
    required this.notificationId,
  });

  @override
  Widget build(BuildContext context) {
    final date = (notification['createdAt'] as Timestamp).toDate();
    final formattedDate = '${date.day}/${date.month}/${date.year}';

    // Get the orderId from the notification
    final orderId = notification['orderId'] ?? '';

    return GestureDetector(
      onTap: () {
        if (orderId.isNotEmpty) {
          // Navigate to TrackDeliveryPage with the orderId
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TrackDeliveryPage(
                orderId: orderId,
                showRating: false, // Set to true if you want to show rating dialog on open
              ),
            ),
          );
        } else {
          // Show a snackbar if orderId is not available
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Order information not available'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF042E22),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF9EF84A)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Notification Icon
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF0B7F40),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.notifications,
                color: Color(0xFF9EF84A),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Status
                  Text(
                    'Order ${notification['status'] ?? 'updated'}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Order ID
                  Text(
                    'Order #${notification['orderId']?.substring(0, 8) ?? 'N/A'}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: Color(0xFF9EF84A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Quantity
                  if (notification['quantity'] != null)
                    Text(
                      'Quantity: ${notification['quantity']}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                  const SizedBox(height: 4),
                  // Address
                  if (notification['address'] != null)
                    Text(
                      'From: ${notification['address']}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                  const SizedBox(height: 4),
                  // Date
                  Text(
                    formattedDate,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            // Add a forward arrow to indicate tappable
            const Icon(
              Icons.arrow_forward_ios,
              color: Color(0xFF9EF84A),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}