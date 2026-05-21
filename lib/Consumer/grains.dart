import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../Consumer/home.dart';
import '../Consumer/productdetails.dart';
import 'notificationstatus.dart';

class GrainsAndLegumesPage extends StatefulWidget {
  final String categoryName;
  final List<String>? categoriesToShow;

  const GrainsAndLegumesPage({
    required this.categoryName,
    this.categoriesToShow,
  });

  @override
  _GrainsAndLegumesPageState createState() => _GrainsAndLegumesPageState();
}

class _GrainsAndLegumesPageState extends State<GrainsAndLegumesPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _showSearchHistory = false;
  List<String> _searchHistory = [];
  List<String> _selectedStates = [];
  RangeValues _priceRange = const RangeValues(0, 1000000);
  double _minRating = 0;
  int _minQuantity = 0;

  @override
  void initState() {
    super.initState();
    _loadSearchHistory();
    _searchFocusNode.addListener(_onSearchFocusChange);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.removeListener(_onSearchFocusChange);
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchFocusChange() {
    setState(() {
      _showSearchHistory = _searchFocusNode.hasFocus;
    });
  }

  Future<void> _loadSearchHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        setState(() {
          _searchHistory = List<String>.from(doc.data()?['searchHistory'] ?? []);
        });
      }
    }
  }

  Future<void> _addToSearchHistory(String query) async {
    if (query.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _searchHistory.removeWhere((item) => item.toLowerCase() == query.toLowerCase());
      _searchHistory.insert(0, query);
      if (_searchHistory.length > 5) {
        _searchHistory = _searchHistory.sublist(0, 5);
      }
    });

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({'searchHistory': _searchHistory}, SetOptions(merge: true));
  }

  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              width: 393,
              height: 674,
              decoration: BoxDecoration(
                color: const Color(0xFF042E22),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(26.63),
                  topRight: Radius.circular(26.63),
                ),
              ),
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 25.56,
                        height: 25.56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                        child: Center(
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: Color(0xFF042E22),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Filter Products',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Poppins',
                    ),
                  ),
                  SizedBox(height: 24),

                  // Location Filter
                  _buildLocationFilter(setModalState),
                  SizedBox(height: 24),

                  // Price Range Filter
                  _buildPriceFilter(setModalState),
                  SizedBox(height: 24),

                  // Rating Filter
                  _buildRatingFilter(setModalState),
                  SizedBox(height: 24),

                  // Quantity Filter
                  _buildQuantityFilter(setModalState),
                  SizedBox(height: 24),

                  // Apply Button
                  Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _performSearch(_searchController.text);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF9EF84A),
                        padding: EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Apply Filters',
                        style: TextStyle(
                          color: Color(0xFF042E22),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLocationFilter(StateSetter setModalState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Location',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) {
                return StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    return Container(
                      height: MediaQuery.of(context).size.height * 0.7,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                        ),
                      ),
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Select States',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.close),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: _nigerianStates.length,
                              itemBuilder: (context, index) {
                                final state = _nigerianStates[index];
                                return CheckboxListTile(
                                  title: Text(state),
                                  value: _selectedStates.contains(state),
                                  onChanged: (bool? value) {
                                    setState(() {
                                      if (value == true) {
                                        _selectedStates.add(state);
                                      } else {
                                        _selectedStates.remove(state);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              setModalState(() {});
                              Navigator.pop(context);
                            },
                            child: Text('Done'),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
          child: Container(
            width: 349.32,
            height: 46.86,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8.52),
            ),
            padding: EdgeInsets.symmetric(horizontal: 10.65),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _selectedStates.isEmpty ? 'All States' : _selectedStates.join(', '),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: Colors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.arrow_drop_down, color: Colors.black),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceFilter(StateSetter setModalState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Price Range',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        SizedBox(height: 8),
        RangeSlider(
          values: _priceRange,
          min: 0,
          max: 1000000,
          divisions: 20,
          labels: RangeLabels(
            '₦${_priceRange.start.round().toStringAsFixed(0)}',
            '₦${_priceRange.end.round().toStringAsFixed(0)}',
          ),
          onChanged: (RangeValues values) {
            setModalState(() {
              _priceRange = values;
            });
          },
          activeColor: Color(0xFF9EF84A),
          inactiveColor: Colors.white.withOpacity(0.3),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '₦${_priceRange.start.round().toStringAsFixed(0)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: Color(0xFF042E22),
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '₦${_priceRange.end.round().toStringAsFixed(0)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: Color(0xFF042E22),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRatingFilter(StateSetter setModalState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Minimum Rating',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        SizedBox(height: 8),
        Slider(
          value: _minRating,
          min: 0,
          max: 5,
          divisions: 5,
          label: _minRating.round().toString(),
          onChanged: (double value) {
            setModalState(() {
              _minRating = value;
            });
          },
          activeColor: Color(0xFF9EF84A),
          inactiveColor: Colors.white.withOpacity(0.3),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0', style: TextStyle(color: Colors.white)),
            Text('1', style: TextStyle(color: Colors.white)),
            Text('2', style: TextStyle(color: Colors.white)),
            Text('3', style: TextStyle(color: Colors.white)),
            Text('4', style: TextStyle(color: Colors.white)),
            Text('5', style: TextStyle(color: Colors.white)),
          ],
        ),
      ],
    );
  }

  Widget _buildQuantityFilter(StateSetter setModalState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Minimum Quantity Available',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        SizedBox(height: 8),
        Slider(
          value: _minQuantity.toDouble(),
          min: 0,
          max: 100,
          divisions: 10,
          label: _minQuantity.round().toString(),
          onChanged: (double value) {
            setModalState(() {
              _minQuantity = value.round();
            });
          },
          activeColor: Color(0xFF9EF84A),
          inactiveColor: Colors.white.withOpacity(0.3),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0', style: TextStyle(color: Colors.white)),
            Text('25', style: TextStyle(color: Colors.white)),
            Text('50', style: TextStyle(color: Colors.white)),
            Text('75', style: TextStyle(color: Colors.white)),
            Text('100+', style: TextStyle(color: Colors.white)),
          ],
        ),
      ],
    );
  }

  void _performSearch(String query) {
    if (query.isNotEmpty) {
      _addToSearchHistory(query);
    }
    setState(() {
      _showSearchHistory = false;
    });
  }

  Stream<QuerySnapshot> _getFilteredListings(String searchQuery) {
    Query query = FirebaseFirestore.instance
        .collection('produce_listings')
        .where('status', isEqualTo: 'approved');

    if (widget.categoriesToShow != null) {
      query = query.where('category', whereIn: widget.categoriesToShow);
    } else {
      query = query.where('category', isEqualTo: widget.categoryName);
    }

    if (searchQuery.isNotEmpty) {
      query = query.where('produceName', isGreaterThanOrEqualTo: searchQuery)
          .where('produceName', isLessThan: searchQuery + 'z');
    }

    if (_selectedStates.isNotEmpty) {
      query = query.where('state', whereIn: _selectedStates);
    }

    if (_priceRange.start > 0 || _priceRange.end < 1000000) {
      query = query.where('price', isGreaterThanOrEqualTo: _priceRange.start)
          .where('price', isLessThanOrEqualTo: _priceRange.end);
    }

    if (_minRating > 0) {
      query = query.where('averageRating', isGreaterThanOrEqualTo: _minRating);
    }

    if (_minQuantity > 0) {
      query = query.where('quantity', isGreaterThanOrEqualTo: _minQuantity);
    }

    return query.snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF042E22),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 54),
                      Header(categoryName: widget.categoryName),
                      SizedBox(height: 16),
                      SearchBar(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        onSubmitted: _performSearch,
                        onFilterPressed: _showFilterModal,
                      ),
                      SizedBox(height: 16),
                      Expanded(
                        child: StreamBuilder<QuerySnapshot>(
                          stream: _getFilteredListings(_searchController.text),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Center(child: Text('Error loading listings'));
                            }

                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return Center(child: CircularProgressIndicator());
                            }

                            if (snapshot.data?.docs.isEmpty ?? true) {
                              return Center(child: Text('No listings available'));
                            }

                            return GridView.builder(
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.55,
                                crossAxisSpacing: 5,
                                mainAxisSpacing: 16,
                              ),
                              itemCount: snapshot.data!.docs.length,
                              itemBuilder: (context, index) {
                                final listing = snapshot.data!.docs[index];
                                final data = listing.data() as Map<String, dynamic>;
                                return ListingCard(
                                  productName: data['produceName'] ?? 'Product',
                                  available: (data['availableQuantity'] as num?)?.toInt() ?? 0,
                                  farmerName: data['farmerName'] ?? 'Farmer',
                                  description: data['description'] ?? 'description',
                                  price: (data['price'] as num?)?.toDouble() ?? 0.0,
                                  originalPrice: (data['originalPrice'] as num?)?.toDouble() ?? 0.0,
                                  imageUrl: data['imageUrl'] ?? '',
                                  tag: data['tag'] ?? '',
                                  productId: listing.id,
                                  farmerId: data['userId'],
                                  size: data['size'] ?? 'item',
                                  seasonStatus: data['seasonStatus'] ?? 'in season', // NEW: Pass season status
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: BottomNavigationBarComponent(isMarketActive: true),
              ),

            ],
          ),
          if (_showSearchHistory)
            Positioned(
              top: 140,
              left: 16,
              right: 16,
              child: _buildSearchHistoryOverlay(),
            ),
        ],
      ),
    );
  }

  // MOVE THIS METHOD INSIDE THE CLASS
  Widget _buildSearchHistoryOverlay() {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                'Recent Searches',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
            Divider(),
            if (_searchHistory.isEmpty)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  'No recent searches',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.grey,
                  ),
                ),
              )
            else
              ..._searchHistory.map((query) => ListTile(
                title: Text(query),
                leading: Icon(Icons.history),
                onTap: () {
                  _searchController.text = query;
                  _performSearch(query);
                },
              )).toList(),
          ],
        ),
      ),
    );
  }
}

class Header extends StatelessWidget {
  final String categoryName;

  const Header({required this.categoryName});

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
              top: 4.0,
              bottom: 20,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: Color(0xFF0B7F40),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: Color(0xFF9EF84A),
                    size: 24,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),

          // Centered title
          Padding(
            padding: EdgeInsets.only(
              top: 4.0,
              bottom: 20,
            ),
            child: Center(
              child: Text(
                categoryName,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          // Notification icon aligned to the right
          Padding(
            padding: EdgeInsets.only(
              top: 4.0,
              bottom: 20,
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
                  size: 28,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final Function(String) onSubmitted;
  final VoidCallback onFilterPressed;

  const SearchBar({
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.onFilterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onSubmitted: onSubmitted,
              decoration: InputDecoration(
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: InputBorder.none,
                hintText: 'Search Market',
                hintStyle: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF94A3B8),
                ),
                prefixIcon: Icon(Icons.search, color: Color(0xFF94A3B8)),
              ),
            ),
          ),
        ),
        SizedBox(width: 8),
        GestureDetector(
          onTap: onFilterPressed,
          child: Image.asset(
            'assets/images/filter.png', // Your image path
            width: 45, // Adjust size as needed
            height: 45,
          ),
        )
      ],
    );
  }
}

class ListingCard extends StatefulWidget {
  final String productName;
  final String farmerName;
  final double price;
  final double originalPrice;
  final String imageUrl;
  final String productId;
  final String farmerId;
  final String size;
  final String tag;
  final String description;
  final int available;
  final String seasonStatus; // NEW: Add season status parameter

  const ListingCard({
    required this.productName,
    required this.farmerName,
    required this.price,
    required this.originalPrice,
    required this.imageUrl,
    required this.productId,
    required this.farmerId,
    required this.size,
    required this.description,
    required this.tag,
    required this.available,
    required this.seasonStatus, // NEW: Add season status to constructor
  });

  @override
  _ListingCardState createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  bool _showQuantityControls = false;
  int _quantity = 1;
  bool _isUpdatingCart = false;
  bool _isOutOfStock = false; // New state variable
  int soldQuantity = 0;
  int _initialAvailableQuantity = 0; // Track the initial available quantity
  int _currentSoldQuantity = 0;      // Track current sold quantity
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _cartSubscription;
  StreamSubscription<
      DocumentSnapshot>? _listingSubscription; // New subscription

  @override
  void initState() {
    super.initState();
    _checkCartQuantity();
    _listenToStockChanges(); // New method
  }

  @override
  void dispose() {
    _cartSubscription?.cancel();
    _listingSubscription?.cancel(); // Cancel the subscription
    super.dispose();
  }

  void _listenToStockChanges() {
    _listingSubscription = FirebaseFirestore.instance
        .collection('produce_listings')
        .doc(widget.productId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        setState(() {
          _initialAvailableQuantity = data['availableQuantity'] as int? ?? 0;
          _currentSoldQuantity = data['soldQuantity'] as int? ?? 0;
          // Product is out of stock when initial = sold
          _isOutOfStock = _initialAvailableQuantity <= _currentSoldQuantity;
        });
      }
    });
  }

  Future<void> _checkCartQuantity() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final cartQuery = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid)
        .collection('cart')
        .where('productId', isEqualTo: widget.productId)
        .limit(1);

    _cartSubscription = cartQuery.snapshots().listen((
        QuerySnapshot<Map<String, dynamic>> snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final cartItem = snapshot.docs.first.data();
        setState(() {
          _quantity = cartItem['quantity'] ?? 1;
        });
      } else {
        setState(() {
          _quantity = 1;
          _showQuantityControls = false;
        });
      }
    });
  }

  String _formatPrice(double price) {
    return price.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},');
  }

  Future<void> _updateCart(int newQuantity) async {
    if (_isUpdatingCart) return; // Remove _isOutOfStock check here
    _isUpdatingCart = true;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please login to modify cart')),
      );
      _isUpdatingCart = false;
      return;
    }

    try {
      // Get current cart quantity
      final cartQuery = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('cart')
          .where('productId', isEqualTo: widget.productId)
          .limit(1)
          .get();

      final currentCartQuantity = cartQuery.docs.isNotEmpty
          ? (cartQuery.docs.first.data()['quantity'] as int? ?? 0)
          : 0;

      // Calculate quantity change
      final quantityChange = newQuantity - currentCartQuantity;

      // Check if trying to add more than available
      if (quantityChange > 0) {
        final remainingQuantity = _initialAvailableQuantity - _currentSoldQuantity;
        if (quantityChange > remainingQuantity) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Only $remainingQuantity items available')),
          );
          _isUpdatingCart = false;
          return;
        }
      }

      // Proceed with update
      final batch = FirebaseFirestore.instance.batch();
      final cartRef = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('cart');

      if (newQuantity > 0) {
        if (cartQuery.docs.isNotEmpty) {
          batch.update(cartQuery.docs.first.reference, {
            'quantity': newQuantity,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          final newCartRef = cartRef.doc();
          batch.set(newCartRef, {
            'productId': widget.productId,
            'productName': widget.productName,
            'farmerId': widget.farmerId,
            'farmerName': widget.farmerName,
            'tag': widget.tag,
            'price': widget.price,
            'originalPrice': widget.originalPrice,
            'imageUrl': widget.imageUrl,
            'available': _initialAvailableQuantity,
            // Store initial available quantity
            'size': widget.size,
            'description': widget.description,
            'seasonStatus': widget.seasonStatus, // NEW: Store season status
            'quantity': newQuantity,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        if (cartQuery.docs.isNotEmpty) {
          batch.delete(cartQuery.docs.first.reference);
        }
      }

      // Update sold quantity
      if (quantityChange != 0) {
        final listingRef = FirebaseFirestore.instance
            .collection('produce_listings')
            .doc(widget.productId);
        batch.update(listingRef, {
          'soldQuantity': FieldValue.increment(quantityChange),
        });
      }

      await batch.commit();

      setState(() {
        _quantity = newQuantity;
        if (newQuantity == 0) {
          _showQuantityControls = false;
        }
      });
    } catch (e) {
      // Handle error
    } finally {
      _isUpdatingCart = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailsPage(
              productName: widget.productName,
              farmerName: widget.farmerName,
              price: widget.price,
              tag: widget.tag,
              description: widget.description,
              originalPrice: widget.originalPrice,
              imageUrl: widget.imageUrl,
              productId: widget.productId,
              farmerId: widget.farmerId,
              size: widget.size,
              available: widget.available,
              seasonStatus: widget.seasonStatus, // NEW: Pass season status
            ),
          ),
        );
      },
      child: Container(
        width: 150,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Container(
                        height: 120,
                        width: 300,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.all(Radius.circular(14)),
                          child: Image.network(
                            widget.imageUrl.isNotEmpty
                                ? widget.imageUrl
                                : 'https://via.placeholder.com/120',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    // Add the season status vector icon with color based on season status
                    Positioned(
                      top: 10,
                      left: -3,
                      child: Container(
                        width: 20,
                        height: 20,
                        child: Image.asset(
                          'assets/images/Vector.png',
                          width: 20,
                          height: 20,
                          color: _getSeasonStatusColor(), // NEW: Apply color filter based on season status
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: _getSeasonStatusColor(),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Icon(Icons.eco, size: 16, color: Colors.white),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              widget.productName,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 4),
                          Row(
                            children: [
                              Text(
                                '4.5',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xFF0B7F40),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Icon(Icons.star, color: Colors.yellow, size: 16),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Text(
                        widget.tag,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4),
                      Text(
                        widget.farmerName,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF0B7F40),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Per ${widget.size.toLowerCase()}',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF0B7F40),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '(${_initialAvailableQuantity - _currentSoldQuantity})',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: Color(0xFF0B7F40),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        ],
                      ),
                      SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'N${_formatPrice(widget.originalPrice)}',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: Colors.grey,
                              decoration: TextDecoration.lineThrough,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'N${_formatPrice(widget.price)}',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B7F40),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: 250),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(0, 1),
                      end: Offset(0, 0),
                    ).animate(CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOut,
                    )),
                    child: SizeTransition(
                      sizeFactor: animation,
                      axis: Axis.vertical,
                      axisAlignment: -1,
                      child: child,
                    ),
                  );
                },
                child: _showQuantityControls
                    ? _buildQuantityControls()
                    : _buildAddButton(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to get color based on season status
  Color _getSeasonStatusColor() {
    if (widget.seasonStatus == null || widget.seasonStatus.isEmpty) {
      return Colors.amber; // Yellow for no entry (default)
    }

    switch (widget.seasonStatus.toLowerCase()) {
      case 'in season':
        return Colors.amber; // Yellow for in season
      case 'not in season':
        return Colors.grey; // Ash color for not in season
      default:
        return Colors.amber; // Default yellow
    }
  }

  Widget _buildAddButton() {
    return GestureDetector(
      onTap: () {
        setState(() {
          _showQuantityControls = true;
        });
        _updateCart(_quantity);
      },
      child: Container(
        width: 29.9,
        height: 29.9,
        decoration: BoxDecoration(
          color: Color(0xFF0B7F40), // Always green
          borderRadius: BorderRadius.circular(999),
        ),
        child: Icon(Icons.add, color: Colors.white, size: 16),
      ),
    );
  }

  Widget _buildQuantityControls() {
    return Container(
      key: ValueKey('quantity_controls'),
      width: 40.35,
      height: 135.21,
      decoration: BoxDecoration(
        color: Color(0xFF0B7F40),
        borderRadius: BorderRadius.circular(999),
      ),
      padding: EdgeInsets.all(4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildControlButton(
            icon: Icons.add,
            onPressed: (_initialAvailableQuantity - _currentSoldQuantity) <= 0
                ? null
                : () {
              setState(() => _quantity++);
              _updateCart(_quantity);
            },
          ),

          Text(
            '$_quantity',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15.56,
            ),
          ),
          _buildControlButton(
            icon: Icons.remove,
            onPressed: () {
              final newQuantity = _quantity > 1 ? _quantity - 1 : 0;
              setState(() => _quantity = newQuantity);
              _updateCart(newQuantity);
            },),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: 1.42,
              ),
            ),
            child:  _buildControlButton(
              icon: Icons.close,
              iconColor: Color(0xFF0B7F40),
              onPressed: () {
                setState(() => _showQuantityControls = false);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    Color iconColor = Colors.white,
    required VoidCallback? onPressed, // Make this nullable
  }) {
    return GestureDetector(
      onTap: onPressed, // This is where the error occurs
      child: Container(
        width: 35.9,
        height: 29.9,
        decoration: BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white,
            width: 1.42,
          ),
        ),
        child: Icon(
          icon,
          color: iconColor,
          size: 11.4,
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

// Nigerian states list
const List<String> _nigerianStates = [
  'Abia', 'Adamawa', 'Akwa Ibom', 'Anambra', 'Bauchi', 'Bayelsa',
  'Benue', 'Borno', 'Cross River', 'Delta', 'Ebonyi', 'Edo',
  'Ekiti', 'Enugu', 'FCT', 'Gombe', 'Imo', 'Jigawa',
  'Kaduna', 'Kano', 'Katsina', 'Kebbi', 'Kogi', 'Kwara',
  'Lagos', 'Nasarawa', 'Niger', 'Ogun', 'Ondo', 'Osun',
  'Oyo', 'Plateau', 'Rivers', 'Sokoto', 'Taraba', 'Yobe',
  'Zamfara'
];