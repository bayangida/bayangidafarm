import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../Consumer/notificationstatus.dart';
import 'deliveryedit.dart';

class DeliveryAddressPage extends StatefulWidget {
  @override
  _DeliveryAddressPageState createState() => _DeliveryAddressPageState();
}

class _DeliveryAddressPageState extends State<DeliveryAddressPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;


  @override
  Widget build(BuildContext context) {
    final userId = _auth.currentUser?.uid;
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
            child: StreamBuilder<QuerySnapshot>(
              stream: userId != null
                  ? _firestore.collection('users').doc(userId).collection('addresses').snapshots()
                  : null,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Text(
                      'No addresses saved yet',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        color: Color(0xFF475569),
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: EdgeInsets.all(16),
                  children: snapshot.data!.docs.map((doc) {
                    final address = doc.data() as Map<String, dynamic>;
                    return AddressCard(
                      addressId: doc.id,
                      address: address['address'] ?? '',
                      city: address['city'] ?? '',
                      state: address['state'] ?? '',
                      zipCode: address['zipCode'] ?? '',
                      country: address['country'] ?? '',
                    );
                  }).toList(),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: BottomNavigationBarComponent(),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80.0),
        child: FloatingActionButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => DeliveryAddressEditPage()),
            );
          },
          backgroundColor: Colors.transparent, // Make the background transparent

          elevation: 0, // Remove shadow
          highlightElevation: 0,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Color(0xFF0B7F40),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.add,
              color: Color(0xFF9EF84A),
              size: 24,
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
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
                'Delivery Address',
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

class AddressCard extends StatelessWidget {
  final String addressId;
  final String address;
  final String city;
  final String state;
  final String zipCode;
  final String country;

  const AddressCard({
    required this.addressId,
    required this.address,
    required this.city,
    required this.state,
    required this.zipCode,
    required this.country,
  });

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
            '$address, $city',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          SizedBox(height: 8),
          Text(
            '$state, $zipCode',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF475569),
            ),
          ),
          SizedBox(height: 8),
          Text(
            country,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF475569),
            ),
          ),
          SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DeliveryAddressEditPage(
                        addressId: addressId,
                        initialAddress: address,
                        initialCity: city,
                        initialState: state,
                        initialZipCode: zipCode,
                        initialCountry: country,
                      ),
                    ),
                  );
                },
                child: Text(
                  'Edit',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: Color(0xFF0B7F40),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Keep HeaderComponent and BottomNavigationBarComponent the same as before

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
