import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login.dart';

class DashboardScreen extends StatefulWidget {
  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String email = "";
  late Database _database;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _filteredItems = [];
  TextEditingController _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _initDatabase();
  }

  // Load Logged-in user
  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() => email = prefs.getString('email') ?? "");
  }

  // Logout
  Future<void> _logout() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
  }

  // Initialize SQLite database with new fields
  Future<void> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final dbFilePath = path.join(dbPath, 'ecommerce.db');

    _database = await openDatabase(
      dbFilePath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            company TEXT,
            model TEXT,
            price REAL,
            discount REAL,
            final_price REAL,
            image BLOB
          )
        ''');
      },
    );

    _loadItems();
  }

  // Load items
  Future<void> _loadItems() async {
    final data = await _database.query('items', limit: _items.length);
    setState(() {
      _items = data;
      _filteredItems = data;
    });
  }

  // Search
  void _searchItems(String query) {
    setState(() {
      _filteredItems = _items
          .where((item) =>
      item['company'].toString().toLowerCase().contains(query.toLowerCase()) ||
          item['model'].toString().toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  // Add/Edit Item
  Future<void> _addOrEditItem({Map<String, dynamic>? existingItem}) async {
    TextEditingController companyController =
    TextEditingController(text: existingItem?['company'] ?? 'Grocery');
    TextEditingController modelController =
    TextEditingController(text: existingItem?['model'] ?? '');
    TextEditingController priceController =
    TextEditingController(text: existingItem?['price']?.toString() ?? '');
    TextEditingController discountController =
    TextEditingController(text: existingItem?['discount']?.toString() ?? '');
    Uint8List? imageBytes = existingItem?['image'];
    File? imageFile;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) => AlertDialog(
          title: Text(existingItem == null ? 'Add Product' : 'Edit Product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () async {
                    final XFile? pickedFile =
                    await _picker.pickImage(source: ImageSource.gallery);
                    if (pickedFile != null) {
                      imageFile = File(pickedFile.path);
                      imageBytes = await imageFile!.readAsBytes();
                      setStateDialog(() {}); // Update preview in dialog
                    }
                  },
                  child: imageBytes == null
                      ? CircleAvatar(
                    backgroundColor: Colors.blue,
                    radius: 50,
                    child: Icon(Icons.image, color: Colors.white),
                  )
                      : CircleAvatar(
                    radius: 50,
                    backgroundImage: MemoryImage(imageBytes!),
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: companyController,
                  decoration: InputDecoration(labelText: 'Company Name'),
                ),
                TextField(
                  controller: modelController,
                  decoration: InputDecoration(labelText: 'Model Name'),
                ),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Price'),
                ),
                TextField(
                  controller: discountController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'Discount (%)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                String company = companyController.text.trim();
                String model = modelController.text.trim();
                double? price = double.tryParse(priceController.text.trim());
                double? discount =
                double.tryParse(discountController.text.trim());

                if (company.isEmpty ||
                    model.isEmpty ||
                    price == null ||
                    discount == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Please fill all fields')),
                  );
                  return;
                }

                double finalPrice = price - (price * discount / 100);

                Map<String, dynamic> item = {
                  'company': company,
                  'model': model,
                  'price': price,
                  'discount': discount,
                  'final_price': finalPrice,
                  'image': imageBytes,
                };

                if (existingItem == null) {
                  await _database.insert('items', item);
                } else {
                  await _database.update(
                    'items',
                    item,
                    where: 'id = ?',
                    whereArgs: [existingItem['id']],
                  );
                }

                Navigator.pop(dialogContext);
                _loadItems();
              },
              child: Text(existingItem == null ? 'Add' : 'Update'),
            ),
          ],
        ),
      ),
    );
  }

  // Delete
  Future<void> _deleteItem(int id) async {
    await _database.delete('items', where: 'id = ?', whereArgs: [id]);
    _loadItems();
  }

  // UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Dashboard'),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(onPressed: _logout, icon: Icon(Icons.logout)),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(100),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  "Welcome, $email 👋",
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextField(
                  controller: _searchController,
                  onChanged: _searchItems,
                  decoration: InputDecoration(
                    hintText: 'Search by company or model...',
                    prefixIcon: Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _filteredItems.isEmpty
          ? Center(child: Text('No items found'))
          : ListView.builder(
        itemCount: _filteredItems.length,
        itemBuilder: (context, index) {
          final item = _filteredItems[index];
          return Card(
            margin: EdgeInsets.all(8),
            child: ListTile(
              leading: item['image'] != null
                  ? CircleAvatar(
                backgroundImage: MemoryImage(item['image']),
                radius: 28,
              )
                  : CircleAvatar(
                backgroundColor: Colors.blue,
                radius: 28,
                child: Icon(Icons.image, color: Colors.white),
              ),
              title: Text(item['company'] + " — " + item['model']),
              subtitle: Text(
                  'Price: ₹${item['price'].toStringAsFixed(2)} | Discount: ${item['discount']}% | Final: ₹${item['final_price'].toStringAsFixed(2)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit, color: Colors.orange),
                    onPressed: () => _addOrEditItem(existingItem: item),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteItem(item['id']),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEditItem(),
        backgroundColor: Colors.blue,
        child: Icon(Icons.add),
      ),
    );
  }
}
