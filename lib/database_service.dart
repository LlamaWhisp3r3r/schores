// ============================================================
// database_service.dart
// Singleton wrapper around sqflite.
//
// Tables:
//   settings        – single-row application settings
//   assigned_chores – generated chore assignments per period
//
// All DB interaction in the app goes through this class so
// future schema changes only touch one file.
// ============================================================

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '/chore_models.dart';

class DatabaseService {
  // Private singleton constructor
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static Database? _db;

  // ---- Schema version – bump when adding columns ----
  static const int _dbVersion = 1;
  static const String _dbName = 'shores.db';

  // ---- Table & column constants ----
  static const String _tableSettings = 'settings';
  static const String _tableAssignedChores = 'assigned_chores';

  // ------------------------------------
  // Initialisation
  // ------------------------------------

  /// Returns the open database, initialising it on first call.
  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Create all tables on first run.
  Future<void> _onCreate(Database db, int version) async {
    // Settings table – always exactly one row (id = 1).
    await db.execute('''
      CREATE TABLE $_tableSettings (
        id                      INTEGER PRIMARY KEY,
        people                  TEXT    NOT NULL DEFAULT 'Me',
        timezone                TEXT    NOT NULL DEFAULT 'UTC',
        enable_reminders        INTEGER NOT NULL DEFAULT 1,
        reminder_hour           INTEGER NOT NULL DEFAULT 8,
        reminder_minute         INTEGER NOT NULL DEFAULT 0,
        enable_background_running INTEGER NOT NULL DEFAULT 1,
        daily_chores            TEXT,
        weekly_chores           TEXT,
        monthly_chores          TEXT,
        quarterly_chores        TEXT,
        bi_yearly_chores        TEXT,
        yearly_chores           TEXT
      )
    ''');

    // Assigned chores table – one row per generated assignment.
    await db.execute('''
      CREATE TABLE $_tableAssignedChores (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        name         TEXT    NOT NULL,
        frequency    TEXT    NOT NULL,
        assigned_to  TEXT    NOT NULL,
        period_start TEXT    NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Insert default settings row so we can always UPDATE rather than
    // checking INSERT vs UPDATE at the call site.
    await db.insert(_tableSettings, AppSettings().toMap()..['id'] = 1);
  }

  /// Handle schema migrations in future versions.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Example migration pattern – add columns here as schema evolves:
    // if (oldVersion < 2) { await db.execute('ALTER TABLE ...'); }
  }

  // ------------------------------------
  // Settings CRUD
  // ------------------------------------

  /// Load settings from the single settings row.
  Future<AppSettings> loadSettings() async {
    final db = await database;
    final rows = await db.query(_tableSettings, where: 'id = 1');
    if (rows.isEmpty) {
      // Safety net: re-insert defaults if row was accidentally deleted.
      final defaults = AppSettings();
      await db.insert(_tableSettings, defaults.toMap()..['id'] = 1);
      return defaults;
    }
    return AppSettings.fromMap(rows.first);
  }

  /// Persist the settings object.  Always updates row id = 1.
  Future<void> saveSettings(AppSettings settings) async {
    final db = await database;
    await db.update(
      _tableSettings,
      settings.toMap(),
      where: 'id = 1',
    );
  }

  // ------------------------------------
  // Assigned Chores CRUD
  // ------------------------------------

  /// Insert a list of newly generated chore assignments.
  Future<void> insertAssignedChores(List<AssignedChore> chores) async {
    final db = await database;
    final batch = db.batch();
    for (final chore in chores) {
      batch.insert(
        _tableAssignedChores,
        chore.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Fetch all assigned chores for a given frequency and period start date.
  /// The period start is matched by DATE string to avoid time-of-day mismatches.
  Future<List<AssignedChore>> getChoresForPeriod(
    ChoreFrequency frequency,
    DateTime periodStart,
  ) async {
    final db = await database;
    // We store ISO strings; match by the date prefix (first 10 chars).
    final datePrefix = periodStart.toIso8601String().substring(0, 10);
    final rows = await db.query(
      _tableAssignedChores,
      where: "frequency = ? AND period_start LIKE ?",
      whereArgs: [frequency.dbValue, '$datePrefix%'],
      orderBy: 'assigned_to ASC, name ASC',
    );
    return rows.map(AssignedChore.fromMap).toList();
  }

  /// Mark a specific assigned chore as completed / uncompleted.
  Future<void> updateChoreCompletion(int choreId, bool isCompleted) async {
    final db = await database;
    await db.update(
      _tableAssignedChores,
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [choreId],
    );
  }

  /// Check whether chores have already been generated for a period.
  /// Used by the scheduler to avoid duplicate generation.
  Future<bool> choresExistForPeriod(
    ChoreFrequency frequency,
    DateTime periodStart,
  ) async {
    final db = await database;
    final datePrefix = periodStart.toIso8601String().substring(0, 10);
    final count = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM $_tableAssignedChores "
      "WHERE frequency = ? AND period_start LIKE ?",
      [frequency.dbValue, '$datePrefix%'],
    ));
    return (count ?? 0) > 0;
  }

  /// Delete all assigned chores for a period (e.g. to regenerate).
  Future<void> deleteChoresForPeriod(
    ChoreFrequency frequency,
    DateTime periodStart,
  ) async {
    final db = await database;
    final datePrefix = periodStart.toIso8601String().substring(0, 10);
    await db.delete(
      _tableAssignedChores,
      where: "frequency = ? AND period_start LIKE ?",
      whereArgs: [frequency.dbValue, '$datePrefix%'],
    );
  }

  /// Close the database – call on app disposal if needed.
  Future<void> close() async {
    final db = _db;
    if (db != null) {
      await db.close();
      _db = null;
    }
  }
}
