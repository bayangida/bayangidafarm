import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:google_sign_in/google_sign_in.dart';
// Add Sign in with Apple package
import 'package:sign_in_with_apple/sign_in_with_apple.dart' as apple;

import '../Consumer/home.dart';
import '../providers/user_provider.dart';
import 'userverify.dart';

class RegisterPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Static header section
          Container(
            child: Column(
              children: [
                SizedBox(height: 16),
                // Back button
                Container(
                  width: double.infinity,
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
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
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.arrow_back,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Register title
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 20.0),
                  alignment: Alignment.center,
                  child: Text(
                    'Register',
                    style: TextStyle(
                      fontFamily: 'Cabinet Grotesk Variable',
                      fontWeight: FontWeight.w800,
                      fontSize: 36,
                      color: Color(0xFF0B7F40),
                      height: 46 / 36,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),

          // Scrollable form section
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                width: MediaQuery.of(context).size.width,
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: UserFormComponent(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class UserFormComponent extends StatefulWidget {
  @override
  _UserFormComponentState createState() => _UserFormComponentState();
}

class _UserFormComponentState extends State<UserFormComponent> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  String? _verificationId;
  int? _resendToken;
  double _passwordStrength = 0.0;
  String _passwordStrengthText = '';
  Color _passwordStrengthColor = Colors.grey;

  // Function to get responsive width
  double responsiveWidth(double size, BuildContext context) {
    return size * (MediaQuery.of(context).size.width / 375);
  }

  // Function to get responsive height
  double responsiveHeight(double size, BuildContext context) {
    return size * (MediaQuery.of(context).size.height / 812);
  }

  // Function to get responsive font size
  double responsiveFont(double size, BuildContext context) {
    return size * (MediaQuery.of(context).size.width / 375);
  }

  // Add this method to calculate password strength
  void _checkPasswordStrength(String password) {
    // Reset strength
    double strength = 0.0;
    String text = '';
    Color color = Colors.grey;

    if (password.isEmpty) {
      setState(() {
        _passwordStrength = 0.0;
        _passwordStrengthText = '';
        _passwordStrengthColor = Colors.grey;
      });
      return;
    }

    // Check for length
    if (password.length >= 8) strength += 0.2;

    // Check for uppercase letters
    if (password.contains(RegExp(r'[A-Z]'))) strength += 0.2;

    // Check for lowercase letters
    if (password.contains(RegExp(r'[a-z]'))) strength += 0.2;

    // Check for numbers
    if (password.contains(RegExp(r'[0-9]'))) strength += 0.2;

    // Check for special characters
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength += 0.2;

    // Set strength text and color
    if (strength < 0.4) {
      text = 'Weak';
      color = Colors.red;
    } else if (strength < 0.8) {
      text = 'Medium';
      color = Colors.orange;
    } else {
      text = 'Strong';
      color = Colors.green;
    }

    setState(() {
      _passwordStrength = strength;
      _passwordStrengthText = text;
      _passwordStrengthColor = color;
    });
  }

  // Update the password validator
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter password';
    }

    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }

    if (!value.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter';
    }

    if (!value.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter';
    }

    if (!value.contains(RegExp(r'[0-9]'))) {
      return 'Password must contain at least one number';
    }

    if (!value.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
      return 'Password must contain at least one special character';
    }

    return null;
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: '+234${_phoneController.text.trim()}',
        verificationCompleted: (PhoneAuthCredential credential) async {
          // Auto-verification on Android devices
          await _verifyPhoneNumber(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Verification failed: ${e.message}')),
          );
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _isLoading = false;
          });
          // Navigate to OTP verification screen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  UserVerifyOTPPage(
                    verificationId: verificationId,
                    phoneNumber: _phoneController.text.trim(),
                    firstName: _firstNameController.text.trim(),
                    lastName: _lastNameController.text.trim(),
                    password: _passwordController.text.trim(),
                    email: _emailController.text.trim(),
                  ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
        timeout: Duration(seconds: 60),
        forceResendingToken: _resendToken,
      );
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  Future<void> _verifyPhoneNumber(PhoneAuthCredential credential) async {
    try {
      UserCredential userCredential = await _auth.signInWithCredential(credential);
      await _completeUserRegistration(userCredential.user!);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification failed: ${e.toString()}')),
      );
    }
  }

  // ONLY THE GOOGLE AND APPLE SIGN-IN METHODS FROM register.dart
// Replace the existing methods in your register.dart with these:

// Google Sign-In method (updated)
  Future<void> _handleGoogleSignIn(BuildContext context) async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user == null) return;

      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Check if user exists in Firestore
      final userDoc = await _firestore.collection('users').doc(user.uid).get();

      if (!userDoc.exists) {
        // Create user document with all required fields
        final userData = {
          'uid': user.uid,
          'email': user.email ?? '',
          'firstName': googleUser.displayName?.split(' ').first ?? '',
          'lastName': googleUser.displayName?.split(' ').last ?? '',
          'phone': user.phoneNumber ?? '',
          'userType': 'user',
          'createdAt': FieldValue.serverTimestamp(),
          'verified': true,
          'photoUrl': user.photoURL ?? '',
        };

        // Create user document and initialize other collections using batch
        final batch = _firestore.batch();
        final userRef = _firestore.collection('users').doc(user.uid);

        batch.set(userRef, userData);

        // Initialize user-specific data
        final userStatsRef = userRef.collection('stats').doc('current');
        batch.set(userStatsRef, {
          'total_orders': 0,
          'completed_orders': 0,
          'cancelled_orders': 0,
          'pending_orders': 0,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        // Initialize empty addresses collection
        final addressesRef = userRef.collection('addresses').doc('default');
        batch.set(addressesRef, {
          'address': '',
          'city': '',
          'state': '',
          'zipCode': '',
          'country': '',
          'isDefault': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Initialize notification preferences
        final notificationPrefsRef = userRef.collection('preferences').doc('notifications');
        batch.set(notificationPrefsRef, {
          'push': {
            'order_updates': true,
            'promotions': false,
            'delivery_status': true,
          },
          'email': {
            'order_updates': true,
            'promotions': false,
            'newsletter': false,
          },
          'sms': {
            'order_updates': true,
            'promotions': false,
            'delivery_status': true,
          },
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        await batch.commit();
      } else {
        // User exists - update missing data
        Map<String, dynamic> updates = {};
        final data = userDoc.data();

        if ((data?['email'] == null || data?['email'] == '') && user.email != null) {
          updates['email'] = user.email!;
        }

        if ((data?['firstName'] == null || data?['firstName'] == '') && googleUser.displayName != null) {
          updates['firstName'] = googleUser.displayName!.split(' ').first;
        }

        if ((data?['lastName'] == null || data?['lastName'] == '') && googleUser.displayName != null) {
          final nameParts = googleUser.displayName!.split(' ');
          updates['lastName'] = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
        }

        if (data?['photoUrl'] == null || data?['photoUrl'] == '') {
          updates['photoUrl'] = user.photoURL ?? '';
        }

        // Ensure userType is always 'user'
        if (data?['userType'] == null || data?['userType'] != 'user') {
          updates['userType'] = 'user';
        }

        if (updates.isNotEmpty) {
          await _firestore.collection('users').doc(user.uid).update(updates);
        }
      }

      // Update user provider with the new user data
      await userProvider.fetchUserDetails();

      // Navigate to user dashboard and clear back stack
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => MarketPage()),
            (Route<dynamic> route) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to sign in with Google: ${e.toString()}')),
      );
    }
  }

// Apple Sign-In method (updated)
  Future<void> _handleAppleSignIn(BuildContext context) async {
    try {
      // Trigger the Apple Sign-In flow
      final appleCredential = await apple.SignInWithApple.getAppleIDCredential(
        scopes: [
          apple.AppleIDAuthorizationScopes.email,
          apple.AppleIDAuthorizationScopes.fullName,
        ],
      );

      // Create an OAuth credential for Firebase
      final oauthCredential = OAuthProvider("apple.com").credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
      );

      // Sign in to Firebase with the Apple credential
      UserCredential userCredential = await _auth.signInWithCredential(oauthCredential);
      final user = userCredential.user;
      if (user == null) return;

      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Check if user exists in Firestore
      final userDoc = await _firestore.collection('users').doc(user.uid).get();

      if (!userDoc.exists) {
        // Handle Apple user data (name is only available on first sign-in)
        String firstName = appleCredential.givenName ?? '';
        String lastName = appleCredential.familyName ?? '';

        // If name is null (on subsequent logins), check Firebase User
        if ((firstName.isEmpty || lastName.isEmpty) && user.displayName != null) {
          var nameParts = user.displayName!.split(' ');
          firstName = firstName.isEmpty ? nameParts.first : firstName;
          lastName = lastName.isEmpty && nameParts.length > 1
              ? nameParts.sublist(1).join(' ')
              : lastName;
        }

        // Create user document with Apple user data
        final userData = {
          'uid': user.uid,
          'email': user.email ?? '',
          'firstName': firstName,
          'lastName': lastName,
          'phone': user.phoneNumber ?? '',
          'userType': 'user',
          'createdAt': FieldValue.serverTimestamp(),
          'verified': true,
          'photoUrl': '',
        };

        // Create user document and initialize other collections using batch
        final batch = _firestore.batch();
        final userRef = _firestore.collection('users').doc(user.uid);

        batch.set(userRef, userData);

        // Initialize user-specific data
        final userStatsRef = userRef.collection('stats').doc('current');
        batch.set(userStatsRef, {
          'total_orders': 0,
          'completed_orders': 0,
          'cancelled_orders': 0,
          'pending_orders': 0,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        // Initialize empty addresses collection
        final addressesRef = userRef.collection('addresses').doc('default');
        batch.set(addressesRef, {
          'address': '',
          'city': '',
          'state': '',
          'zipCode': '',
          'country': '',
          'isDefault': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Initialize notification preferences
        final notificationPrefsRef = userRef.collection('preferences').doc('notifications');
        batch.set(notificationPrefsRef, {
          'push': {
            'order_updates': true,
            'promotions': false,
            'delivery_status': true,
          },
          'email': {
            'order_updates': true,
            'promotions': false,
            'newsletter': false,
          },
          'sms': {
            'order_updates': true,
            'promotions': false,
            'delivery_status': true,
          },
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        await batch.commit();
      } else {
        // User exists - update missing data
        Map<String, dynamic> updates = {};
        final data = userDoc.data();

        if ((data?['email'] == null || data?['email'] == '') && user.email != null) {
          updates['email'] = user.email!;
        }

        if (data?['firstName'] == null || data?['firstName'] == '') {
          if (appleCredential.givenName != null) {
            updates['firstName'] = appleCredential.givenName!;
          } else if (user.displayName != null) {
            updates['firstName'] = user.displayName!.split(' ').first;
          }
        }

        if (data?['lastName'] == null || data?['lastName'] == '') {
          if (appleCredential.familyName != null) {
            updates['lastName'] = appleCredential.familyName!;
          } else if (user.displayName != null) {
            final nameParts = user.displayName!.split(' ');
            updates['lastName'] = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
          }
        }

        // Ensure userType is always 'user'
        if (data?['userType'] == null || data?['userType'] != 'user') {
          updates['userType'] = 'user';
        }

        if (updates.isNotEmpty) {
          await _firestore.collection('users').doc(user.uid).update(updates);
        }
      }

      // Update user provider with the new user data
      await userProvider.fetchUserDetails();

      // Navigate to user dashboard and clear back stack
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => MarketPage()),
            (Route<dynamic> route) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to sign in with Apple: ${e.toString()}')),
      );
    }
  }
  Future<void> _completeUserRegistration(User user) async {
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      // Create user document with user type
      final userData = {
        'firstName': _firstNameController.text.trim(),
        'lastName': _lastNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
        'userType': 'user',
        'createdAt': FieldValue.serverTimestamp(),
        'verified': true,
        'photoUrl': '', // Default empty profile picture
      };

      // Create user document and initialize other collections
      final batch = _firestore.batch();
      final userRef = _firestore.collection('users').doc(user.uid);

      batch.set(userRef, userData);

      // Initialize user stats subcollection
      final userStatsRef = userRef.collection('stats').doc('current');
      batch.set(userStatsRef, {
        'total_orders': 0,
        'completed_orders': 0,
        'cancelled_orders': 0,
        'pending_orders': 0,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      // Initialize empty addresses collection
      final addressesRef = userRef.collection('addresses').doc('default');
      batch.set(addressesRef, {
        'address': '',
        'city': '',
        'state': '',
        'zipCode': '',
        'country': '',
        'isDefault': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Initialize notification preferences
      final notificationPrefsRef = userRef.collection('preferences').doc('notifications');
      batch.set(notificationPrefsRef, {
        'push': {
          'order_updates': true,
          'promotions': false,
          'delivery_status': true,
        },
        'email': {
          'order_updates': true,
          'promotions': false,
          'newsletter': false,
        },
        'sms': {
          'order_updates': true,
          'promotions': false,
          'delivery_status': true,
        },
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      // Update user provider with the new user data
      await userProvider.fetchUserDetails();

      // Navigate to user dashboard and clear back stack
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => MarketPage()),
            (Route<dynamic> route) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Registration failed: ${e.toString()}')),
      );
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          Container(
            width: MediaQuery.of(context).size.width,
            padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        context: context,
                        label: 'First Name',
                        placeholder: 'Musa',
                        controller: _firstNameController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter first name';
                          }
                          return null;
                        },
                      ),
                    ),
                    SizedBox(width: responsiveWidth(12, context)),
                    Expanded(
                      child: _buildInputField(
                        context: context,
                        label: 'Last Name',
                        placeholder: 'Inuwa',
                        controller: _lastNameController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter last name';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                SizedBox(height: responsiveHeight(12, context)),
                _buildInputField(
                  context: context,
                  label: 'E-mail',
                  placeholder: 'user@gmail.com',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter email';
                    }
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                      return 'Please enter valid email';
                    }
                    return null;
                  },
                ),
                SizedBox(height: responsiveHeight(12, context)),
                _buildPhoneField(context),
                SizedBox(height: responsiveHeight(12, context)),
                _buildPasswordField(
                  context: context,
                  label: 'Password',
                  isVisible: _isPasswordVisible,
                  onVisibilityChanged: (value) {
                    setState(() => _isPasswordVisible = value);
                  },
                  showHint: true,
                  controller: _passwordController,
                  validator: _validatePassword,
                ),
                SizedBox(height: responsiveHeight(12, context)),
                _buildPasswordField(
                  context: context,
                  label: 'Confirm Password',
                  isVisible: _isConfirmPasswordVisible,
                  onVisibilityChanged: (value) {
                    setState(() => _isConfirmPasswordVisible = value);
                  },
                  controller: _confirmPasswordController,
                  validator: (value) {
                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: responsiveHeight(20, context)),
          _buildRegisterButton(context),
          SizedBox(height: responsiveHeight(16, context)),
          _buildOrDivider(context),
          SizedBox(height: responsiveHeight(16, context)),
          _buildGoogleSignInButton(context),
          SizedBox(height: responsiveHeight(12, context)),
          if (Platform.isIOS) _buildAppleSignInButton(context),
          if (Platform.isIOS) SizedBox(height: responsiveHeight(12, context)),
          _buildTermsText(context),
          SizedBox(height: responsiveHeight(32, context)),
        ],
      ),
    );
  }

  Widget _buildPhoneField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Phone Number',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(14, context),
            fontWeight: FontWeight.w400,
            color: Color(0xFF1E293B),
          ),
        ),
        SizedBox(height: responsiveHeight(6, context)),
        Row(
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                  horizontal: responsiveWidth(12, context),
                  vertical: responsiveHeight(12, context)
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
              ),
              child: Text(
                '+234',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: responsiveFont(14, context),
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
            SizedBox(width: responsiveWidth(8, context)),
            Expanded(
              child: TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter phone number';
                  }
                  if (value.length < 10) {
                    return 'Enter valid phone number';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: responsiveWidth(16, context),
                      vertical: responsiveHeight(12, context)),
                  hintText: '8012345678',
                  hintStyle: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: responsiveFont(14, context),
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF94A3B8),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
                    borderSide: BorderSide(
                      color: Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  errorStyle: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: responsiveFont(12, context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRegisterButton(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _sendOTP,
        style: ElevatedButton.styleFrom(
          backgroundColor: Color(0xFF0B7F40),
          padding: EdgeInsets.symmetric(vertical: responsiveHeight(16, context)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(responsiveWidth(10, context)),
          ),
        ),
        child: _isLoading
            ? CircularProgressIndicator(color: Colors.white)
            : Text(
          'Create Account',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(16, context),
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildOrDivider(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
      child: Row(
        children: [
          Expanded(
            child: Divider(
              color: Color(0xFFE2E8F0),
              height: 1,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
            child: Text(
              'or',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: responsiveFont(14, context),
                fontWeight: FontWeight.w400,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            child: Divider(
              color: Color(0xFFE2E8F0),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleSignInButton(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
      child: ElevatedButton.icon(
        onPressed: () => _handleGoogleSignIn(context),
        icon: Image.asset(
          'assets/images/google_logo.png',
          width: responsiveWidth(24, context),
          height: responsiveHeight(24, context),
        ),
        label: Text(
          'Continue with Google',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(16, context),
            color: Colors.black,
            fontWeight: FontWeight.w500,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          side: BorderSide(color: Color(0xFFE2E8F0)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
          ),
          padding: EdgeInsets.symmetric(
            vertical: responsiveHeight(16, context),
            horizontal: responsiveWidth(56, context),
          ),
          elevation: 1,
        ),
      ),
    );
  }

  Widget _buildAppleSignInButton(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
      child: apple.SignInWithAppleButton(
        onPressed: () => _handleAppleSignIn(context),
        iconAlignment: apple.IconAlignment.center,
        style: apple.SignInWithAppleButtonStyle.black,
        text: 'Continue with Apple',
        height: responsiveHeight(50, context),
        borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
      ),
    );
  }

  Widget _buildTermsText(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: responsiveWidth(16, context)),
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(14, context),
            fontWeight: FontWeight.w400,
            color: Color(0xFF475569),
          ),
          children: [
            TextSpan(text: 'By continuing, you agree to our '),
            TextSpan(
              text: 'Terms of Service',
              style: TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
            TextSpan(text: ' and '),
            TextSpan(
              text: 'Privacy Policy',
              style: TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required BuildContext context,
    required String label,
    required String placeholder,
    required TextEditingController controller,
    required String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(14, context),
            fontWeight: FontWeight.w400,
            color: Color(0xFF1E293B),
          ),
        ),
        SizedBox(height: responsiveHeight(6, context)),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            contentPadding: EdgeInsets.symmetric(
                horizontal: responsiveWidth(16, context),
                vertical: responsiveHeight(12, context)
            ),
            hintText: placeholder,
            hintStyle: TextStyle(
              fontFamily: 'Poppins',
              fontSize: responsiveFont(14, context),
              fontWeight: FontWeight.w400,
              color: Color(0xFF94A3B8),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
              borderSide: BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.5,
              ),
            ),
            errorStyle: TextStyle(
              fontFamily: 'Poppins',
              fontSize: responsiveFont(12, context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required BuildContext context,
    required String label,
    required bool isVisible,
    required Function(bool) onVisibilityChanged,
    required TextEditingController controller,
    required String? Function(String?)? validator,
    bool showHint = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: responsiveFont(14, context),
            fontWeight: FontWeight.w400,
            color: Color(0xFF1E293B),
          ),
        ),
        SizedBox(height: responsiveHeight(6, context)),
        TextFormField(
          controller: controller,
          obscureText: !isVisible,
          validator: validator,
          onChanged: (value) {
            if (label == 'Password') {
              _checkPasswordStrength(value);
            }
          },
          decoration: InputDecoration(
            contentPadding: EdgeInsets.symmetric(
                horizontal: responsiveWidth(16, context),
                vertical: responsiveHeight(12, context)
            ),
            hintText: '*********',
            hintStyle: TextStyle(
              fontFamily: 'Poppins',
              fontSize: responsiveFont(14, context),
              fontWeight: FontWeight.w400,
              color: Color(0xFF94A3B8),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(responsiveWidth(8, context)),
              borderSide: BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.5,
              ),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                isVisible ? Icons.visibility : Icons.visibility_off,
                size: responsiveFont(20, context),
              ),
              onPressed: () => onVisibilityChanged(!isVisible),
            ),
            errorStyle: TextStyle(
              fontFamily: 'Poppins',
              fontSize: responsiveFont(12, context),
            ),
          ),
        ),
        if (showHint)
          Padding(
            padding: EdgeInsets.only(top: responsiveHeight(4, context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Password requirements
                Text(
                  'Password must contain:',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: responsiveFont(12, context),
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF64748B),
                  ),
                ),
                Text(
                  '• 8+ characters\n• 1 uppercase letter\n• 1 lowercase letter\n• 1 number\n• 1 special character',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: responsiveFont(12, context),
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF64748B),
                  ),
                ),
                SizedBox(height: responsiveHeight(8, context)),
                // Password strength indicator
                if (controller.text.isNotEmpty)
                  Column(
                    children: [
                      LinearProgressIndicator(
                        value: _passwordStrength,
                        backgroundColor: Colors.grey[200],
                        color: _passwordStrengthColor,
                        minHeight: responsiveHeight(4, context),
                      ),
                      SizedBox(height: responsiveHeight(4, context)),
                      Text(
                        'Strength: $_passwordStrengthText',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: responsiveFont(12, context),
                          color: _passwordStrengthColor,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}