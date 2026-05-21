import 'package:bayangida/login/login.dart';
import 'package:bayangida/profile/payment.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../providers/user_provider.dart';
import 'about.dart';
import 'deliveryaddress.dart';
import 'editdetails.dart';
import 'history.dart';
import 'language.dart';
import 'notification.dart';

class ProfilePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final userName = userProvider.displayName ?? 'User';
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
          HeaderComponent(
            responsiveHeight: responsiveHeight,
            responsiveWidth: responsiveWidth,
            responsiveFont: responsiveFont,
          ),
          Expanded(
            child: Stack(
              children: [
                ListView(
                  children: [
                    ProfileListItem(
                      title: 'Personal Details',
                      icon: Icons.person_outline,
                      destinationPage: personaledit(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'Delivery Address',
                      icon: Icons.location_on_outlined,
                      destinationPage: DeliveryAddressPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'Notification preferences',
                      icon: Icons.notifications_none,
                      destinationPage: NotificationPreferencesPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'Language',
                      icon: Icons.language,
                      destinationPage: LanguageSelectionPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'Order history',
                      icon: Icons.history,
                      destinationPage: HistoryPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'About Bayangida',
                      icon: Icons.info_outline,
                      destinationPage: AboutPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),
                    ProfileListItem(
                      title: 'Privacy',
                      icon: Icons.payment,
                      destinationPage: ReceiptPage(),
                      responsiveHeight: responsiveHeight,
                      responsiveWidth: responsiveWidth,
                      responsiveFont: responsiveFont,
                    ),

                    // Account Deletion Section
                    SizedBox(height: responsiveHeight(20)),
                    _buildAccountDeletionSection(
                      context,
                      responsiveHeight,
                      responsiveWidth,
                      responsiveFont,
                    ),

                    // Add extra padding at the bottom to prevent content from being hidden
                    SizedBox(height: responsiveHeight(100)),
                  ],
                ),

                // Position the floating buttons above the content but below the bottom bar
                Positioned(
                  bottom: responsiveHeight(90),
                  left: responsiveWidth(16),
                  right: responsiveWidth(16),
                  child: FloatingButtons(
                    responsiveHeight: responsiveHeight,
                    responsiveWidth: responsiveWidth,
                    responsiveFont: responsiveFont,
                  ),
                ),
                Positioned(
                  left: responsiveWidth(20),
                  bottom: responsiveHeight(20),
                  right: responsiveWidth(20),
                  child: Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: BottomNavigationBarComponent(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

    );
  }

  Widget _buildAccountDeletionSection(
      BuildContext context,
      Function(double) responsiveHeight,
      Function(double) responsiveWidth,
      Function(double) responsiveFont,
      ) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: responsiveWidth(16)),
      padding: EdgeInsets.all(responsiveWidth(4)),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.05),
        borderRadius: BorderRadius.circular(responsiveWidth(12)),
        border: Border.all(color: Colors.red.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Permanently delete your account',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: responsiveFont(12),
              color: Colors.red.withOpacity(0.7),
            ),
          ),
          SizedBox(height: responsiveHeight(5)),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(responsiveWidth(8)),
            ),
            child: TextButton(
              onPressed: () => _showDeleteAccountDialog(
                context,
                responsiveHeight,
                responsiveWidth,
                responsiveFont,
              ),
              child: Text(
                'Delete Account',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: responsiveFont(14),
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteAccountDialog(
      BuildContext context,
      Function(double) responsiveHeight,
      Function(double) responsiveWidth,
      Function(double) responsiveFont,
      ) async {
    await showDialog(
      context: context,
      builder: (context) => DeleteAccountDialog(
        responsiveHeight: responsiveHeight,
        responsiveWidth: responsiveWidth,
        responsiveFont: responsiveFont,
      ),
    );
  }
}

class DeleteAccountDialog extends StatefulWidget {
  final Function(double) responsiveHeight;
  final Function(double) responsiveWidth;
  final Function(double) responsiveFont;

  const DeleteAccountDialog({
    Key? key,
    required this.responsiveHeight,
    required this.responsiveWidth,
    required this.responsiveFont,
  }) : super(key: key);

  @override
  _DeleteAccountDialogState createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final TextEditingController _confirmationController = TextEditingController();
  bool _isDeleting = false;
  bool _termsAccepted = false;

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(widget.responsiveWidth(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
                SizedBox(width: widget.responsiveWidth(8)),
                Text(
                  'Delete Account',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: widget.responsiveFont(18),
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),

            SizedBox(height: widget.responsiveHeight(16)),

            // Warning message
            Text(
              'This action cannot be undone. All your data will be permanently deleted:',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: widget.responsiveFont(14),
                color: Colors.grey[700],
              ),
            ),

            SizedBox(height: widget.responsiveHeight(12)),

            // Warning items
            _buildWarningItem('Personal information & profile'),
            _buildWarningItem('Order history & data'),
            _buildWarningItem('Notification preferences'),
            _buildWarningItem('All app data and settings'),

            SizedBox(height: widget.responsiveHeight(16)),

            // Confirmation input
            TextField(
              controller: _confirmationController,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Type "DELETE" to confirm',
                hintText: 'DELETE',
              ),
              textCapitalization: TextCapitalization.characters,
              onChanged: (value) => setState(() {}),
            ),

            SizedBox(height: widget.responsiveHeight(12)),

            // Terms checkbox
            Row(
              children: [
                Checkbox(
                  value: _termsAccepted,
                  onChanged: (value) => setState(() => _termsAccepted = value ?? false),
                ),
                Expanded(
                  child: Text(
                    'I understand this action is permanent and cannot be undone',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: widget.responsiveFont(12),
                    ),
                  ),
                ),
              ],
            ),

            SizedBox(height: widget.responsiveHeight(16)),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _isDeleting ? null : () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: TextStyle(fontSize: widget.responsiveFont(14)),
                    ),
                  ),
                ),
                SizedBox(width: widget.responsiveWidth(8)),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canDelete() && !_isDeleting ? () => _deleteAccount(context) : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      disabledBackgroundColor: Colors.red.withOpacity(0.5),
                    ),
                    child: _isDeleting
                        ? SizedBox(
                      width: widget.responsiveWidth(20),
                      height: widget.responsiveWidth(20),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                        : Text(
                      'Delete Account',
                      style: TextStyle(
                        fontSize: widget.responsiveFont(14),
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningItem(String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: widget.responsiveHeight(4)),
      child: Row(
        children: [
          Icon(Icons.remove, size: 16, color: Colors.red),
          SizedBox(width: widget.responsiveWidth(8)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: widget.responsiveFont(12),
                color: Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _canDelete() {
    return _confirmationController.text.trim().toUpperCase() == 'DELETE' &&
        _termsAccepted;
  }

  Future<void> _deleteAccount(BuildContext context) async {
    setState(() => _isDeleting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No user logged in');
      }

      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Delete user data from Firestore
      await _deleteUserData(user.uid);

      // Delete the user account from Firebase Auth
      await user.delete();

      // Clear local state
      await userProvider.logout();

      if (mounted) {
        // Navigate to login screen and clear stack
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => UserLoginPage()),
              (route) => false,
        );

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Account deleted successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);

        // Handle specific errors
        String errorMessage = _getErrorMessage(e);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getErrorMessage(dynamic e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'requires-recent-login':
          return 'Please re-authenticate before deleting your account for security reasons.';
        case 'network-request-failed':
          return 'Network error. Please check your internet connection.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        default:
          return 'Account deletion failed: ${e.message}';
      }
    }
    return 'Account deletion failed: ${e.toString()}';
  }

  Future<void> _deleteUserData(String userId) async {
    final firestore = FirebaseFirestore.instance;
    final userRef = firestore.collection('users').doc(userId);

    try {
      // Delete subcollections first
      await _deleteSubcollection(userRef, 'stats');
      await _deleteSubcollection(userRef, 'addresses');
      await _deleteSubcollection(userRef, 'preferences');

      // Then delete the main user document
      await userRef.delete();

      print('User data deleted successfully for UID: $userId');
    } catch (e) {
      print('Error deleting user data: $e');
      // Re-throw to handle in the main catch block
      rethrow;
    }
  }

  Future<void> _deleteSubcollection(DocumentReference userRef, String collectionName) async {
    try {
      final collectionRef = userRef.collection(collectionName);
      final snapshot = await collectionRef.get();

      if (snapshot.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        print('Deleted $collectionName subcollection for user');
      }
    } catch (e) {
      print('Error deleting $collectionName subcollection: $e');
      // Continue with deletion even if subcollection deletion fails
    }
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
                'Profile',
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
                    MaterialPageRoute(builder: (context) => NotificationPreferencesPage()),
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

class ProfileListItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget destinationPage;
  final Function(double) responsiveHeight;
  final Function(double) responsiveWidth;
  final Function(double) responsiveFont;

  const ProfileListItem({
    required this.title,
    required this.icon,
    required this.destinationPage,
    required this.responsiveHeight,
    required this.responsiveWidth,
    required this.responsiveFont,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => destinationPage),
        );
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: responsiveWidth(16),
          vertical: responsiveHeight(12),
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Color(0xFFE2E8F0),
              width: 1,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: Color(0xFF1E293B),
              size: responsiveFont(24),
            ),
            SizedBox(width: responsiveWidth(12)),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: responsiveFont(16),
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: Color(0xFF1E293B),
              size: responsiveFont(16),
            ),
          ],
        ),
      ),
    );
  }
}

