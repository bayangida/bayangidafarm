import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../Consumer/home.dart';
import '../Consumer/receipt.dart' hide BottomNavigationBarComponent;
import 'notificationstatus.dart';

class TrackDeliveryPage extends StatefulWidget {
  final String orderId;
  final bool showRating;

  const TrackDeliveryPage({
    Key? key,
    required this.orderId,
    this.showRating = false
  }) : super(key: key);

  @override
  _TrackDeliveryPageState createState() => _TrackDeliveryPageState();
}

class _TrackDeliveryPageState extends State<TrackDeliveryPage> {
  Stream<DocumentSnapshot>? _orderStream;
  Map<String, dynamic>? _orderData;
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _setupOrderStream();

    // Show rating dialog if opened with showRating true
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.showRating && _orderData != null) {
        _showRatingDialog(context);
      }
    });
  }

  void _setupOrderStream() {
    if (widget.orderId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Order ID not available';
      });
      return;
    }

    _orderStream = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots();

    setState(() {
      _isLoading = false;
    });
  }

  @override
  void didUpdateWidget(TrackDeliveryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      _setupOrderStream();
    }
  }

  Future<void> _acceptPackage() async {
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .update({
        'status': 'completed',
        'deliveredAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Show rating dialog
      _showRatingDialog(context);
    } catch (e) {
      print('Error accepting package: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error accepting package. Please try again.')),
      );
    }
  }

  void _showRatingDialog(BuildContext context) {
    if (_orderData == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return RatingDialog(
          orderId: widget.orderId,
          orderData: _orderData!,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF042E22),
      body: Column(
        children: [
          SizedBox(height: 15,),
          Header(),
          if (!_isLoading && widget.orderId.isNotEmpty)
            StreamBuilder<DocumentSnapshot>(
              stream: _orderStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return OrderNumber(
                    orderData: null,
                    isLoading: false,
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return OrderNumber(
                    orderData: null,
                    isLoading: true,
                  );
                }

                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return OrderNumber(
                    orderData: null,
                    isLoading: false,
                  );
                }

                _orderData = snapshot.data!.data() as Map<String, dynamic>;

                return OrderNumber(
                  orderData: _orderData,
                  isLoading: false,
                );
              },
            )
          else
            OrderNumber(
              orderData: null,
              isLoading: _isLoading,
            ),
          Expanded(
            child: Container(
              color: Colors.white,
              child: _buildContent(),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: BottomNavigationBarComponent(isOrdersActive: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (widget.orderId.isEmpty) {
      return _buildErrorState('Order ID not available');
    }

    if (_isLoading) {
      return _buildLoadingState();
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: _orderStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildErrorState('Error loading order details');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _buildErrorState('Order not found');
        }

        final orderData = snapshot.data!.data() as Map<String, dynamic>;
        _orderData = orderData;

        // Show rating dialog if opened with showRating true and order is completed
        if (widget.showRating &&
            (orderData['status'] == 'delivered' ||
                orderData['status'] == 'completed') &&
            orderData['reviewed'] != true) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showRatingDialog(context);
          });
        }

        return TrackingContent(
          orderData: orderData,
          onAcceptPackage: _acceptPackage,
          showRating: widget.showRating,
        );
      },
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF0B7F40)),
          SizedBox(height: 16),
          Text(
            'Loading order details...',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red,
          ),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              color: Color(0xFF475569),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
            ),
            child: Text(
              'Go Back',
              style: TextStyle(
                fontFamily: 'Poppins',
                color: Colors.white,
              ),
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
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Color(0xFF0B7F40),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                ),
              ),
              SizedBox(width: 75),
              Text(
                'Track Delivery',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          GestureDetector(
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
        ],
      ),
    );
  }
}

class OrderNumber extends StatelessWidget {
  final Map<String, dynamic>? orderData;
  final bool isLoading;

  const OrderNumber({
    Key? key,
    required this.orderData,
    required this.isLoading,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: isLoading
          ? Container(
        height: 20,
        width: 150,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(4),
        ),
      )
          : Text(
        'Order No #${orderData?['orderId']?.toString().substring(0, 8).toUpperCase() ?? 'Unknown'}',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
    );
  }
}

