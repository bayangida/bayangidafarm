import 'package:bayangida/Consumer/notificationstatus.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import '../providers/user_provider.dart';

class personaledit extends StatefulWidget {
  @override
  _PersonaleditState createState() => _PersonaleditState();
}

class _PersonaleditState extends State<personaledit> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  File? _profileImage;
  bool _isLoading = false;
  String? _profileImageUrl;
  final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    _nameController = TextEditingController(text: userProvider.displayName ?? 'User');
    _emailController = TextEditingController(text: user?.email ?? 'No email');
    _phoneController = TextEditingController(text: userProvider.phoneNumber ?? '');
    _profileImageUrl = userProvider.profilePictureUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  Future<String?> _uploadImageToSupabase(File imageFile) async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return null;

      final fileExtension = imageFile.path.split('.').last;
      final fileName = 'profile_$userId.$fileExtension';
      final filePath = 'profile_pictures/$fileName';

      // Upload the file
      await _supabase.storage
          .from('userprofileimages')
          .upload(filePath, imageFile);

      // Get the public URL
      final imageUrl = _supabase.storage
          .from('userprofileimages')
          .getPublicUrl(filePath);

      return imageUrl;
    } catch (e) {
      print('Error uploading image to Supabase: $e');
      return null;
    }
  }

  Future<void> _updateProfile() async {
    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final userId = user?.uid;

      if (userId == null) return;

      String? newImageUrl;
      if (_profileImage != null) {
        newImageUrl = await _uploadImageToSupabase(_profileImage!);
      }

      // Update name in Firebase Auth
      if (_nameController.text.trim() != user?.displayName) {
        await user?.updateDisplayName(_nameController.text.trim());
      }

      // Update profile in Firestore
      final updateData = {
        'firstName': _nameController.text.trim(),
        if (_phoneController.text.trim().isNotEmpty)
          'phone': _phoneController.text.trim(),
        if (newImageUrl != null) 'photoUrl': newImageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update(updateData);

      // Update provider
      userProvider.displayName = _nameController.text.trim();
      if (_phoneController.text.trim().isNotEmpty) {
        userProvider.phoneNumber = _phoneController.text.trim();
      }
      if (newImageUrl != null) {
        userProvider.profilePictureUrl = newImageUrl;
      }
      userProvider.notifyListeners();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile updated successfully')),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating profile: ${e.toString()}')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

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
              children: [
                SizedBox(height: 20),
                GestureDetector(
                  onTap: _pickImage,
                  child: ProfilePicture(
                    imageUrl: _profileImage != null ? null : _profileImageUrl,
                    localImage: _profileImage,
                  ),
                ),
                SizedBox(height: 20),
                _ProfileInputField(
                  label: 'Name',
                  controller: _nameController,
                ),
                SizedBox(height: 16),
                _ProfileInputField(
                  label: 'Email',
                  controller: _emailController,
                  readOnly: true,
                ),
                SizedBox(height: 16),
                _PhoneInputField(
                  label: 'Phone Number',
                  controller: _phoneController,
                ),
                SizedBox(height: 32),
              ],
            ),
          ),
          _SaveChangesButton(
            onPressed: _isLoading ? null : _updateProfile,
            isLoading: _isLoading,
          ),
          SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: BottomNavigationBarComponent(),
          ),
        ],
      ),
    );
  }
}

class _ProfileInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool readOnly;

  const _ProfileInputField({
    required this.label,
    required this.controller,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF1E293B),
            ),
          ),
          SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Color(0xFFE2E8F0),
                width: 1.5,
              ),
            ),
            child: TextField(
              controller: controller,
              readOnly: readOnly,
              decoration: InputDecoration(
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: InputBorder.none,
              ),
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _PhoneInputField({
    required this.label,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF1E293B),
            ),
          ),
          SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '+234',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: InputBorder.none,
                      hintText: '8012345678',
                      hintStyle: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF1E293B),
                    ),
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

class _SaveChangesButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isLoading;

  const _SaveChangesButton({
    required this.onPressed,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF0B7F40),
            padding: EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: isLoading
              ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          )
              : Text(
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
                'Edit Details',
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

class ProfilePicture extends StatelessWidget {
  final String? imageUrl;
  final File? localImage;

  const ProfilePicture({this.imageUrl, this.localImage});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundImage: localImage != null
                ? FileImage(localImage!) as ImageProvider
                : (imageUrl != null
                ? NetworkImage(imageUrl!)
                : AssetImage('assets/default_profile.png') as ImageProvider),
            child: (localImage == null && imageUrl == null)
                ? Icon(Icons.person, size: 50, color: Colors.white)
                : null,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Color(0xFF9EF84A),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.edit,
                color: Color(0xFF0B7F40),
                size: 22,
              ),
            ),
          ),
        ],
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