class FloatingButtons extends StatelessWidget {
  final Function(double) responsiveHeight;
  final Function(double) responsiveWidth;
  final Function(double) responsiveFont;

  const FloatingButtons({
    Key? key,
    required this.responsiveHeight,
    required this.responsiveWidth,
    required this.responsiveFont,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildLogoutButton(context),
          _buildMessageButton(),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Color(0xFF0B7F40),
        borderRadius: BorderRadius.circular(responsiveWidth(20)),
      ),
      child: Consumer<UserProvider>(
        builder: (context, userProvider, _) {
          return TextButton.icon(
            onPressed: userProvider.isLoading
                ? null
                : () => _showLogoutConfirmation(context, userProvider),
            icon: Icon(
              Icons.logout,
              color: Color(0xFF9EF84A),
              size: responsiveFont(20),
            ),
            label: Text(
              'Log out',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: responsiveFont(14),
                fontWeight: FontWeight.w500,
                color: Color(0xFF9EF84A),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMessageButton() {
    return Container(
      width: responsiveWidth(56),
      height: responsiveHeight(56),
      decoration: BoxDecoration(
        color: Color(0xFF0B7F40),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        onPressed: () {
          // Handle message button press
        },
        icon: Icon(
          Icons.message,
          color: Color(0xFF9EF84A),
          size: responsiveFont(24),
        ),
      ),
    );
  }

  Future<void> _showLogoutConfirmation(
      BuildContext context, UserProvider userProvider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Confirm Logout',
          style: TextStyle(fontSize: responsiveFont(18)),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: TextStyle(fontSize: responsiveFont(16)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(fontSize: responsiveFont(16)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Logout',
              style: TextStyle(
                color: Colors.red,
                fontSize: responsiveFont(16),
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _performLogout(context, userProvider);
    }
  }

  Future<void> _performLogout(
      BuildContext context, UserProvider userProvider) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: CircularProgressIndicator(),
        ),
      );

      await userProvider.logout();

      // Close loading indicator
      Navigator.pop(context);

      // Navigate to login screen and clear stack
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => UserLoginPage()),
            (route) => false,
      );
    } catch (e) {
      // Close loading indicator
      Navigator.pop(context);

      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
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