class TrackingContent extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final VoidCallback onAcceptPackage;
  final bool showRating;

  const TrackingContent({
    Key? key,
    required this.orderData,
    required this.onAcceptPackage,
    this.showRating = false,
  }) : super(key: key);

  @override
  _TrackingContentState createState() => _TrackingContentState();
}

class _TrackingContentState extends State<TrackingContent> {
  String _getCurrentStatus() {
    final status = widget.orderData['status'] ?? 'pending';
    return status;
  }

  String _getReceiverAddress() {
    if (widget.orderData['receiverAddress'] != null) {
      return widget.orderData['receiverAddress'];
    }

    if (widget.orderData['address'] != null) {
      if (widget.orderData['address'] is String) {
        return widget.orderData['address'];
      } else if (widget.orderData['address'] is Map) {
        final address = widget.orderData['address'] as Map<String, dynamic>;
        if (address['fullAddress'] != null) {
          return address['fullAddress'];
        } else {
          final parts = [
            address['street'],
            address['city'],
            address['state'],
            address['zipCode'],
            address['country'],
          ].where((part) => part != null && part.isNotEmpty).toList();
          return parts.join(', ');
        }
      }
    }

    return 'Address not available';
  }

  List<DeliveryStep> _getDeliverySteps() {
    final currentStatus = _getCurrentStatus();
    final orderDate = (widget.orderData['createdAt'] as Timestamp).toDate();
    final receiverAddress = _getReceiverAddress();

    final confirmedTime = widget.orderData['createdAt'] != null
        ? (widget.orderData['createdAt'] as Timestamp)
        : _getStepTimestamp(orderDate, 0);

    final processingTime = widget.orderData['processingAt'] != null
        ? (widget.orderData['processingAt'] as Timestamp)
        : null;

    final shippedTime = widget.orderData['shippedAt'] != null
        ? (widget.orderData['shippedAt'] as Timestamp)
        : null;

    final deliveredTime = widget.orderData['deliveredAt'] != null
        ? (widget.orderData['deliveredAt'] as Timestamp)
        : null;

    return [
      DeliveryStep(
        title: 'Order Confirmed',
        description: 'Your order has been confirmed and payment received',
        status: _getStepStatus('pending', currentStatus),
        address: receiverAddress,
        timestamp: confirmedTime,
        hasActualTimestamp: true,
      ),
      DeliveryStep(
        title: 'Package has been picked up',
        description: 'Farmer has prepared your order for delivery',
        status: _getStepStatus('processing', currentStatus),
        address: 'From: ${widget.orderData['sellerName'] ?? 'Unknown Farmer'}',
        timestamp: processingTime,
        hasActualTimestamp: processingTime != null,
      ),
      DeliveryStep(
        title: 'Package Enroute',
        description: 'Your order is on the way to your location',
        status: _getStepStatus('shipped', currentStatus),
        address: receiverAddress,
        timestamp: shippedTime,
        hasActualTimestamp: shippedTime != null,
      ),
      DeliveryStep(
        title: 'Delivered',
        description: 'Order has been successfully delivered',
        status: _getStepStatus('delivered', currentStatus),
        address: receiverAddress,
        timestamp: deliveredTime,
        hasActualTimestamp: deliveredTime != null,
      ),
    ];
  }

  String _getStepStatus(String step, String currentStatus) {
    final statusOrder = ['pending', 'processing', 'shipped', 'delivered', 'completed'];
    final currentIndex = statusOrder.indexOf(currentStatus);
    final stepIndex = statusOrder.indexOf(step);

    if (currentIndex == -1 || stepIndex == -1) return 'pending';
    if (stepIndex < currentIndex) return 'completed';
    if (stepIndex == currentIndex) return 'current';
    return 'pending';
  }

  Timestamp _getStepTimestamp(DateTime orderDate, int hoursToAdd) {
    final estimatedDate = orderDate.add(Duration(hours: hoursToAdd));
    return Timestamp.fromDate(estimatedDate);
  }

