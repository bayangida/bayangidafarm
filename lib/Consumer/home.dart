import 'dart:async';
import 'package:bayangida/Consumer/productdetails.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../providers/user_provider.dart';
import 'grains.dart';
import 'notificationstatus.dart';

class MarketPage extends StatefulWidget {
  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final userId = userProvider.uid;
    final List<List<String>> categoryGroups = [
      ['Fruits and Veggies', 'Fruits and Nuts', 'Vegetables and Melons'],
      ['Animal products', 'Animal Products'],
      ['Foodstuff', 'Grains and Legumes', 'Tubers', 'Oils'],
      ['Livestock', 'Cattle', 'Poultry', 'Fish and Aquaculture'],
      ['Processed Products', 'Processed Products'],
      ['Others', 'Cash Crops', 'Flowers',  'Spices and Herbs','By-Products','Seeds and Seedlings'],
    ];

    String _formatPrice(double price) {
      return price.toStringAsFixed(2).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
              (Match m) => '${m[1]},');
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Header section (fixed height)
          Container(
            padding: EdgeInsets.only(left: 25, right: 25, top: 54, bottom: 16),
            decoration: BoxDecoration(
              color: Color(0xFF042E22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    return Header(userName: userProvider.displayName ?? 'User');
                  },
                ),
                SizedBox(height: 16),
// In your MarketPage build method, replace the SearchBar() with:
                SearchBar(categoryGroups: categoryGroups),              ],
            ),
          ),

          // Main content (scrollable)
          Expanded(
            child: Stack(
                children: [
            // Background with two colors
            Column(
            children: [
            Container(
            height: 100, // Reduced height
            color: Color(0xFF042E22),

          ),

        ],
      ),

      // Curved transition
                  // In your MarketPage's Stack widget:
                  Positioned(
                    top:-10,
                    left: 0,
                    right: 0,
                    child: ClipPath(
                      clipper: _CurvedBackgroundClipper(),
                      child: Container(
                        height:500, // Height should match width for perfect quarter circle
                        color: Color(0xFF042E22),
                      ),
                    ),
                  ),
      // Scrollable content
      SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 25),
              child: Text(
                'Categories',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 19.7,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(height: 40), // Space for overflow
            // The slider with overflow
            SizedBox(
              height: 270, // Visible container height
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: -50, // Overflow amount
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: CategorySlider(
                      categoryImages: [
                        'assets/gifs/Fruites.gif',
                        'assets/gifs/Animal_products.gif',
                        'assets/gifs/Food_stuff.gif',
                        'assets/gifs/Livestock.gif',
                        'assets/gifs/processed_food.gif',
                        'assets/gifs/Spices.gif',
                      ],
                      categoryGroups: categoryGroups,
                    ),
                  ),
                ],
              ),
            ),
                  SizedBox(height: 16),
                  Center(
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width * 0.9, // 90% of screen width
                      child: AutoSlidingPromoBanner(),
                    ),
                  ),
                  SizedBox(height: 16),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 25),
                    child: Text(
                      'Trending Products',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 19.76,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0B7F40),
                      ),
                    ),
                  ),
                  SizedBox(height: 8),
                  SizedBox(
                    height: 290,
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('produce_listings')
                          .where('status', isEqualTo: 'approved')
                          .orderBy('createdAt', descending: true) // Add this line
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Error loading products'));
                        }
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return Center(child: Text('No products available'));
                        }

                        return ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 25),
                          itemCount: snapshot.data!.docs.length,
                          itemBuilder: (context, index) {
                            final product = snapshot.data!.docs[index];
                            final data = product.data() as Map<String, dynamic>;
                            return Container(
                                margin: EdgeInsets.only(right: 16),
                                width: MediaQuery.of(context).size.width * 0.5,
                                child: ListingCard(
                                  productName: data['produceName'] ?? 'Product',
                                  available: (data['availableQuantity'] as num?)?.toInt() ?? 0,
                                  farmerName: data['farmerName'] ?? 'Farmer',
                                  description: data['description'] ?? 'description',
                                  price: (data['price'] as num?)?.toDouble() ?? 0.0,
                                  originalPrice: (data['originalPrice'] as num?)?.toDouble() ?? 0.0,
                                  imageUrl: data['imageUrl'] ?? '',
                                  tag: data['tag'] ?? '',
                                  productId: product.id,
                                  farmerId: data['userId'],
                                  size: data['size'] ?? 'item',
                                  seasonStatus: data['seasonStatus'] ?? 'in season', // NEW: Pass season status

                                ));
                          },
                        );
                      },
                    ),
                  ),
                  SizedBox(height: 80),
                ],
              ),
            ),
          ]),
    )],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 10),
        child: BottomNavigationBarComponent(
          isHomeActive: true,
        ),
      ),
    );
  }
}
class Header extends StatelessWidget {
  final String userName;

