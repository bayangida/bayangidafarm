// providers/address_provider.dart
import 'package:flutter/material.dart';

class AddressProvider with ChangeNotifier {
  String? _selectedAddressId;

  String? get selectedAddressId => _selectedAddressId;

  void setSelectedAddress(String? addressId) {
    _selectedAddressId = addressId;
    notifyListeners();
  }
}
