import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelperVisit {
  static final DatabaseHelperVisit _instance = DatabaseHelperVisit._internal();
  static Database? _database;

  factory DatabaseHelperVisit() {
    return _instance;
  }

  DatabaseHelperVisit._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'customer_visit.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cust_id TEXT,
        customer_name TEXT,
        customer_contact TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE visits(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cust_id TEXT,
        lati TEXT,
        longi TEXT,
        user_id TEXT,
        timestamp DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    ''');
  }

  Future<void> insertCustomers(List<dynamic> customers) async {
    final db = await database;
    for (var customer in customers) {
      await db.insert(
        'customers',
        {
          'cust_id': customer['cust_id'],
          'customer_name': customer['customer_name'],
          'customer_contact': customer['customer_contact'],
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getCustomers() async {
    final db = await database;
    return await db.query('customers');
  }

  Future<void> insertVisit(Map<String, dynamic> visitData) async {
    final db = await database;
    await db.insert('visits', visitData);
  }

  Future<List<Map<String, dynamic>>> getVisits() async {
    final db = await database;
    return await db.query('visits');
  }

  Future<void> deleteVisit(int id) async {
    final db = await database;
    await db.delete('visits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAllVisits() async {
    final db = await database;
    await db.delete('visits');
  }

  Future<void> syncVisits(List<Map<String, dynamic>> visits) async {
    final db = await database;
    for (var visit in visits) {
      await db.insert('visits', visit,
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