  const Header({required this.userName});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hello, $userName!',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              'We are glad to have you back shopping',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Color(0xFF9EF84A),
              ),
            )
          ],
        ),
        GestureDetector(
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
      ],
    );
  }
}
class _CurvedBackgroundClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final double radius = size.width; // Diameter will be full width (quarter circle)

    // Start from top-left
    path.moveTo(0, 0);

    // Line to bottom-left (just above where the quarter circle starts)
    path.lineTo(0, size.height - radius);

    // Draw the quarter circle at the bottom
    path.arcToPoint(
      Offset(size.width, size.height),
      radius: Radius.circular(radius),
      clockwise: false, // Creates the quarter circle moving upwards
    );

    // Complete the shape by going to top-right and then back to top-left
    path.lineTo(size.width, 0);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
class SearchBar extends StatefulWidget {
  final List<List<String>> categoryGroups;

  const SearchBar({required this.categoryGroups});

  @override
  _SearchBarState createState() => _SearchBarState();
}

class _SearchBarState extends State<SearchBar> {
  final TextEditingController _searchController = TextEditingController();
  FocusNode _searchFocusNode = FocusNode();
  List<String> _suggestions = [];
  List<String> _allCategories = [];

  @override
  void initState() {
    super.initState();
    // Flatten all category groups into a single list
    _allCategories = widget.categoryGroups.expand((group) => group).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _updateSuggestions(String query) {
    if (query.isEmpty) {
      setState(() {
        _suggestions = [];
      });
      return;
    }

    setState(() {
      _suggestions = _allCategories
          .where((category) =>
          category.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void _navigateToCategory(String category) {
    // Find which group contains this category
    for (var group in widget.categoryGroups) {
      if (group.contains(category)) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GrainsAndLegumesPage(
              categoryName: group[0], // Main category name
              categoriesToShow: group.sublist(1), // All subcategories
            ),
          ),
        );
        break;
      }
    }
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _suggestions = [];
    });
  }
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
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
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                icon: Icon(Icons.close),
                onPressed: () {
                  _searchController.clear();
                  _updateSuggestions('');
                },
              )
                  : null,
            ),
            onChanged: _updateSuggestions,
          ),
        ),
        if (_suggestions.isNotEmpty)
          Container(
            margin: EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: ListView.builder(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              itemCount: _suggestions.length,
              itemBuilder: (context, index) {
                return ListTile(
                  title: Text(_suggestions[index]),
                  onTap: () => _navigateToCategory(_suggestions[index]),
                );
              },
            ),
          ),
      ],
    );
  }
}

class CategorySlider extends StatefulWidget {
  final List<String> categoryImages;
  final List<List<String>> categoryGroups;

  const CategorySlider({
    required this.categoryImages,
    required this.categoryGroups,
    Key? key,
  }) : super(key: key);

  @override
  _CategorySliderState createState() => _CategorySliderState();
}

