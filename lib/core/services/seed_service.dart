import 'package:cloud_firestore/cloud_firestore.dart';

// One-tap sample menu for demos and testing.
//
// Writes 5 categories and 20 products with ready image links into
// Firestore. It uses fixed document ids, so running it more than once
// just overwrites the same documents: it never duplicates anything.
class SeedService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const List<Map<String, Object>> _categories = [
    {
      'id': 'cat_bakery',
      'name': 'Bakery',
      'description': 'Fresh from the oven, every morning.',
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/65/Breads_on_Oak_Chocolate_Croissant_Sliced.JPG/960px-Breads_on_Oak_Chocolate_Croissant_Sliced.JPG',
      'badge': 'Fresh',
      'sortOrder': 1,
    },
    {
      'id': 'cat_sandwiches',
      'name': 'Sandwiches',
      'description': 'Egyptian classics and breakfast favorites.',
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3e/Cheese_on_toast-11.jpg/960px-Cheese_on_toast-11.jpg',
      'badge': 'Popular',
      'sortOrder': 2,
    },
    {
      'id': 'cat_sweets',
      'name': 'Sweets',
      'description': 'Something sweet for your morning.',
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/40/Foodiesfeed.com_pouring-honey-on-pancakes-with-walnuts.jpg/960px-Foodiesfeed.com_pouring-honey-on-pancakes-with-walnuts.jpg',
      'badge': 'Sweet',
      'sortOrder': 3,
    },
    {
      'id': 'cat_drinks',
      'name': 'Drinks',
      'description': 'Coffee, tea and fresh juices.',
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d6/Cappuccino_with_latte_art_on_Coffee_Right_in_Brno%2C_Brno-City_District.jpg/960px-Cappuccino_with_latte_art_on_Coffee_Right_in_Brno%2C_Brno-City_District.jpg',
      'badge': '',
      'sortOrder': 4,
    },
    {
      'id': 'cat_healthy',
      'name': 'Healthy Meals',
      'description': 'Light and energizing starts.',
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b3/Muesli%2C_Fresh_Fruit%2C_Honey_%26_Yogurt_%289646801012%29.jpg/960px-Muesli%2C_Fresh_Fruit%2C_Honey_%26_Yogurt_%289646801012%29.jpg',
      'badge': 'Healthy',
      'sortOrder': 5,
    },
  ];

  static const List<Map<String, Object>> _products = [
    {
      'id': 'prod_croissant',
      'name': 'Butter Croissant',
      'description': 'Flaky, buttery and baked fresh every morning.',
      'price': 35.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/28/2018_01_Croissant_IMG_0685.JPG/960px-2018_01_Croissant_IMG_0685.JPG',
      'categoryId': 'cat_bakery',
      'subCategory': 'Bakery',
    },
    {
      'id': 'prod_feteer',
      'name': 'Feteer Meshaltet',
      'description': 'Traditional Egyptian layered pastry, served warm.',
      'price': 60.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/26/Egyptian-food-16.jpg/960px-Egyptian-food-16.jpg',
      'categoryId': 'cat_bakery',
      'subCategory': 'Bakery',
    },
    {
      'id': 'prod_mini_pizza',
      'name': 'Mini Pizza',
      'description': 'Soft mini pizza with cheese and olives.',
      'price': 45.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7b/Caprese_Mini_Pizza_with_green_salad.jpg/960px-Caprese_Mini_Pizza_with_green_salad.jpg',
      'categoryId': 'cat_bakery',
      'subCategory': 'Bakery',
    },
    {
      'id': 'prod_sambousek',
      'name': 'Cheese Sambousek',
      'description': 'Crispy pastry stuffed with melted cheese.',
      'price': 25.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/ff/Indian_Samosa_by_clumsy_home_chef.jpg/960px-Indian_Samosa_by_clumsy_home_chef.jpg',
      'categoryId': 'cat_bakery',
      'subCategory': 'Bakery',
    },
    {
      'id': 'prod_pancakes',
      'name': 'Pancakes with Honey',
      'description': 'Fluffy pancakes topped with honey and walnuts.',
      'price': 70.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/40/Foodiesfeed.com_pouring-honey-on-pancakes-with-walnuts.jpg/960px-Foodiesfeed.com_pouring-honey-on-pancakes-with-walnuts.jpg',
      'categoryId': 'cat_sweets',
      'subCategory': 'Sweets',
    },
    {
      'id': 'prod_waffles',
      'name': 'Belgian Waffles',
      'description': 'Golden waffles, crispy outside and soft inside.',
      'price': 65.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/11/Belgian_Wafels_near_Manneke_Pis_-_panoramio.jpg/960px-Belgian_Wafels_near_Manneke_Pis_-_panoramio.jpg',
      'categoryId': 'cat_sweets',
      'subCategory': 'Sweets',
    },
    {
      'id': 'prod_donut',
      'name': 'Chocolate Donut',
      'description': 'Soft donut with a rich chocolate glaze.',
      'price': 30.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/97/Chocolate-Cake-Donut.jpg/960px-Chocolate-Cake-Donut.jpg',
      'categoryId': 'cat_sweets',
      'subCategory': 'Sweets',
    },
    {
      'id': 'prod_kunafa',
      'name': 'Kunafa',
      'description': 'Classic kunafa with a sweet syrup drizzle.',
      'price': 55.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f8/Knafeh_From_Yaffa_Knafeh.jpg/960px-Knafeh_From_Yaffa_Knafeh.jpg',
      'categoryId': 'cat_sweets',
      'subCategory': 'Sweets',
    },
    {
      'id': 'prod_turkish_coffee',
      'name': 'Turkish Coffee',
      'description': 'Rich and foamy, made the traditional way.',
      'price': 25.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ec/20231220_una_tazza_di_bokeh_PD103944.jpg/960px-20231220_una_tazza_di_bokeh_PD103944.jpg',
      'categoryId': 'cat_drinks',
      'subCategory': 'Hot Drinks',
    },
    {
      'id': 'prod_cappuccino',
      'name': 'Cappuccino',
      'description': 'Espresso with steamed milk foam.',
      'price': 40.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1e/A-cup-of-cappuccino-coffee-dar-es-salaam-cafe.jpg/960px-A-cup-of-cappuccino-coffee-dar-es-salaam-cafe.jpg',
      'categoryId': 'cat_drinks',
      'subCategory': 'Hot Drinks',
    },
    {
      'id': 'prod_orange_juice',
      'name': 'Fresh Orange Juice',
      'description': 'Freshly squeezed every morning.',
      'price': 35.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/Fresh_Orange_Juice.jpg/960px-Fresh_Orange_Juice.jpg',
      'categoryId': 'cat_drinks',
      'subCategory': 'Cold Drinks',
    },
    {
      'id': 'prod_tea',
      'name': 'Black Tea',
      'description': 'Classic Egyptian black tea.',
      'price': 15.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6c/A_cup_of_black_tea_with_biscuits.jpg/960px-A_cup_of_black_tea_with_biscuits.jpg',
      'categoryId': 'cat_drinks',
      'subCategory': 'Hot Drinks',
    },
    {
      'id': 'prod_foul',
      'name': 'Foul Sandwich',
      'description': 'Egyptian fava beans with oil and lemon.',
      'price': 20.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f2/Breakfast_in_Cairo.jpg/960px-Breakfast_in_Cairo.jpg',
      'categoryId': 'cat_sandwiches',
      'subCategory': 'Oriental',
    },
    {
      'id': 'prod_falafel',
      'name': 'Falafel Sandwich',
      'description': 'Crispy taameya with tahini and salad.',
      'price': 25.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/01/A_falafel_platter_at_Agasi%2C_Lajpat_Nagar%2C_Delhi.jpg/960px-A_falafel_platter_at_Agasi%2C_Lajpat_Nagar%2C_Delhi.jpg',
      'categoryId': 'cat_sandwiches',
      'subCategory': 'Oriental',
    },
    {
      'id': 'prod_egg',
      'name': 'Egg Sandwich',
      'description': 'Fried eggs with your choice of cheese.',
      'price': 30.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a3/Cafe_Max_egg_on_toast_Russell_Street_Stroud_Gloucestershire_England_01.jpg/960px-Cafe_Max_egg_on_toast_Russell_Street_Stroud_Gloucestershire_England_01.jpg',
      'categoryId': 'cat_sandwiches',
      'subCategory': 'Classic',
    },
    {
      'id': 'prod_club',
      'name': 'Club Sandwich',
      'description': 'Triple layered with chicken, egg and veggies.',
      'price': 55.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1e/BK_Chicken_Club.JPG/960px-BK_Chicken_Club.JPG',
      'categoryId': 'cat_sandwiches',
      'subCategory': 'Classic',
    },
    {
      'id': 'prod_yogurt',
      'name': 'Yogurt Granola Bowl',
      'description': 'Greek yogurt with granola and fresh fruit.',
      'price': 50.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/31/2019-07-20_07_49_51_A_bowl_of_granola_in_milk_at_the_Marriott_Residence_Inn_on_Katy_Mills_Parkway_in_Katy%2C_Fort_Bend_County%2C_Texas.jpg/960px-2019-07-20_07_49_51_A_bowl_of_granola_in_milk_at_the_Marriott_Residence_Inn_on_Katy_Mills_Parkway_in_Katy%2C_Fort_Bend_County%2C_Texas.jpg',
      'categoryId': 'cat_healthy',
      'subCategory': 'Bowls',
    },
    {
      'id': 'prod_oatmeal',
      'name': 'Oatmeal with Berries',
      'description': 'Warm oats topped with berries and honey.',
      'price': 45.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/dc/Berries_n_oatmeal_mod.jpg/960px-Berries_n_oatmeal_mod.jpg',
      'categoryId': 'cat_healthy',
      'subCategory': 'Bowls',
    },
    {
      'id': 'prod_avocado',
      'name': 'Avocado Toast',
      'description': 'Sourdough toast with smashed avocado.',
      'price': 65.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0c/Avocado_%26_Smoked_Salmon_On_Sourdough_Toast_-_Amo_2026-02-04.jpg/960px-Avocado_%26_Smoked_Salmon_On_Sourdough_Toast_-_Amo_2026-02-04.jpg',
      'categoryId': 'cat_healthy',
      'subCategory': 'Toast',
    },
    {
      'id': 'prod_fruit_salad',
      'name': 'Fruit Salad',
      'description': 'Seasonal fruits, freshly cut.',
      'price': 40.0,
      'imageUrl':
          'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/96/Fruit_Salad_2.jpg/960px-Fruit_Salad_2.jpg',
      'categoryId': 'cat_healthy',
      'subCategory': 'Bowls',
    },
  ];

  // True when the sample menu looks already seeded.
  Future<bool> isSeeded() async {
    final document = await _firestore
        .collection('categories')
        .doc('cat_bakery')
        .get();

    return document.exists;
  }

  // Writes the sample categories and products. Safe to run again:
  // fixed ids mean the same documents get overwritten, not duplicated.
  Future<void> seedSampleMenu() async {
    final batch = _firestore.batch();

    for (final category in _categories) {
      final id = category['id'] as String;

      batch.set(_firestore.collection('categories').doc(id), {
        'name': category['name'],
        'description': category['description'],
        'imageUrl': category['imageUrl'],
        'badge': category['badge'],
        'isActive': true,
        'sortOrder': category['sortOrder'],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    for (final product in _products) {
      final id = product['id'] as String;

      batch.set(_firestore.collection('products').doc(id), {
        'name': product['name'],
        'description': product['description'],
        'price': product['price'],
        'imageUrl': product['imageUrl'],
        'categoryId': product['categoryId'],
        'subCategory': product['subCategory'],
        'isAvailable': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  // True when the demo orders look already added.
  Future<bool> hasDemoOrders() async {
    final document = await _firestore
        .collection('orders')
        .doc('demo_order_1')
        .get();

    return document.exists;
  }

  // Adds small delivered demo orders built from the available products,
  // so the smart combos have real-looking data to learn from. Fixed ids
  // mean re-running only updates the same orders, never duplicates them.
  // Returns a short message describing what happened.
  Future<String> seedDemoOrders() async {
    // Reads all products without a server-side filter, then prefers
    // the available ones. This stays correct even for older products
    // that are missing the isAvailable field.
    final snapshot = await _firestore.collection('products').get();

    final allProducts = snapshot.docs
        .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
        .where((product) => (product['name'] ?? '').toString().isNotEmpty)
        .toList();

    final available = allProducts
        .where((product) => product['isAvailable'] != false)
        .toList();

    final products = (available.length >= 2 ? available : allProducts)
        .take(3)
        .toList();

    if (products.length < 2) {
      return 'Add at least two products first, then try again.';
    }

    // Which products (by index) appear together in each demo order.
    // The repeats are on purpose: a pair must show up in several orders
    // before Apriori calls it a combo.
    final pairs = products.length > 2
        ? [
            [0, 1],
            [0, 1],
            [0, 2],
            [1, 2],
            [0, 1],
            [0, 2],
          ]
        : [
            [0, 1],
            [0, 1],
            [0, 1],
            [0, 1],
          ];

    final batch = _firestore.batch();

    for (var index = 0; index < pairs.length; index++) {
      final items = pairs[index].map((productIndex) {
        final product = products[productIndex];
        final price = (product['price'] as num?)?.toDouble() ?? 0.0;

        return <String, dynamic>{
          'productId': product['id'],
          'productName': product['name'],
          'description': product['description'] ?? '',
          'imageUrl': product['imageUrl'] ?? '',
          'price': price,
          'quantity': 1,
        };
      }).toList();

      final subtotal = items.fold<double>(
        0,
        (total, item) =>
            total + (item['price'] as double) * (item['quantity'] as int),
      );

      batch
          .set(_firestore.collection('orders').doc('demo_order_${index + 1}'), {
            'userId': 'demo_customer',
            'customerName': 'Demo Customer',
            'email': '',
            'phone': '',
            'address': 'Demo address',
            'items': items,
            'subtotal': subtotal,
            'total': subtotal,
            'paymentMethod': 'Cash on Delivery',
            'paymentStatus': 'paid',
            'status': 'delivered',
            'createdAt': FieldValue.serverTimestamp(),
          });
    }

    await batch.commit();

    final usedNames = products
        .map((product) => product['name'].toString())
        .join(', ');

    return 'Demo orders added using: $usedNames. Open Smart Meal Combos!';
  }
}