  @override
  Widget build(BuildContext context) {
    final deliverySteps = _getDeliverySteps();
    final currentStatus = _getCurrentStatus();
    final receiverAddress = _getReceiverAddress();
    final isDelivered = currentStatus == 'delivered' || currentStatus == 'completed';
    final isReviewed = widget.orderData['reviewed'] == true;

    return Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Delivery Address Section
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_on, color: Color(0xFF0B7F40), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Delivery Address',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  receiverAddress,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),

          // Progress indicator
          Container(
            height: 80,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildProgressIcon(Icons.receipt_outlined, deliverySteps[0].status),
                Expanded(
                  child: _buildProgressLine(deliverySteps[0].status, deliverySteps[1].status),
                ),
                _buildProgressIcon(Icons.inventory_2, deliverySteps[1].status),
                Expanded(
                  child: _buildProgressLine(deliverySteps[1].status, deliverySteps[2].status),
                ),
                _buildProgressIcon(Icons.delivery_dining, deliverySteps[2].status),
                Expanded(
                  child: _buildProgressLine(deliverySteps[2].status, deliverySteps[3].status),
                ),
                _buildProgressIcon(Icons.check_circle_outline, deliverySteps[3].status),
              ],
            ),
          ),
          SizedBox(height: 16),

          // Delivery steps
          Expanded(
            child: ListView.builder(
              itemCount: deliverySteps.length,
              itemBuilder: (context, index) {
                final step = deliverySteps[index];
                return Column(
                  children: [
                    StatusCard(
                      title: step.title,
                      address: step.address,
                      status: step.status,
                      timestamp: step.timestamp,
                      description: step.description,
                      hasActualTimestamp: step.hasActualTimestamp,
                    ),
                    if (index < deliverySteps.length - 1) SizedBox(height: 16),
                  ],
                );
              },
            ),
          ),

          // Action button
          _buildActionButton(currentStatus, isReviewed),
        ],
      ),
    );
  }

  Widget _buildProgressIcon(IconData icon, String status) {
    Color color;
    Widget iconWidget;

    if (status == 'completed') {
      color = Color(0xFF0B7F40);
      iconWidget = Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Color(0xFF0B7F40),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      );
    } else if (status == 'current') {
      color = Color(0xFF0B7F40);
      iconWidget = Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Color(0xFF0B7F40),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Color(0xFF0B7F40), width: 2),
            ),
          ),
        ],
      );
    } else {
      color = Colors.grey[400]!;
      iconWidget = Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.grey[600], size: 20),
      );
    }

    return iconWidget;
  }

  Widget _buildProgressLine(String currentStepStatus, String nextStepStatus) {
    Color color;
    if (currentStepStatus == 'completed') {
      color = Color(0xFF0B7F40);
    } else {
      color = Colors.grey[300]!;
    }

    return Container(
      height: 3,
      color: color,
      margin: EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _buildActionButton(String currentStatus, bool isReviewed) {
    if (currentStatus == 'delivered' || currentStatus == 'completed') {
      if (isReviewed) {
        return Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.green),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 20),
              SizedBox(width: 8),
              Text(
                'Thank you for your feedback!',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.green[800],
                ),
              ),
            ],
          ),
        );
      } else {
        return Column(
          children: [
            ElevatedButton(
              onPressed: () {
                widget.onAcceptPackage();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF0B7F40),
                minimumSize: Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Accept Package & Rate',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(height: 8),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReceiptPage(orderData: widget.orderData),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                minimumSize: Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Color(0xFF0B7F40)),
                ),
              ),
              child: Text(
                'Get Receipt',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF0B7F40),
                ),
              ),
            ),
          ],
        );
      }
    } else if (currentStatus == 'shipped') {
      return ElevatedButton(
        onPressed: () {
          _showDeliveryDetails(context);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Color(0xFF0B7F40),
          minimumSize: Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          'Track Package',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
      );
    } else {
      return Container();
    }
  }

  void _showDeliveryDetails(BuildContext context) {
    final receiverAddress = _getReceiverAddress();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delivery Details',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            color: Color(0xFF042E22),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your order is on the way!',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Delivery to:',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 4),
            Text(
              receiverAddress,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 8),
            if (widget.orderData['estimatedDelivery'] != null)
              Text(
                'Estimated delivery: ${_formatDate((widget.orderData['estimatedDelivery'] as Timestamp).toDate())}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: TextStyle(
                fontFamily: 'Poppins',
                color: Color(0xFF0B7F40),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class DeliveryStep {
  final String title;
  final String description;
  final String status;
  final String address;
  final Timestamp? timestamp;
  final bool hasActualTimestamp;

  DeliveryStep({
    required this.title,
    required this.description,
    required this.status,
    required this.address,
    required this.timestamp,
    required this.hasActualTimestamp,
  });
}

class StatusCard extends StatelessWidget {
  final String title;
  final String address;
  final String status;
  final Timestamp? timestamp;
  final String description;
  final bool hasActualTimestamp;

  const StatusCard({
    required this.title,
    required this.address,
    required this.status,
    required this.timestamp,
    required this.description,
    required this.hasActualTimestamp,
  });

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    Color borderColor;
    Color textColor;

    switch (status) {
      case 'completed':
        backgroundColor = Colors.white;
        borderColor = Color(0xFF0B7F40);
        textColor = Color(0xFF1E293B);
        break;
      case 'current':
        backgroundColor = Color(0xFF9EF84A).withOpacity(0.1);
        borderColor = Color(0xFF9EF84A);
        textColor = Color(0xFF1E293B);
        break;
      default:
        backgroundColor = Colors.white;
        borderColor = Colors.grey[300]!;
        textColor = Colors.grey[600]!;
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _getStatusIconColor(),
              border: Border.all(
                color: _getStatusBorderColor(),
                width: 2,
              ),
            ),
            child: _buildStatusIcon(),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF475569),
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  address,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontStyle: FontStyle.italic,
                  ),
                ),
                SizedBox(height: 6),
                if (timestamp != null && hasActualTimestamp)
                  Text(
                    _formatTimestamp(timestamp!),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (timestamp != null && !hasActualTimestamp)
                  Text(
                    'Expected: ${_formatTimestamp(timestamp!)}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      color: Colors.orange[600],
                      fontWeight: FontWeight.w500,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusIconColor() {
    switch (status) {
      case 'completed':
        return Color(0xFF0B7F40);
      case 'current':
        return Color(0xFF9EF84A);
      default:
        return Colors.transparent;
    }
  }

  Color _getStatusBorderColor() {
    switch (status) {
      case 'completed':
        return Color(0xFF0B7F40);
      case 'current':
        return Color(0xFF9EF84A);
      default:
        return Colors.grey[400]!;
    }
  }

  Widget _buildStatusIcon() {
    switch (status) {
      case 'completed':
        return Icon(Icons.check, color: Colors.white, size: 12);
      case 'current':
        return Icon(Icons.circle, color: Colors.white, size: 8);
      default:
        return SizedBox();
    }
  }

  String _formatTimestamp(Timestamp timestamp) {
    final date = timestamp.toDate();
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today, ${_formatTime(date)}';
    } else if (difference.inDays == 1) {
      return 'Yesterday, ${_formatTime(date)}';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago, ${_formatTime(date)}';
    } else {
      return '${date.day}/${date.month}/${date.year}, ${_formatTime(date)}';
    }
  }

  String _formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class RatingDialog extends StatefulWidget {
  final String orderId;
  final Map<String, dynamic> orderData;

  const RatingDialog({
    Key? key,
    required this.orderId,
    required this.orderData,
  }) : super(key: key);

  @override
  _RatingDialogState createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  int _productRating = 0;
  int _logisticsRating = 0;
  final TextEditingController _productFeedbackController = TextEditingController();
  final TextEditingController _logisticsFeedbackController = TextEditingController();
  bool _isSubmitting = false;

  Future<void> _submitReview() async {
    if (_productRating == 0 || _logisticsRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please provide both product and logistics ratings')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Get order items for product reviews
        final items = widget.orderData['items'] as List<dynamic>? ?? [];

        // Save product reviews for each item
        for (var item in items) {
          final productId = item['productId'];
          if (productId != null) {
            await FirebaseFirestore.instance
                .collection('products')
                .doc(productId)
                .collection('reviews')
                .add({
              'orderId': widget.orderId,
              'userId': user.uid,
              'userName': user.displayName ?? 'Anonymous',
              'rating': _productRating,
              'feedback': _productFeedbackController.text.trim(),
              'createdAt': FieldValue.serverTimestamp(),
              'productName': item['productName'] ?? item['name'],
            });

            // Update product average rating
            await _updateProductRating(productId, _productRating);
          }
        }

        // Update order status to completed and mark as reviewed
        await FirebaseFirestore.instance
            .collection('orders')
            .doc(widget.orderId)
            .update({
          'status': 'completed',
          'reviewed': true,
          'productRating': _productRating,
          'logisticsRating': _logisticsRating,
          'productFeedback': _productFeedbackController.text.trim(),
          'logisticsFeedback': _logisticsFeedbackController.text.trim(),
          'reviewedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'completedAt': FieldValue.serverTimestamp(),
        });

        // Save logistics review to separate collection
        await FirebaseFirestore.instance
            .collection('logistics_reviews')
            .add({
          'orderId': widget.orderId,
          'userId': user.uid,
          'rating': _logisticsRating,
          'feedback': _logisticsFeedbackController.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        Navigator.pop(context);
        _showThankYouDialog(context);
      }
    } catch (e) {
      print('Error submitting review: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error submitting review. Please try again.')),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  Future<void> _updateProductRating(String productId, int newRating) async {
    try {
      final productDoc = await FirebaseFirestore.instance
          .collection('products')
          .doc(productId)
          .get();

      if (productDoc.exists) {
        final productData = productDoc.data()!;
        final currentRating = productData['averageRating'] ?? 0.0;
        final totalRatings = productData['totalRatings'] ?? 0;

        final newAverage = ((currentRating * totalRatings) + newRating) / (totalRatings + 1);

        await FirebaseFirestore.instance
            .collection('products')
            .doc(productId)
            .update({
          'averageRating': newAverage,
          'totalRatings': totalRatings + 1,
        });
      }
    } catch (e) {
      print('Error updating product rating: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.orderData['items'] as List<dynamic>? ?? [];
    final firstItem = items.isNotEmpty ? items[0] : null;

    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Rate Your Experience',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF042E22),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 20),

          // Product Rating Section
          if (firstItem != null) ...[
            Text(
              'Product Quality',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF042E22),
              ),
            ),
            SizedBox(height: 8),
            Text(
              'How was ${firstItem['productName'] ?? firstItem['name']}?',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < _productRating ? Icons.star : Icons.star_border,
                    size: 32,
                    color: Color(0xFF9EF84A),
                  ),
                  onPressed: () {
                    setState(() {
                      _productRating = index + 1;
                    });
                  },
                );
              }),
            ),
            SizedBox(height: 16),
            TextField(
              controller: _productFeedbackController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Tell us about the product quality... (Optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Color(0xFF0B7F40)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Color(0xFF0B7F40)),
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            SizedBox(height: 20),
          ],

          // Logistics Rating Section
          Text(
            'Delivery Experience',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF042E22),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'How was your delivery experience?',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return IconButton(
                icon: Icon(
                  index < _logisticsRating ? Icons.star : Icons.star_border,
                  size: 32,
                  color: Color(0xFF9EF84A),
                ),
                onPressed: () {
                  setState(() {
                    _logisticsRating = index + 1;
                  });
                },
              );
            }),
          ),
          SizedBox(height: 16),
          TextField(
            controller: _logisticsFeedbackController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Tell us about your delivery experience... (Optional)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Color(0xFF0B7F40)),
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
          SizedBox(height: 20),

          // Submit Button
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submitReview,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF0B7F40),
              padding: EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _isSubmitting
                ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : Text(
              'Submit Review',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(height: 10),
        ],
      ),
    );
  }

  void _showThankYouDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                color: Color(0xFF0B7F40),
                size: 60,
              ),
              SizedBox(height: 20),
              Text(
                'Thank You!',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF042E22),
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Your feedback has been submitted successfully.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // Close thank you dialog
                  Navigator.pop(context); // Close tracking page
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF0B7F40),
                  minimumSize: Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Done',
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
      },
    );
  }

  @override
  void dispose() {
    _productFeedbackController.dispose();
    _logisticsFeedbackController.dispose();
    super.dispose();
  }
}