import 'dart:io';
import 'package:bayangida/Consumer/home.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import 'login.dart';
import 'register.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' as apple;

class AuthSelect extends StatelessWidget {
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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
        // Create new user with Google data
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
        SnackBar(content: Text('Failed to sign in: ${e.toString()}')),
      );
    }
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background image
          Positioned.fill(
            child: Image.asset(
              "assets/images/auth.jpeg",
              fit: BoxFit.cover,
            ),
          ),

          // Semi-transparent dark green overlay
          Positioned.fill(
            child: Container(
              color: const Color(0xFF042E22).withOpacity(0.85),
            ),
          ),

          // Content
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo with 50px bottom margin
                  Container(
                    margin: const EdgeInsets.only(bottom: 50),
                    child: Image.asset(
                      'assets/images/logoonly.png',
                      width: 120,
                      height: 120,
                      fit: BoxFit.contain,
                    ),
                  ),
                  // Buttons container with blur effect
                  SizedBox(height: 180),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF042E22).withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF042E22).withOpacity(0.40),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Register and Login buttons
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => RegisterPage()),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  side: const BorderSide(color: Colors.white),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Register',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 06),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => UserLoginPage()),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4CAF50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.0),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Login',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Google login button
                        ElevatedButton.icon(
                          onPressed: () => _handleGoogleSignIn(context),
                          icon: Image.asset(
                            'assets/images/google_logo.png',
                            width: 24,
                            height: 24,
                          ),
                          label: Container(
                            width: 220,
                            child: const Text(
                              'Continue with Google',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            side: const BorderSide(color: Colors.white),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 60),
                            elevation: 1,
                          ),
                        ),

                        // Apple Sign-In button (only show on iOS)
                        if (Platform.isIOS) const SizedBox(height: 16),
                        if (Platform.isIOS)
                          apple.SignInWithAppleButton(
                            onPressed: () => _handleAppleSignIn(context),
                            iconAlignment: apple.IconAlignment.center,
                            style: apple.SignInWithAppleButtonStyle.white,
                            text: 'Continue with Apple',
                            height: 50,
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}