class _CategorySliderState extends State<CategorySlider> {
  final PageController _pageController = PageController(viewportFraction: 0.75);
  double _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(_handlePageScroll);
    _currentPage = _pageController.initialPage.toDouble();
  }

  void _handlePageScroll() {
    if (_pageController.page != null) {
      setState(() {
        _currentPage = _pageController.page!;
      });
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_handlePageScroll);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      child: PageView.builder(
        controller: _pageController,
        itemCount: widget.categoryImages.length,
        itemBuilder: (context, index) {
          final pageDiff = (_currentPage - index).abs();
          final isCurrentPage = pageDiff < 0.8;
          final scale = isCurrentPage ? 1.0 : 0.9;

          return GestureDetector(
            onTap: () {
              if (index < widget.categoryGroups.length &&
                  widget.categoryGroups[index].isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => GrainsAndLegumesPage(
                      categoryName: widget.categoryGroups[index][0], // Main category name
                      categoriesToShow: widget.categoryGroups[index].sublist(1), // Subcategories
                    ),
                  ),
                );
              }
            },
            child: Transform.scale(
              scale: scale,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  // Container BEHIND the image
                  Positioned(
                    bottom: 0,
                    left: 8,
                    right: 8,
                    height: 220,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: isCurrentPage ? Colors.transparent : Color(0xFF0B7F40),
                        border: Border.all(
                          color: Color(0xFF0B7F40),
                          width: 0.5,
                        ),
                      ),
                    ),
                  ),

                  // GIF with animation control
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      widget.categoryImages[index],
                      fit: BoxFit.cover,
                      width: double.infinity,
                      gaplessPlayback: true,
                      key: ValueKey('${index}_${isCurrentPage}'),
                    ),
                  ),

                  // Category name overlay - Show only the main category name
                  Positioned(
                    bottom: 10,
                    left: 8,
                    right: 8,
                    child: Text(
                      widget.categoryGroups[index][0], // Main category name only
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF9EF84A),
                        shadows: [
                          Shadow(
                            blurRadius: 10,
                            color: Colors.black,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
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

class AutoSlidingPromoBanner extends StatefulWidget {
  @override
  _AutoSlidingPromoBannerState createState() => _AutoSlidingPromoBannerState();
}

class _AutoSlidingPromoBannerState extends State<AutoSlidingPromoBanner> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(seconds: 3), (Timer timer) {
      if (_currentPage < 2) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }
      _pageController.animateToPage(
        _currentPage,
        duration: Duration(milliseconds: 300),
        curve: Curves.easeIn,
      );
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      width: MediaQuery.of(context).size.width * 0.75, // 75% of screen width
      child: Center(
        child: PageView(
          controller: _pageController,
          onPageChanged: (int page) {
            setState(() {
              _currentPage = page;
            });
          },
          children: [
            PromoBannerItem(imageUrl: 'assets/images/image1.png'),
            PromoBannerItem(imageUrl: 'assets/images/image2.png'),
            PromoBannerItem(imageUrl: 'assets/images/image3.png'),
          ],
        ),
      ),
    );
  }
}

class PromoBannerItem extends StatelessWidget {
  final String imageUrl;

  const PromoBannerItem({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 8), // Add some horizontal margin
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(imageUrl),
            fit: BoxFit.cover,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
class SteepCurveBackgroundClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final leftHeight = 500.0;
    final rightHeight = 700.0;

    // Start from top-left
    path.lineTo(0, leftHeight);

    // Cubic Bézier curve for steep drop:
    // - Control point 1 (right of start, pulls curve down aggressively)
    // - Control point 2 (left of end, maintains steepness)
    path.cubicTo(
      size.width * 0.3, leftHeight + 50,  // Control point 1
      size.width * 0.6, rightHeight - 50, // Control point 2
      size.width, rightHeight,            // End point
    );

    // Complete the shape
    path.lineTo(size.width, 0);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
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

// ... [Keep all other existing classes like ArcClipper, Header, SearchBar, etc.] ...



// Updated CategorySlider with GIF support and visibility detection

// Keep all other classes (Header, SearchBar, ListingCard, etc.) the same as in your original code
// Only update the BottomNavigationBarComponent as shown below:

