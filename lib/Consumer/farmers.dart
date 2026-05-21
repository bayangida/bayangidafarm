import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'grains.dart';
import 'notificationstatus.dart';

class FarmerPage extends StatelessWidget {
  final String farmerId;

  const FarmerPage({required this.farmerId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF0B3D3A), // Dark green background
      body: Stack(
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 54), // Space for the status bar
                Header(),
                SizedBox(height: 16),
                FarmerInfo(farmerId: farmerId),
                SizedBox(height: 16),
                Expanded(
                  child: FarmerProductsList(farmerId: farmerId),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
              child: BottomNavigationBarComponent(),
            ),
          ),
        ],
      ),
    );
  }
}

class FarmerInfo extends StatelessWidget {
  final String farmerId;

  const FarmerInfo({required this.farmerId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(farmerId).get(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!userSnapshot.hasData) {
          return Center(child: Text('Farmer not found', style: TextStyle(color: Colors.white)));
        }

        final farmer = userSnapshot.data!;
        final firstName = farmer['firstName'] ?? '';
        final lastName = farmer['lastName'] ?? '';
        final photoUrl = farmer['photoUrl'] ?? '';

        // Get the default address from addresses subcollection
        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('users')
              .doc(farmerId)
              .collection('addresses')
              .doc('default')
              .get(),
          builder: (context, addressSnapshot) {
            String locationText = 'Location not set';

            if (addressSnapshot.hasData && addressSnapshot.data!.exists) {
              final address = addressSnapshot.data!.data() as Map<String, dynamic>?;
              final city = address?['city'] ?? '';
              final state = address?['state'] ?? '';

              if (city.isNotEmpty && state.isNotEmpty) {
                locationText = '$city, $state';
              } else if (city.isNotEmpty) {
                locationText = city;
              } else if (state.isNotEmpty) {
                locationText = state;
              }
            }

            return Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundImage: CachedNetworkImageProvider(
                      photoUrl.isNotEmpty ? photoUrl : 'https://via.placeholder.com/60'
                  ),
                ),
                SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$firstName $lastName',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Row(
                      children: [
                        Icon(Icons.location_on, color: Color(0xFF0B7F40), size: 16),
                        SizedBox(width: 4),
                        Text(
                          locationText,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: Colors.white,
                          ),
                        ),


                      ],
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}
class FarmerProductsList extends StatelessWidget {
  final String farmerId;

  const FarmerProductsList({required this.farmerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('produce_listings')
          .where('userId', isEqualTo: farmerId)
          .where('status', isEqualTo: 'approved')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              'No products available',
              style: TextStyle(color: Colors.white),
            ),
          );
        }

        final products = snapshot.data!.docs;

        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.55,
            crossAxisSpacing: 5,
            mainAxisSpacing: 16,
          ),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final listing = snapshot.data!.docs[index];

            final product = products[index];
            return ListingCard(
              productName: product['produceName'] ?? 'Product',
              available: (product['availableQuantity'] as num?)?.toInt() ?? 0,
              farmerName: product['farmerName'] ?? 'Farmer',
              description: product['description'] ?? 'description',
              price: (product['price'] as num?)?.toDouble() ?? 0.0,
              originalPrice: (product['originalPrice'] as num?)?.toDouble() ?? 0.0,
              imageUrl: product['imageUrl'] ?? '',
              tag: product['tag'] ?? '',
              productId: listing.id,
              farmerId: product['userId'],
              size: product['size'] ?? 'item',
              seasonStatus: product['seasonStatus'] ?? 'in season', // NEW: Pass season status



            );
          },
        );
      },
    );
  }
}
class Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              margin: EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                color: Color(0xFFFF0B7F40),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
            ),
            SizedBox(width: 40),
            Text(
              'Farmers produce',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: GestureDetector(
            onTap: (){// Navigate to it from anywhere in your app
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => NotificationsPage()),
              );},
            child: Icon(
              Icons.notifications,
              color: Color(0xFF9EF84A),
              size: 28,
            ),
          ),
        ),
      ],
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
      decoration: BoxDecoration(
        color: Color(0xFF0B3D3A),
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