import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../Consumer/Track.dart';
import '../Consumer/notificationstatus.dart';
import '../Consumer/home.dart';

class ReceiptPage extends StatelessWidget {
  final Map<String, dynamic> orderData;

  const ReceiptPage({Key? key, required this.orderData}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    // Responsive scaling factors
    final scaleFactorWidth = screenWidth / 375;
    final scaleFactorHeight = screenHeight / 812;

    // Function to get responsive width
    double responsiveWidth(double size) => size * scaleFactorWidth;

    // Function to get responsive height
    double responsiveHeight(double size) => size * scaleFactorHeight;

    // Function to get responsive font size
    double responsiveFont(double size) => size * scaleFactorWidth;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Space for the status bar
          HeaderComponent(
            responsiveHeight: responsiveHeight,
            responsiveWidth: responsiveWidth,
            responsiveFont: responsiveFont,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Color(0xFF9EF84A),
                          child: Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Payment Receipt!',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          'Order #${orderData['orderNumber'] ?? orderData['orderId']?.substring(0, 8) ?? 'Unknown'}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24),
                  ReceiptSection(
                    title: 'Payment Details',
                    details: _getPaymentDetails(),
                  ),
                  SizedBox(height: 16),
                  ReceiptSection(
                    title: 'Product Details',
                    details: _getProductDetails(),
                  ),
                  SizedBox(height: 16),
                  ReceiptSection(
                    title: 'Order Summary',
                    details: _getOrderSummary(),
                  ),
                ],
              ),
            ),
          ),
          GetPdfButton(orderData: orderData),
          SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: BottomNavigationBarComponent(),
          ),
        ],
      ),
    );
  }

  List<ReceiptDetail> _getPaymentDetails() {
    final user = FirebaseAuth.instance.currentUser;
    final createdAt = orderData['createdAt'] as Timestamp?;
    final paymentDate = createdAt != null
        ? DateFormat('dd-MM-yyyy, HH:mm:ss').format(createdAt.toDate())
        : 'Not available';

    return [
      ReceiptDetail(label: 'Customer Name', value: user?.displayName ?? 'Customer'),
      ReceiptDetail(label: 'Ref Number', value: orderData['orderId']?.substring(0, 12) ?? 'N/A'),
      ReceiptDetail(label: 'Payment Status', value: 'Success', isSuccess: true),
      ReceiptDetail(label: 'Payment Time', value: paymentDate),
      ReceiptDetail(label: 'Total Payment', value: _formatPrice(orderData['totalAmount'] ?? 0.0)),
    ];
  }

  List<ReceiptDetail> _getProductDetails() {
    final items = orderData['items'] as List<dynamic>? ?? [];
    final details = <ReceiptDetail>[];

    if (items.isNotEmpty) {
      for (var item in items.take(3)) { // Show first 3 items
        details.add(ReceiptDetail(
          label: item['productName'] ?? item['name'] ?? 'Product',
          value: '${item['quantity']} ${item['unit'] ?? 'unit'} • ${_formatPrice((item['price'] ?? 0).toDouble())}',
        ));
      }

      if (items.length > 3) {
        details.add(ReceiptDetail(
          label: 'Additional Items',
          value: '+ ${items.length - 3} more items',
        ));
      }
    } else {
      details.add(ReceiptDetail(label: 'Products', value: 'No items found'));
    }

    return details;
  }

  List<ReceiptDetail> _getOrderSummary() {
    final itemsTotal = orderData['itemsTotal'] ?? 0.0;
    final deliveryFee = orderData['deliveryFee'] ?? 0.0;
    final tax = orderData['tax'] ?? 0.0;
    final totalAmount = orderData['totalAmount'] ?? 0.0;

    return [
      ReceiptDetail(label: 'Subtotal', value: _formatPrice(itemsTotal)),
      ReceiptDetail(label: 'Delivery Fee', value: _formatPrice(deliveryFee)),
      if (tax > 0) ReceiptDetail(label: 'Tax', value: _formatPrice(tax)),
      ReceiptDetail(
        label: 'Total Amount',
        value: _formatPrice(totalAmount),
        isTotal: true,
      ),
    ];
  }

  String _formatPrice(double price) {
    return '₦${price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},'
    )}';
  }
}

class HeaderComponent extends StatelessWidget {
  final Function(double) responsiveHeight;
  final Function(double) responsiveWidth;
  final Function(double) responsiveFont;

  const HeaderComponent({
    Key? key,
    required this.responsiveHeight,
    required this.responsiveWidth,
    required this.responsiveFont,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Color(0xFF042E22),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Back button aligned to the left
          Padding(
            padding: EdgeInsets.only(
              top: responsiveHeight(60.0),
              bottom: responsiveHeight(28),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: EdgeInsets.all(responsiveWidth(8.0)),
                decoration: BoxDecoration(
                  color: Color(0xFFFF0B7F40),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: Color(0xFF9EF84A),
                    size: responsiveFont(24),
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),

          // Centered title
          Padding(
            padding: EdgeInsets.only(
              top: responsiveHeight(60.0),
              bottom: responsiveHeight(28),
            ),
            child: Center(
              child: Text(
                'Payment Receipt',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: responsiveFont(20),
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          // Notification icon aligned to the right
          Padding(
            padding: EdgeInsets.only(
                top: responsiveHeight(60.0),
                bottom: responsiveHeight(28),
                right: 9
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
                  size: responsiveFont(28),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReceiptSection extends StatelessWidget {
  final String title;
  final List<ReceiptDetail> details;

  const ReceiptSection({required this.title, required this.details});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            spreadRadius: 2,
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          SizedBox(height: 8),
          Column(
            children: details.map((detail) => ReceiptDetailRow(detail: detail)).toList(),
          ),
        ],
      ),
    );
  }
}

class ReceiptDetail {
  final String label;
  final String value;
  final bool isSuccess;
  final bool isTotal;

  ReceiptDetail({
    required this.label,
    required this.value,
    this.isSuccess = false,
    this.isTotal = false,
  });
}

class ReceiptDetailRow extends StatelessWidget {
  final ReceiptDetail detail;

  const ReceiptDetailRow({required this.detail});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            detail.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: detail.isTotal ? 16 : 14,
              fontWeight: detail.isTotal ? FontWeight.bold : FontWeight.w400,
              color: detail.isTotal ? Color(0xFF0B7F40) : Color(0xFF1E293B),
            ),
          ),
          Row(
            children: [
              if (detail.isSuccess)
                Icon(
                  Icons.check_circle,
                  color: Color(0xFF9EF84A),
                  size: 16,
                ),
              SizedBox(width: 4),
              Text(
                detail.value,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: detail.isTotal ? 16 : 14,
                  fontWeight: detail.isTotal ? FontWeight.bold : FontWeight.w400,
                  color: detail.isTotal ? Color(0xFF0B7F40) : Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class GetPdfButton extends StatelessWidget {
  final Map<String, dynamic> orderData;

  const GetPdfButton({Key? key, required this.orderData}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () {
            // Handle get PDF receipt button press
            _generatePdfReceipt(context);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF0B7F40),
            padding: EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            'Get PDF Receipt',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  void _generatePdfReceipt(BuildContext context) {
    // TODO: Implement PDF generation logic
    // You can use packages like pdf, printing, etc.

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('PDF receipt generation feature coming soon!'),
        backgroundColor: Color(0xFF0B7F40),
      ),
    );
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
      width: MediaQuery.of(context).size.width * 0.8, // 70% of screen width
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