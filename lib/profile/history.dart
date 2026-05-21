import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../Consumer/receipt.dart';


import '../Consumer/Track.dart';
import '../Consumer/notificationstatus.dart';
import '../Consumer/home.dart';

class HistoryPage extends StatefulWidget {
  @override
  _HistoryPageState createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late TabController _tabController;
  final currentUserId = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF042E22),
      body: Stack(
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 54),
                Header(),
                SizedBox(height: 16),
                TabBar(
                  controller: _tabController,
                  indicatorColor: Color(0xFF9EF84A),
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.grey,
                  tabs: [
                    Tab(text: 'Pending'),
                    Tab(text: 'Completed'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Pending Tab - Only orders that are NOT completed or cancelled
                      StreamBuilder<QuerySnapshot>(
                        stream: currentUserId != null
                            ? _firestore
                            .collection('orders')
                            .where('buyerId', isEqualTo: currentUserId)
                            .where('status', whereIn: ['pending', 'processing', 'shipped', 'delivered'])
                            .orderBy('createdAt', descending: true)
                            .snapshots()
                            : null,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF9EF84A)),
                              ),
                            );
                          }
                          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                            return EmptyOrderState(
                              message: 'No pending orders yet',
                              buttonText: 'Continue Shopping',
                              onPressed: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (context) => MarketPage()),
                                );
                              },
                            );
                          }
                          return OrderList(
                            orders: snapshot.data!.docs,
                            showTrackButton: true,
                            showAcceptButton: true,
                          );
                        },
                      ),
                      // Completed Tab - Only completed or cancelled orders
                      StreamBuilder<QuerySnapshot>(
                        stream: currentUserId != null
                            ? _firestore
                            .collection('orders')
                            .where('buyerId', isEqualTo: currentUserId)
                            .where('status', whereIn: ['completed', 'cancelled'])
                            .orderBy('createdAt', descending: true)
                            .snapshots()
                            : null,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF9EF84A)),
                              ),
                            );
                          }
                          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                            return EmptyOrderState(
                              message: 'No completed orders yet',
                              buttonText: 'Continue Shopping',
                              onPressed: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (context) => MarketPage()),
                                );
                              },
                            );
                          }
                          return OrderList(
                            orders: snapshot.data!.docs,
                            showTrackButton: false,
                            showAcceptButton: true, // Show accept button for completed orders to allow rating
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Bottom Navigation Bar positioned at the bottom
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: BottomNavigationBarComponent(isOrdersActive: true),
            ),
          ),
        ],
      ),
    );
  }
}

class Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Back button aligned to the left
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
              color: const Color(0xFF0B7F40),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF9EF84A)),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),

        // Centered title
        Center(
          child: Text(
            'Order History',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),

        // Notification icon aligned to the right
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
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
      ],
    );
  }
}

class EmptyOrderState extends StatelessWidget {
  final String message;
  final String buttonText;
  final VoidCallback onPressed;

  const EmptyOrderState({
    required this.message,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_bag_outlined, size: 60, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 24),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              buttonText,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OrderList extends StatelessWidget {
  final List<QueryDocumentSnapshot> orders;
  final bool showTrackButton;
  final bool showAcceptButton;

  const OrderList({
    required this.orders,
    required this.showTrackButton,
    required this.showAcceptButton,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index].data() as Map<String, dynamic>;
        return OrderCard(
          order: order,
          orderRef: orders[index].reference,
          showTrackButton: showTrackButton,
          showAcceptButton: showAcceptButton,
        );
      },
    );
  }
}

class OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final DocumentReference orderRef;
  final bool showTrackButton;
  final bool showAcceptButton;

  const OrderCard({
    required this.order,
    required this.orderRef,
    required this.showTrackButton,
    required this.showAcceptButton,
  });

  Future<void> _acceptPackage(BuildContext context) async {
    try {
      // Navigate to track page with showRating true to open rating dialog
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TrackDeliveryPage(
            orderId: order['orderId'] ?? orderRef.id,
            showRating: true,
          ),
        ),
      );
    } catch (e) {
      print('Error accepting package: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error accepting package. Please try again.')),
      );
    }
  }

  void _navigateToReceipt(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReceiptPage(orderData: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final date = (order['createdAt'] as Timestamp).toDate();
    final formattedDate = DateFormat('MMM dd, yyyy').format(date);
    final items = order['items'] as List<dynamic>? ?? [];
    final firstItem = items.isNotEmpty ? items[0] : null;
    final itemsTotal = order['itemsTotal'] ?? 0.0;
    final deliveryFee = order['deliveryFee'] ?? 0.0;
    final totalAmount = order['totalAmount'] ?? 0.0;
    final isDelivered = order['status'] == 'delivered';
    final isCompleted = order['status'] == 'completed';
    final isReviewed = order['reviewed'] == true;

    return Container(
      margin: EdgeInsets.symmetric(vertical: 8),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color(0xFF042E22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFF9EF84A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Order #${order['orderNumber'] ?? order['orderId']?.substring(0, 8) ?? 'N/A'}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(order['status']).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _getStatusColor(order['status'])),
                ),
                child: Text(
                  _getStatusText(order['status']),
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _getStatusColor(order['status']),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),

          // Seller Info
          Text(
            'From: ${order['sellerName'] ?? 'Seller'}',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: Color(0xFF9EF84A),
            ),
          ),
          SizedBox(height: 8),

          // Items Preview
          if (items.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Image
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    image: DecorationImage(
                      image: NetworkImage(firstItem?['productImage'] ?? firstItem?['imageUrl'] ?? 'https://via.placeholder.com/80'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // First item
                      Text(
                        '${firstItem?['productName'] ?? firstItem?['name']} (x${firstItem?['quantity']})',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${firstItem?['unit'] ?? 'kg'} • ${_formatPrice((firstItem?['price'] ?? 0).toDouble())}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),

                      // Additional items count
                      if (items.length > 1)
                        Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            '+ ${items.length - 1} more item${items.length > 2 ? 's' : ''}',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: Color(0xFF9EF84A),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
          ],

          // Order Summary
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                _buildSummaryRow('Items Total:', _formatPrice(itemsTotal)),
                _buildSummaryRow('Delivery Fee:', _formatPrice(deliveryFee)),
                Divider(color: Colors.white.withOpacity(0.3), height: 16),
                _buildSummaryRow(
                  'Total Amount:',
                  _formatPrice(totalAmount),
                  isTotal: true,
                ),
              ],
            ),
          ),
          SizedBox(height: 12),

          // Footer with Date and Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Date and Estimated Delivery
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                    if (order['estimatedDelivery'] != null)
                      Text(
                        'Est. Delivery: ${DateFormat('MMM dd').format((order['estimatedDelivery'] as Timestamp).toDate())}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: Color(0xFF9EF84A),
                        ),
                      ),
                  ],
                ),
              ),

              // Buttons
              Row(
                children: [
                  // Track Button (only for pending/delivered orders)
                  if (showTrackButton)
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TrackDeliveryPage(
                              orderId: order['orderId'] ?? orderRef.id,
                              showRating: false,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF9EF84A),
                        foregroundColor: Colors.black,
                        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.track_changes, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'Track',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Accept Package Button (for delivered orders in pending tab and completed orders that haven't been reviewed)
                  if (showAcceptButton && (isDelivered || isCompleted) && !isReviewed)
                    SizedBox(width: 8),
                  if (showAcceptButton && (isDelivered || isCompleted) && !isReviewed)
                    ElevatedButton(
                      onPressed: () => _acceptPackage(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF0B7F40),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'Rate',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Get Receipt Button (for completed orders)
                  if (isCompleted)
                    SizedBox(width: 8),
                  if (isCompleted)
                    ElevatedButton(
                      onPressed: () => _navigateToReceipt(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Color(0xFF0B7F40),
                        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(color: Color(0xFF0B7F40)),
                        ),
                        elevation: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'Receipt',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: isTotal ? 14 : 12,
              color: isTotal ? Color(0xFF9EF84A) : Colors.white70,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: isTotal ? 14 : 12,
              color: isTotal ? Color(0xFF9EF84A) : Colors.white,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'processing':
        return Colors.blue;
      case 'shipped':
      case 'enroute':
        return Colors.lightBlue;
      case 'delivered':
        return Color(0xFF9EF84A);
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.white;
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'processing':
        return 'Processing';
      case 'shipped':
      case 'enroute':
        return 'Shipped';
      case 'delivered':
        return 'Delivered';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  String _formatPrice(double price) {
    return '₦${price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},'
    )}';
  }
}

class BottomNavigationBarComponent extends StatelessWidget {
  final bool isHomeActive;
  final bool isMarketActive;
  final bool isOrdersActive;
  final bool isProfileActive;

  const BottomNavigationBarComponent({
    this.isHomeActive = false,
    this.isMarketActive = false,
    this.isOrdersActive = false,
    this.isProfileActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.8,
      decoration: BoxDecoration(
        color: Color(0xFF042E22),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 5,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            BottomNavItem(
              icon: Icons.home,
              label: 'Home',
              isActive: isHomeActive,
              onTap: () => Navigator.pushReplacementNamed(context, '/home'),
            ),
            BottomNavItem(
              icon: Icons.store,
              label: 'Market',
              isActive: isMarketActive,
              onTap: () => Navigator.pushNamed(context, '/categories'),
            ),
            BottomNavItem(
              icon: Icons.shopping_cart,
              label: 'Orders',
              isActive: isOrdersActive,
              onTap: () => Navigator.pushNamed(context, '/cart'),
            ),
            BottomNavItem(
              icon: Icons.person,
              label: 'Profile',
              isActive: isProfileActive,
              onTap: () => Navigator.pushNamed(context, '/profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const BottomNavItem({
    required this.icon,
    required this.label,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isActive ? Color(0xFF9EF84A) : Color(0xFF0B7F40),
            size: 24,
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: isActive ? Color(0xFF9EF84A) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}