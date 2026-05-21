import 'package:flutter/material.dart';

import '../Consumer/notificationstatus.dart';



class NotificationPreferencesPage extends StatelessWidget {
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
            child: ListView(
              padding: EdgeInsets.all(16),
              children: [
                NotificationCategory(
                  title: 'Push Notifications',
                  options: [
                    NotificationOption(label: 'Order Updates', value: true),
                    NotificationOption(label: 'Promotions', value: false),
                    NotificationOption(label: 'Delivery Status', value: false),
                  ],
                ),
                NotificationCategory(
                  title: 'Email Notifications',
                  options: [
                    NotificationOption(label: 'Order Updates', value: true),
                    NotificationOption(label: 'Promotions', value: false),
                    NotificationOption(label: 'Newsletter', value: false),
                  ],
                ),
                NotificationCategory(
                  title: 'SMS Notifications',
                  options: [
                    NotificationOption(label: 'Order Updates', value: true),
                    NotificationOption(label: 'Promotions', value: false),
                    NotificationOption(label: 'Delivery Status', value: false),
                  ],
                ),
                SizedBox(height: 32),
                SaveChangesButton(),
                SizedBox(height: 8), // Minimal padding between button and bottom bar
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: BottomNavigationBarComponent(),
          ),
        ],
      ),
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
                'Notification',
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

class NotificationCategory extends StatelessWidget {
  final String title;
  final List<NotificationOption> options;

  const NotificationCategory({required this.title, required this.options});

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
            children: options.map((option) => NotificationToggle(option: option)).toList(),
          ),
        ],
      ),
    );
  }
}

class NotificationOption {
  final String label;
  final bool value;

  NotificationOption({required this.label, required this.value});
}

class NotificationToggle extends StatelessWidget {
  final NotificationOption option;

  const NotificationToggle({required this.option});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            option.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF1E293B),
            ),
          ),
          Switch(
            value: option.value,
            onChanged: (bool newValue) {
              // Handle switch toggle
            },
            activeColor: Color(0xFF0B7F40), // Correct active color
            inactiveThumbColor: Colors.grey,
            inactiveTrackColor: Color(0xFFE2E8F0),
          ),
        ],
      ),
    );
  }
}

class SaveChangesButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () {
            // Handle save changes button press
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF0B7F40),
            padding: EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            'Save Changes',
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
