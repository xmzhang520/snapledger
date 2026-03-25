import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/receipt.dart';

class DatabaseService {
  static Database? _db;

  static Future<Database> _getDb() async {
    _db ??= await openDatabase(
      join(await getDatabasesPath(), 'snapledger.db'),
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE receipts (
          id TEXT PRIMARY KEY,
          date TEXT NOT NULL,
          vendor TEXT NOT NULL,
          amount REAL NOT NULL,
          category TEXT NOT NULL,
          currency TEXT NOT NULL,
          filename TEXT NOT NULL,
          notes TEXT
        )
      '''),
    );
    return _db!;
  }

  static Future<void> insert(Receipt r) async {
    final db = await _getDb();
    await db.insert('receipts', r.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<Receipt>> getAll() async {
    final db = await _getDb();
    final rows = await db.query('receipts', orderBy: 'date DESC');
    return rows.map(Receipt.fromMap).toList();
  }

  static Future<void> delete(String id) async {
    final db = await _getDb();
    await db.delete('receipts', where: 'id = ?', whereArgs: [id]);
  }
}
