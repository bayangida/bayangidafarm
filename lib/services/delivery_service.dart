// services/delivery_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DeliveryService {
  static const String _apiKey = 'AIzaSyD7K_phmycqudRGCnt_DpIAC9i4BWgy5ds';
  static const String _baseUrl = 'https://maps.googleapis.com/maps/api/distancematrix/json';

  // Dynamic delivery pricing based on actual distance
  // Rates are in NGN per kilometer for different distance brackets
  static const Map<String, dynamic> _pricingTiers = {
    'base_rate': 150.0, // NGN per km for first 10km
    'mid_rate': 120.0, // NGN per km for 10-50km
    'long_rate': 100.0, // NGN per km for 50-100km
    'very_long_rate': 80.0, // NGN per km for 100km+
    'minimum_fee': 800.0, // Minimum delivery fee in NGN
    'fuel_surcharge_percent': 15.0, // 15% fuel surcharge
    'handling_fee': 200.0, // Fixed handling fee per delivery
  };

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Calculate delivery fee based on real-time distance between farmer and delivery address
  /// Throws exceptions if:
  /// - User is not logged in
  /// - Cart is empty
  /// - No addresses found for user or farmers
  /// - Google Maps API fails
  Future<DeliveryCalculationResult> calculateDeliveryFee({
    required String destinationAddress,
    required String destinationCity,
    required String destinationState,
  }) async {
    try {
      // Validate user authentication
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw DeliveryException('User not authenticated. Please login to continue.');
      }

      // Get cart items
      final cartSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('cart')
          .get();

      if (cartSnapshot.docs.isEmpty) {
        throw DeliveryException('Cart is empty. Add items to calculate delivery fee.');
      }

      // Extract unique farmer IDs from cart
      final Set<String> farmerIds = cartSnapshot.docs
          .map((doc) => doc.data()['farmerId'] as String)
          .toSet();

      print('Processing delivery calculation for ${farmerIds.length} farmer(s)');

      // Get user's delivery address
      final Map<String, dynamic> userAddress = await _getUserAddress(userId);

      // Calculate distances and fees for all farmers
      final List<FarmerDeliveryInfo> farmerDeliveries = [];
      double totalDistance = 0.0;
      double totalDeliveryFee = 0.0;
      int longestDurationInSeconds = 0;

      for (final farmerId in farmerIds) {
        final farmerDeliveryInfo = await _calculateFarmerDelivery(
          farmerId: farmerId,
          userAddress: userAddress,
        );

        farmerDeliveries.add(farmerDeliveryInfo);
        totalDistance += farmerDeliveryInfo.distanceInKm;
        totalDeliveryFee += farmerDeliveryInfo.deliveryFee;

        if (farmerDeliveryInfo.durationInSeconds > longestDurationInSeconds) {
          longestDurationInSeconds = farmerDeliveryInfo.durationInSeconds;
        }

        print('Farmer $farmerId: ${farmerDeliveryInfo.distanceInKm.toStringAsFixed(2)} km, '
            'NGN ${farmerDeliveryInfo.deliveryFee.toStringAsFixed(2)}, '
            '${_formatDuration(farmerDeliveryInfo.durationInSeconds)}');
      }

      // Apply handling fee once for the entire order
      totalDeliveryFee += _pricingTiers['handling_fee'] as double;

      return DeliveryCalculationResult(
        distanceInKm: totalDistance,
        deliveryFee: totalDeliveryFee,
        estimatedTime: _formatDuration(longestDurationInSeconds),
        durationInSeconds: longestDurationInSeconds,
        success: true,
        farmerDeliveries: farmerDeliveries,
      );

    } on DeliveryException {
      rethrow;
    } catch (e) {
      print('Error in calculateDeliveryFee: $e');
      throw DeliveryException('Failed to calculate delivery fee: ${e.toString()}');
    }
  }

  /// Calculate delivery information for a single farmer
  Future<FarmerDeliveryInfo> _calculateFarmerDelivery({
    required String farmerId,
    required Map<String, dynamic> userAddress,
  }) async {
    try {
      // Get farmer's address
      final Map<String, dynamic> farmerAddress = await _getFarmerAddress(farmerId);

      // Build address strings
      final String origin = _buildFullAddressString(farmerAddress);
      final String destination = _buildFullAddressString(userAddress);

      print('Route: $origin → $destination');

      // Get distance and duration from Google Maps API
      final distanceMatrixResult = await _getDistanceAndDuration(
        origin: origin,
        destination: destination,
      );

      final distanceInMeters = distanceMatrixResult['distanceInMeters'] as int;
      final durationInSeconds = distanceMatrixResult['durationInSeconds'] as int;
      final distanceInKm = distanceInMeters / 1000.0;

      // Calculate delivery fee based on actual distance
      final deliveryFee = _calculateFeeFromDistance(distanceInKm);

      return FarmerDeliveryInfo(
        farmerId: farmerId,
        distanceInKm: distanceInKm,
        deliveryFee: deliveryFee,
        durationInSeconds: durationInSeconds,
        farmerAddress: farmerAddress,
      );

    } catch (e) {
      print('Error calculating delivery for farmer $farmerId: $e');
      throw DeliveryException('Failed to calculate delivery for farmer: ${e.toString()}');
    }
  }

  /// Get user's delivery address from Firestore
  /// Prioritizes default address, falls back to any available address
  /// Throws exception if no address found
  Future<Map<String, dynamic>> _getUserAddress(String userId) async {
    try {
      // Try to get default address first
      final defaultAddressSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .where('isDefault', isEqualTo: true)
          .limit(1)
          .get();

      if (defaultAddressSnapshot.docs.isNotEmpty) {
        final addressDoc = defaultAddressSnapshot.docs.first;
        final addressData = addressDoc.data();
        _validateAddress(addressData, 'user');
        return {'id': addressDoc.id, ...addressData};
      }

      // If no default address, get any address
      final anyAddressSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .limit(1)
          .get();

      if (anyAddressSnapshot.docs.isEmpty) {
        throw DeliveryException(
            'No delivery address found. Please add a delivery address in your profile.'
        );
      }

      final addressDoc = anyAddressSnapshot.docs.first;
      final addressData = addressDoc.data();
      _validateAddress(addressData, 'user');
      return {'id': addressDoc.id, ...addressData};

    } catch (e) {
      if (e is DeliveryException) rethrow;
      print('Error getting user address: $e');
      throw DeliveryException('Failed to retrieve delivery address: ${e.toString()}');
    }
  }

  /// Get farmer's address from Firestore
  /// Prioritizes default address, falls back to any available address
  /// Throws exception if no address found
  Future<Map<String, dynamic>> _getFarmerAddress(String farmerId) async {
    try {
      // Try to get default address first
      final defaultAddressSnapshot = await _firestore
          .collection('users')
          .doc(farmerId)
          .collection('addresses')
          .where('isDefault', isEqualTo: true)
          .limit(1)
          .get();

      if (defaultAddressSnapshot.docs.isNotEmpty) {
        final addressDoc = defaultAddressSnapshot.docs.first;
        final addressData = addressDoc.data();
        _validateAddress(addressData, 'farmer');
        return {'id': addressDoc.id, ...addressData};
      }

      // If no default address, get any address
      final anyAddressSnapshot = await _firestore
          .collection('users')
          .doc(farmerId)
          .collection('addresses')
          .limit(1)
          .get();

      if (anyAddressSnapshot.docs.isEmpty) {
        throw DeliveryException(
            'Farmer address not found. Please contact the farmer to set up their address.'
        );
      }

      final addressDoc = anyAddressSnapshot.docs.first;
      final addressData = addressDoc.data();
      _validateAddress(addressData, 'farmer');
      return {'id': addressDoc.id, ...addressData};

    } catch (e) {
      if (e is DeliveryException) rethrow;
      print('Error getting farmer address: $e');
      throw DeliveryException('Failed to retrieve farmer address: ${e.toString()}');
    }
  }

  /// Validate that address has required fields
  void _validateAddress(Map<String, dynamic> address, String type) {
    final requiredFields = ['address', 'city', 'state'];
    for (final field in requiredFields) {
      if (address[field] == null || (address[field] as String).isEmpty) {
        throw DeliveryException(
            'Invalid $type address: missing $field. Please update the address.'
        );
      }
    }
  }

  /// Build full address string for Google Maps API
  String _buildFullAddressString(Map<String, dynamic> address) {
    final parts = <String>[];

    // Add street address
    if (address['address'] != null && (address['address'] as String).isNotEmpty) {
      parts.add(address['address'] as String);
    }

    // Add city
    if (address['city'] != null && (address['city'] as String).isNotEmpty) {
      parts.add(address['city'] as String);
    }

    // Add state
    if (address['state'] != null && (address['state'] as String).isNotEmpty) {
      parts.add(address['state'] as String);
    }

    // Add zip code if available
    if (address['zipCode'] != null && (address['zipCode'] as String).isNotEmpty) {
      parts.add(address['zipCode'] as String);
    }

    // Add country (default to Nigeria)
    final country = address['country'] as String? ?? 'Nigeria';
    parts.add(country);

    return parts.join(', ');
  }

  /// Get distance and duration between two addresses using Google Maps Distance Matrix API
  /// Returns a map with 'distanceInMeters' and 'durationInSeconds'
  Future<Map<String, int>> _getDistanceAndDuration({
    required String origin,
    required String destination,
  }) async {
    try {
      final Uri url = Uri.parse(
          '$_baseUrl?'
              'origins=${Uri.encodeComponent(origin)}&'
              'destinations=${Uri.encodeComponent(destination)}&'
              'mode=driving&'
              'language=en&'
              'region=ng&'
              'key=$_apiKey'
      );

      print('Calling Google Maps Distance Matrix API...');

      final response = await http.get(url).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw DeliveryException('Request timeout. Please check your internet connection.');
        },
      );

      if (response.statusCode != 200) {
        throw DeliveryException(
            'Google Maps API returned error: ${response.statusCode}'
        );
      }

      final Map<String, dynamic> data = json.decode(response.body);

      // Check overall API status
      if (data['status'] != 'OK') {
        final errorMessage = data['error_message'] ?? 'Unknown error';
        throw DeliveryException('Google Maps API error: ${data['status']} - $errorMessage');
      }

      // Check if we have valid rows and elements
      if (data['rows'] == null || (data['rows'] as List).isEmpty) {
        throw DeliveryException('No route data returned from Google Maps API');
      }

      final row = data['rows'][0];
      if (row['elements'] == null || (row['elements'] as List).isEmpty) {
        throw DeliveryException('No distance data returned from Google Maps API');
      }

      final element = row['elements'][0];
      final elementStatus = element['status'];

      // Check element status
      if (elementStatus != 'OK') {
        String errorMessage;
        switch (elementStatus) {
          case 'NOT_FOUND':
            errorMessage = 'One or both addresses could not be geocoded. Please verify the addresses.';
            break;
          case 'ZERO_RESULTS':
            errorMessage = 'No route could be found between the addresses.';
            break;
          case 'MAX_ROUTE_LENGTH_EXCEEDED':
            errorMessage = 'The route is too long to calculate.';
            break;
          default:
            errorMessage = 'Could not calculate route: $elementStatus';
        }
        throw DeliveryException(errorMessage);
      }

      // Extract distance and duration
      if (element['distance'] == null || element['duration'] == null) {
        throw DeliveryException('Distance or duration data missing from API response');
      }

      final distance = element['distance'];
      final duration = element['duration'];

      if (distance == null || duration == null) {
        throw DeliveryException('Distance or duration data missing from API response');
      }

      final distanceValue = distance['value'];
      final durationValue = duration['value'];

      if (distanceValue == null || durationValue == null) {
        throw DeliveryException('Distance or duration value is null');
      }

      final int distanceInMeters = distanceValue is int ? distanceValue : (distanceValue as num).toInt();
      final int durationInSeconds = durationValue is int ? durationValue : (durationValue as num).toInt();

      if (distanceInMeters <= 0) {
        throw DeliveryException('Invalid distance calculated (0 meters). Please verify addresses.');
      }

      print('✓ Distance: ${(distanceInMeters / 1000).toStringAsFixed(2)} km');
      print('✓ Duration: ${_formatDuration(durationInSeconds)}');

      return {
        'distanceInMeters': distanceInMeters,
        'durationInSeconds': durationInSeconds,
      };

    } on DeliveryException {
      rethrow;
    } catch (e) {
      print('Google Maps API error: $e');
      throw DeliveryException('Failed to calculate distance: ${e.toString()}');
    }
  }

  /// Calculate delivery fee based on actual distance using tiered pricing
  /// Distance is in kilometers
  double _calculateFeeFromDistance(double distanceInKm) {
    if (distanceInKm <= 0) {
      throw DeliveryException('Invalid distance: $distanceInKm km');
    }

    double fee = 0.0;
    double remainingDistance = distanceInKm;

    // First 10km at base rate
    if (remainingDistance > 0) {
      final distanceInTier = remainingDistance > 10 ? 10.0 : remainingDistance;
      fee += distanceInTier * (_pricingTiers['base_rate'] as double);
      remainingDistance -= distanceInTier;
    }

    // Next 40km (10-50km) at mid rate
    if (remainingDistance > 0) {
      final distanceInTier = remainingDistance > 40 ? 40.0 : remainingDistance;
      fee += distanceInTier * (_pricingTiers['mid_rate'] as double);
      remainingDistance -= distanceInTier;
    }

    // Next 50km (50-100km) at long rate
    if (remainingDistance > 0) {
      final distanceInTier = remainingDistance > 50 ? 50.0 : remainingDistance;
      fee += distanceInTier * (_pricingTiers['long_rate'] as double);
      remainingDistance -= distanceInTier;
    }

    // Beyond 100km at very long rate
    if (remainingDistance > 0) {
      fee += remainingDistance * (_pricingTiers['very_long_rate'] as double);
    }

    // Add fuel surcharge
    final fuelSurcharge = fee * ((_pricingTiers['fuel_surcharge_percent'] as double) / 100);
    fee += fuelSurcharge;

    // Apply minimum fee if calculated fee is below minimum
    final minimumFee = _pricingTiers['minimum_fee'] as double;
    if (fee < minimumFee) {
      fee = minimumFee;
    }

    return fee.roundToDouble();
  }

  /// Format duration in seconds to human-readable string
  String _formatDuration(int durationInSeconds) {
    if (durationInSeconds <= 0) {
      return 'Unknown duration';
    }

    final hours = durationInSeconds ~/ 3600;
    final minutes = (durationInSeconds % 3600) ~/ 60;

    if (hours > 0) {
      if (minutes > 0) {
        return 'ETA $hours hr ${minutes} min ';
      }
      return '$hours hr';
    } else {
      return '$minutes min';
    }
  }

  /// Get detailed breakdown of delivery pricing for display to user
  Map<String, dynamic> getDeliveryPriceBreakdown(double distanceInKm) {
    if (distanceInKm <= 0) {
      return {
        'error': 'Invalid distance',
      };
    }

    double baseFee = 0.0;
    double remainingDistance = distanceInKm;
    final List<Map<String, dynamic>> tiers = [];

    // Calculate for each tier
    final tierRates = [
      {'name': 'First 10 km', 'limit': 10.0, 'rate': _pricingTiers['base_rate'] as double},
      {'name': 'Next 40 km', 'limit': 40.0, 'rate': _pricingTiers['mid_rate'] as double},
      {'name': 'Next 50 km', 'limit': 50.0, 'rate': _pricingTiers['long_rate'] as double},
      {'name': 'Beyond 100 km', 'limit': double.infinity, 'rate': _pricingTiers['very_long_rate'] as double},
    ];

    for (final tier in tierRates) {
      if (remainingDistance <= 0) break;

      final limit = tier['limit'] as double;
      final rate = tier['rate'] as double;
      final distanceInTier = remainingDistance > limit ? limit : remainingDistance;
      final tierFee = distanceInTier * rate;

      if (distanceInTier > 0) {
        tiers.add({
          'name': tier['name'],
          'distance': distanceInTier,
          'rate': rate,
          'fee': tierFee,
        });
        baseFee += tierFee;
        remainingDistance -= distanceInTier;
      }
    }

    final fuelSurcharge = baseFee * ((_pricingTiers['fuel_surcharge_percent'] as double) / 100);
    final handlingFee = _pricingTiers['handling_fee'] as double;
    final minimumFee = _pricingTiers['minimum_fee'] as double;

    double totalFee = baseFee + fuelSurcharge + handlingFee;
    final bool isMinimumApplied = totalFee < minimumFee;

    if (isMinimumApplied) {
      totalFee = minimumFee;
    }

    return {
      'tiers': tiers,
      'baseFee': baseFee,
      'fuelSurcharge': fuelSurcharge,
      'handlingFee': handlingFee,
      'minimumFee': minimumFee,
      'isMinimumApplied': isMinimumApplied,
      'totalFee': totalFee,
    };
  }
}

/// Result of delivery calculation
class DeliveryCalculationResult {
  final double distanceInKm;
  final double deliveryFee;
  final String estimatedTime;
  final int durationInSeconds;
  final bool success;
  final String? error;
  final List<FarmerDeliveryInfo>? farmerDeliveries;

  DeliveryCalculationResult({
    required this.distanceInKm,
    required this.deliveryFee,
    required this.estimatedTime,
    required this.durationInSeconds,
    required this.success,
    this.error,
    this.farmerDeliveries,
  });

  Map<String, dynamic> toJson() {
    return {
      'distanceInKm': distanceInKm,
      'deliveryFee': deliveryFee,
      'estimatedTime': estimatedTime,
      'durationInSeconds': durationInSeconds,
      'success': success,
      'error': error,
      'farmerDeliveries': farmerDeliveries?.map((f) => f.toJson()).toList(),
    };
  }
}

/// Information about delivery from a single farmer
class FarmerDeliveryInfo {
  final String farmerId;
  final double distanceInKm;
  final double deliveryFee;
  final int durationInSeconds;
  final Map<String, dynamic> farmerAddress;

  FarmerDeliveryInfo({
    required this.farmerId,
    required this.distanceInKm,
    required this.deliveryFee,
    required this.durationInSeconds,
    required this.farmerAddress,
  });

  Map<String, dynamic> toJson() {
    return {
      'farmerId': farmerId,
      'distanceInKm': distanceInKm,
      'deliveryFee': deliveryFee,
      'durationInSeconds': durationInSeconds,
      'farmerAddress': farmerAddress,
    };
  }
}

/// Custom exception for delivery-related errors
class DeliveryException implements Exception {
  final String message;

  DeliveryException(this.message);

  @override
  String toString() => message;
}