import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../Consumer/home.dart';

class ProductDetailsPage extends StatefulWidget {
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

  const ProductDetailsPage({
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
    required this.seasonStatus, // NEW: Add to constructor
  });

  @override
  _ProductDetailsPageState createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  bool _showQuantityControls = false;
  int _quantity = 1;
  bool _isUpdatingCart = false;
  bool _isOutOfStock = false;
  int _initialAvailableQuantity = 0;
  int _currentSoldQuantity = 0;
  String _farmerLocation = 'Loading...';
  double _averageRating = 0.0;
  int _totalReviews = 0;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _cartSubscription;
  StreamSubscription<DocumentSnapshot>? _listingSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _farmerSubscription;
  StreamSubscription<QuerySnapshot>? _reviewsSubscription;

  @override
  void initState() {
    super.initState();
    _checkCartQuantity();
    _listenToStockChanges();
    _fetchFarmerLocation();
    _fetchReviews();
  }

  @override
  void dispose() {
    _cartSubscription?.cancel();
    _listingSubscription?.cancel();
    _farmerSubscription?.cancel();
    _reviewsSubscription?.cancel();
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
          _isOutOfStock = _initialAvailableQuantity <= _currentSoldQuantity;
        });
      }
    });
  }

  void _fetchFarmerLocation() {
    _farmerSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.farmerId)
        .collection('addresses')
        .orderBy('isDefault', descending: true) // Default addresses first
    // Get only the first one
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        final data = doc.data() as Map<String, dynamic>;
        final address = data['address'] as String? ?? 'Address not available';
        final city = data['city'] as String? ?? '';
        final state = data['state'] as String? ?? '';

        String location = address;
        if (city.isNotEmpty && state.isNotEmpty) {
          location = '$city, $state';
        } else if (city.isNotEmpty) {
          location = city;
        } else if (state.isNotEmpty) {
          location = state;
        }

        setState(() {
          _farmerLocation = location;
        });
      } else {
        setState(() {
          _farmerLocation = 'Location not available';
        });
      }
    }, onError: (error) {
      setState(() {
        _farmerLocation = 'Error loading location';
      });
    });
  }

  void _fetchReviews() {
    _reviewsSubscription = FirebaseFirestore.instance
        .collection('reviews')
        .where('productId', isEqualTo: widget.productId)
        .snapshots()
        .listen((QuerySnapshot snapshot) {
      if (snapshot.docs.isNotEmpty) {
        double totalRating = 0;
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          totalRating += (data['rating'] as num).toDouble();
        }
        setState(() {
          _totalReviews = snapshot.docs.length;
          _averageRating = totalRating / _totalReviews;
        });
      } else {
        setState(() {
          _totalReviews = 0;
          _averageRating = 0.0;
        });
      }
    }, onError: (error) {
      setState(() {
        _totalReviews = 0;
        _averageRating = 0.0;
      });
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

    _cartSubscription = cartQuery.snapshots().listen((QuerySnapshot<Map<String, dynamic>> snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final cartItem = snapshot.docs.first.data();
        setState(() {
          _quantity = cartItem['quantity'] ?? 1;
          _showQuantityControls = true;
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
          (Match m) => '${m[1]},',
    );
  }

  Future<void> _updateCart(int newQuantity) async {
    if (_isUpdatingCart) return;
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
        if (remainingQuantity <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('This product is out of stock')),
          );
          _isUpdatingCart = false;
          return;
        }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update cart: ${e.toString()}')),
      );
    } finally {
      _isUpdatingCart = false;
    }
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

  // Helper method to get season status text
  String _getSeasonStatusText() {
    if (widget.seasonStatus == null || widget.seasonStatus.isEmpty) {
      return 'In season'; // Default text
    }

    switch (widget.seasonStatus.toLowerCase()) {
      case 'in season':
        return 'In season';
      case 'not in season':
        return 'Not in season';
      default:
        return 'In season'; // Default text
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductImage(
                    imageUrl: widget.imageUrl,
                    seasonStatus: widget.seasonStatus, // NEW: Pass season status
                  ),
                  ProductInfo(
                    productName: widget.productName,
                    price: widget.price,
                    description: widget.description,
                    originalPrice: widget.originalPrice,
                    size: widget.size,
                    showQuantityControls: _showQuantityControls,
                    quantity: _quantity,
                    isOutOfStock: _isOutOfStock,
                    availableQuantity: _initialAvailableQuantity - _currentSoldQuantity,
                    onAddQuantity: () {
                      setState(() => _quantity++);
                      _updateCart(_quantity);
                    },
                    onRemoveQuantity: () {
                      final newQuantity = _quantity > 1 ? _quantity - 1 : 0;
                      setState(() => _quantity = newQuantity);
                      _updateCart(newQuantity);
                    },
                    onToggleQuantityControls: () {
                      setState(() => _showQuantityControls = !_showQuantityControls);
                      if (_showQuantityControls) {
                        _updateCart(_quantity);
                      }
                    },
                    farmerName: widget.farmerName,
                    farmerLocation: _farmerLocation,
                    averageRating: _averageRating,
                    totalReviews: _totalReviews,
                    seasonStatus: widget.seasonStatus, // NEW: Pass season status
                  ),
                  ReviewsSection(productId: widget.productId),
                  SizedBox(height: 80),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: BottomNavigationBarComponent(isMarketActive: true),
            ),
          ),
        ],
      ),
    );
  }
}

