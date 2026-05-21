import 'package:bayangida/Consumer/producelisting.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'farmers.dart';
import 'grains.dart';
import 'notificationstatus.dart';

class CategoriesPage extends StatelessWidget {
  // Updated categories list with image paths
  final List<List<String>> categoryGroups = [
    ['Fruits and Veggies', 'Vegetables and Melons'],
    ['Fish and Aquaculture', 'Animal Products'],
    ['Grains and Legumes', 'Tubers', 'Cash Crops', 'Oils'],
    ['Livestock', 'Poultry','Cattle',],
    ['Processed Products'],
    ['By-Products', 'Seeds and Seedlings', 'Flowers', 'Spices and Herbs'],
  ];
  final List<Map<String, String>> categories = [
    {'name': 'Grains and Legumes', 'image': 'assets/images/1.png'},
    {'name': 'Tubers', 'image': 'assets/images/2.png'},
    {'name': 'Fruits and Nuts', 'image': 'assets/images/33.png'},
    {'name': 'Vegetables and Melons', 'image': 'assets/images/4.png'},
    {'name': 'Livestock', 'image': 'assets/images/5.png'},
    {'name': 'Poultry', 'image': 'assets/images/6.png'},
    {'name': 'Fish and Aquaculture', 'image': 'assets/images/7.png'},
    {'name': 'Animal Products', 'image': 'assets/images/8.png'},
    {'name': 'Oils', 'image': 'assets/images/9.png'},
    {'name': 'Cash Crops', 'image': 'assets/images/10.png'},
    {'name': 'Flowers', 'image': 'assets/images/11.png'},
    {'name': 'Spices and Herbs', 'image': 'assets/images/12.png'},
    {'name': 'By-Products', 'image': 'assets/images/13.png'},
    {'name': 'Seeds and Seedlings', 'image': 'assets/images/14.png'},
    {'name': 'Processed Products', 'image': 'assets/images/15.png'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Static top section with curved background
          Stack(
            children: [
              ClipPath(
                clipper: RoundedCurveBackgroundClipper(),
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.46,
                  decoration: BoxDecoration(
                    color: Color(0xFF042E22),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    SizedBox(height: 54),
                    Header(),
                    SizedBox(height: 16),
                    SearchBar(categoryGroups: categoryGroups),
                    SizedBox(height: 4),
                    FarmersSection(),
                    SizedBox(height: 16),
                  ],
                ),
              ),
            ],
          ),

          // Scrollable grid section
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: CategoryGrid(categories: categories),
            ),
          ),

          // Bottom navigation - exact same as MarketPage
          Container(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: BottomNavigationBarComponent(isMarketActive: true),
            ),
          ),
        ],
      ),
    );
  }
}

class RoundedCurveBackgroundClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final curveHeight = size.height * 0.1;

    path.lineTo(0, size.height - curveHeight);
    path.quadraticBezierTo(
        size.width / 2, size.height,
        size.width, size.height - curveHeight
    );
    path.lineTo(size.width, 0);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Back button positioned properly
          Container(
            decoration: BoxDecoration(
              color: Color(0xFF0B7F40),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () {
                Navigator.pop(context);
              },
            ),
          ),

          // Centered title
          Expanded(
            child: Align(
              alignment: Alignment.center,
              child: Text(
                'Categories',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          // Notification icon positioned properly
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => NotificationsPage()),
                );
              },
              child: Container(
                padding: EdgeInsets.all(8),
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
              categoryName: group[0],
              categoriesToShow: group,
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
        Row(
          children: [
            Expanded(
              child: Container(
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
            ),
            SizedBox(width: 8),
            GestureDetector(
              onTap:(){},
              child: Image.asset(
                'assets/images/filter.png', // Your image path
                width: 45, // Adjust size as needed
                height: 45,
              ),
            )
          ],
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

class FarmersSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Our Farmers',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => FarmersListingPage()),
                );
              },
              child: Text(
                'See all',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF9EF84A),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        TopFarmersPreview(),
      ],
    );
  }
}

class TopFarmersPreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .where('userType', isEqualTo: 'farmer')
          .limit(4)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(child: Text('No farmers found', style: TextStyle(color: Colors.white)));
        }

        final farmers = snapshot.data!.docs;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: farmers.map((farmer) {
              return Padding(
                padding: EdgeInsets.only(right: 16),
                child: FarmerAvatar(
                  farmerId: farmer.id,
                  name: '${farmer['firstName']} ${farmer['lastName']}',
                  imageUrl: farmer['photoUrl'] ?? '',
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class CategoryCard extends StatelessWidget {
  final String categoryName;
  final String imagePath;

  const CategoryCard({
    required this.categoryName,
    required this.imagePath,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GrainsAndLegumesPage(categoryName: categoryName),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Color(0xFF0B7F40)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Image takes 80% of the height
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: Container(
                height: 120, // 80% of approximately 120 total height
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all( Radius.circular(14)),
                  image: DecorationImage(
                    image: AssetImage(imagePath),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            // Text takes 20% of the height
            Container(
              height: 25, // 20% of approximately 120 total height
              padding: EdgeInsets.all(4),
              child: Center(
                child: Text(
                  categoryName,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0B7F40),
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),

      ],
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
      width: MediaQuery.of(context).size.width * 0.8, // Exact same width as MarketPage
      decoration: BoxDecoration(
        color: Color(0xFF042E22), // Exact same color as MarketPage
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

class CategoryGrid extends StatelessWidget {
  final List<Map<String, String>> categories;

  const CategoryGrid({required this.categories});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        return CategoryCard(
          categoryName: categories[index]['name']!,
          imagePath: categories[index]['image']!,
        );
      },
    );
  }
}

// FarmerAvatar widget (assuming it exists in your farmers.dart file)
// If not, you'll need to import it or define it here