class ProductImage extends StatelessWidget {
  final String imageUrl;
  final String seasonStatus; // NEW: Add season status parameter

  const ProductImage({required this.imageUrl, required this.seasonStatus});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Image.network(
          imageUrl,
          width: double.infinity,
          height: 250,
          fit: BoxFit.cover,
        ),
        Positioned(
          top: 40,
          left: 16,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Back button
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(0xFF0B7F40),
                  shape: BoxShape.circle,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ),
              ),

              // Season status container with dynamic color
              Container(
                width: 122,
                height: 29,
                decoration: BoxDecoration(
                  color: _getSeasonStatusColor(), // NEW: Use dynamic color
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(8),
                    bottomLeft: Radius.circular(8),
                  ),
                ),
                child: Center(
                  child: Text(
                    _getSeasonStatusText(), // NEW: Use dynamic text
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                      fontFamily: 'Cabinet Grotesk',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Helper method to get color based on season status
  Color _getSeasonStatusColor() {
    if (seasonStatus == null || seasonStatus.isEmpty) {
      return Colors.amber; // Yellow for no entry (default)
    }

    switch (seasonStatus.toLowerCase()) {
      case 'in season':
        return Colors.amber; // Yellow for in season
      case 'not in season':
        return Colors.grey; // Ash color for not in season
      default:
        return Colors.amber; // Default yellow
    }
  }

  // Helper method to get season status text
  String _getSeasonStatusText() {
    if (seasonStatus == null || seasonStatus.isEmpty) {
      return 'In season'; // Default text
    }

    switch (seasonStatus.toLowerCase()) {
      case 'in season':
        return 'In season';
      case 'not in season':
        return 'Not in season';
      default:
        return 'In season'; // Default text
    }
  }
}

class ProductInfo extends StatelessWidget {
  final String productName;
  final double price;
  final String farmerName;
  final String farmerLocation;
  final double originalPrice;
  final String size;
  final bool showQuantityControls;
  final int quantity;
  final VoidCallback onAddQuantity;
  final VoidCallback onRemoveQuantity;
  final VoidCallback onToggleQuantityControls;
  final String description;
  final bool isOutOfStock;
  final int availableQuantity;
  final double averageRating;
  final int totalReviews;
  final String seasonStatus; // NEW: Add season status parameter

  const ProductInfo({
    required this.productName,
    required this.price,
    required this.originalPrice,
    required this.size,
    required this.showQuantityControls,
    required this.quantity,
    required this.onAddQuantity,
    required this.onRemoveQuantity,
    required this.onToggleQuantityControls,
    required this.farmerName,
    required this.farmerLocation,
    required this.description,
    required this.isOutOfStock,
    required this.availableQuantity,
    required this.averageRating,
    required this.totalReviews,
    required this.seasonStatus, // NEW: Add to constructor
  });

  String _formatPrice(double price) {
    return price.toStringAsFixed(2).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
    );
  }

  Widget _buildRatingStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        return Icon(
          index < rating.floor() ? Icons.star : Icons.star_border,
          color: Colors.yellow,
          size: 16,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  productName,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Row(
                children: [
                  Text(
                    averageRating > 0 ? averageRating.toStringAsFixed(1) : '0.0',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.star, color: Colors.yellow, size: 16),
                ],
              ),
            ],
          ),
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'N${_formatPrice(price)}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0B7F40),
                    ),
                  ),
                  Text(
                    'Per ${size.toLowerCase()}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: isOutOfStock ? Colors.red : Colors.black,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '(${availableQuantity} available)',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: isOutOfStock ? Colors.red : Colors.black,
                    ),
                  ),
                ],
              ),
              AnimatedSwitcher(
                duration: Duration(milliseconds: 250),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return ScaleTransition(
                    scale: animation,
                    child: child,
                  );
                },
                child: isOutOfStock
                    ? _buildOutOfStockBadge()
                    : showQuantityControls
                    ? _buildQuantityControls()
                    : _buildAddButton(),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            'Description',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            ' $description',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
            ),
          ),
          SizedBox(height: 16),
          SellerInfo(
            farmersname: farmerName,
            location: farmerLocation,
            rating: averageRating,
          ),
        ],
      ),
    );
  }

  Widget _buildOutOfStockBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Out of Stock',
        style: TextStyle(
          color: Colors.red,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      key: ValueKey('add_button'),
      onTap: onToggleQuantityControls,
      child: Container(
        width: 150.9,
        height: 29.9,
        decoration: BoxDecoration(
          color: Color(0xFF0B7F40),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Center(
          child: Text(
            "Add",
            style: TextStyle(fontSize: 14,color: Colors.white),

          ),
        ),
      ),
    );
  }

  Widget _buildQuantityControls() {
    return Container(
      key: ValueKey('quantity_controls'),
      height: 40,
      decoration: BoxDecoration(
        color: Color(0xFF0B7F40),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildControlButton(
            icon: Icons.remove,
            onPressed: onRemoveQuantity,
          ),
          SizedBox(width: 8),
          Container(
            width: 40,
            child: Center(
              child: Text(
                '$quantity',
                style: TextStyle(
                  fontFamily: 'Cabinet Grotesk',
                  fontWeight: FontWeight.w500,
                  fontSize: 17.56,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          SizedBox(width: 8),
          _buildControlButton(
            icon: Icons.add,
            onPressed: availableQuantity > 0 ? onAddQuantity : null,
          ),
          SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: _buildControlButton(
              icon: Icons.close,
              iconColor: Color(0xFF0B7F40),
              onPressed: onToggleQuantityControls,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    Color iconColor = Colors.white,
    required VoidCallback? onPressed,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 29.9,
        height: 29.9,
        decoration: BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: iconColor,
          size: 16,
        ),
      ),
    );
  }
}

class SellerInfo extends StatelessWidget {
  final String farmersname;
  final String location;
  final double rating;

  const SellerInfo({
    required this.farmersname,
    required this.location,
    required this.rating,
  });

  Widget _buildRatingStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        return Icon(
          index < rating.floor() ? Icons.star : Icons.star_border,
          color: Colors.yellow,
          size: 16,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundImage: NetworkImage('https://via.placeholder.com/48'),
        ),
        SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  farmersname,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(width: 8),
                _buildRatingStars(rating),
              ],
            ),
            Row(
              children: [
                Icon(Icons.location_on, color: Color(0xFF0B7F40), size: 16),
                SizedBox(width: 4),
                Text(
                  location,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class ReviewsSection extends StatefulWidget {
  final String productId;

  const ReviewsSection({required this.productId});

  @override
  _ReviewsSectionState createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  StreamSubscription<QuerySnapshot>? _reviewsSubscription;
  List<Map<String, dynamic>> _reviews = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchReviews();
  }

  @override
  void dispose() {
    _reviewsSubscription?.cancel();
    super.dispose();
  }

  void _fetchReviews() {
    _reviewsSubscription = FirebaseFirestore.instance
        .collection('reviews')
        .where('productId', isEqualTo: widget.productId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((QuerySnapshot snapshot) {
      setState(() {
        _reviews = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'id': doc.id,
            'userId': data['userId'],
            'userName': data['userName'] ?? 'Anonymous',
            'rating': (data['rating'] as num).toDouble(),
            'comment': data['comment'] ?? '',
            'createdAt': data['createdAt'],
          };
        }).toList();
        _isLoading = false;
      });
    }, onError: (error) {
      setState(() {
        _isLoading = false;
      });
    });
  }

  Widget _buildRatingStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        return Icon(
          index < rating.floor() ? Icons.star : Icons.star_border,
          color: Colors.yellow,
          size: 16,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reviews',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_reviews.isNotEmpty)
                TextButton(
                  onPressed: () {
                    // Navigate to full reviews page
                  },
                  child: Text(
                    'See all..',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: Color(0xFF0B7F40),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8),
          _isLoading
              ? Center(child: CircularProgressIndicator())
              : _reviews.isEmpty
              ? Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                'No reviews yet',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
            ),
          )
              : Column(
            children: [
              if (_reviews.length >= 2)
                Row(
                  children: [
                    Expanded(
                      child: ReviewCard(review: _reviews[0]),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: ReviewCard(review: _reviews[1]),
                    ),
                  ],
                )
              else
                ReviewCard(review: _reviews[0]),
            ],
          ),
        ],
      ),
    );
  }
}

class ReviewCard extends StatelessWidget {
  final Map<String, dynamic> review;

  const ReviewCard({required this.review});

  Widget _buildRatingStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        return Icon(
          index < rating.floor() ? Icons.star : Icons.star_border,
          color: Colors.yellow,
          size: 16,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            review['userName'] ?? 'Anonymous',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 4),
          _buildRatingStars(review['rating']),
          SizedBox(height: 8),
          Text(
            review['comment'] ?? '',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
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