import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    _database ??= await _initDB();
    return _database!;
  }

  /// Inicializa la base de datos
  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'nexa_data.db');

    return await openDatabase(
      path,
      version: 10,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Crea las tablas iniciales
  Future<void> _onCreate(Database db, int version) async {
    print('Creando estructura inicial SQLite...');

    // Borrar tablas antiguas si existen
    await db.execute('DROP TABLE IF EXISTS Menu;');
    await db.execute('DROP TABLE IF EXISTS Perfiles;');
    await db.execute('DROP TABLE IF EXISTS Usuario;');
    await db.execute('DROP TABLE IF EXISTS MenuFuncion;');
    await db.execute('DROP TABLE IF EXISTS Equipo;');
    await db.execute('DROP TABLE IF EXISTS EquipoUsuario;');
    await db.execute('DROP TABLE IF EXISTS Cliente;');
  
    // Tabla de menús
    await db.execute('''
      CREATE TABLE Menu (
        menu_id TEXT PRIMARY KEY,
        menu_nombre TEXT
      );
    ''');

    // Tabla de perfiles
    await db.execute('''
      CREATE TABLE Perfiles (
        perfil_id INTEGER PRIMARY KEY,
        perfil_nombre TEXT
      );
    ''');

    // Tabla de usuarios
    await db.execute('''
      CREATE TABLE Usuario (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        aus_id INTEGER DEFAULT 0,
        aus_nexa_cliente INTEGER,
        aus_nombre TEXT,
        aus_telefono TEXT,
        aus_correo TEXT,
        aus_login TEXT,
        aus_password TEXT,
        aus_habilitado INTEGER,
        aus_ocultar INTEGER,
        cliente_nombre TEXT,
        equipo_nombre TEXT,
        perfiles TEXT,
        id_perfiles TEXT,
        enviado INTEGER DEFAULT 0,
        actualizado INTEGER DEFAULT 0,       
        cliente_logo BLOB
      );
    ''');

    // Tabla de funciones de menú
    await db.execute('''
      CREATE TABLE MenuFuncion (
        amf_id INTEGER PRIMARY KEY,
        amf_id_menu INTEGER,
        amf_id_perfil INTEGER,
        amf_ver INTEGER,
        amf_crear_editar INTEGER,
        perfilfuncion_nombre TEXT,
        menufuncion_nombre TEXT,
        enviado INTEGER DEFAULT 0,
        actualizado INTEGER DEFAULT 0
      );
    ''');

    // Tabla de equipos (sincronizable)
    await db.execute('''
      CREATE TABLE Equipo (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        aeq_id INTEGER,
        aeq_cliente_nexa INTEGER,
        aeq_nombre TEXT,
        aeq_fecha_local TEXT,
        aeq_usuario INTEGER,
        enviado INTEGER DEFAULT 0,
        actualizado INTEGER DEFAULT 0
      );
    ''');

    // Relación equipo-usuario
    await db.execute('''
      CREATE TABLE EquipoUsuario (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        aea_id INTEGER,
        aea_id_equipo INTEGER,
        aea_id_usuario INTEGER,
        enviado INTEGER DEFAULT 0,
        eliminado INTEGER DEFAULT 0
      );
    ''');

    // Tabla de clientes
    await db.execute('''
      CREATE TABLE Cliente (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        acl_id INTEGER,
        acl_nexa_cliente INTEGER,
        acl_nombre TEXT,
        acl_direccion TEXT,
        acl_direccion_numero TEXT,
        acl_cobro TEXT,
        acl_fecha_pago TEXT,
        enviado INTEGER DEFAULT 0,
        actualizado INTEGER DEFAULT 0
      );
    ''');
  }

  /// Manejo de actualización de versión
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Actualización incremental para evitar pérdida de datos
    if (oldVersion < 8) {
      // Agregar columna 'enviado' a EquipoUsuario si no existe
      try {
        await db.execute('ALTER TABLE EquipoUsuario ADD COLUMN enviado INTEGER DEFAULT 0');
      } catch (e) {
        // Ignorar si ya existe o si la tabla aún no estaba creada en versiones previas
        print('Aviso onUpgrade EquipoUsuario.enviado: $e');
      }
    }
    if (oldVersion < 9) {
      // Agregar columna 'eliminado' a EquipoUsuario si no existe
      try {
        await db.execute('ALTER TABLE EquipoUsuario ADD COLUMN eliminado INTEGER DEFAULT 0');
      } catch (e) {
        print('Aviso onUpgrade EquipoUsuario.eliminado: $e');
      }
    }
    if (oldVersion < 10) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS Cliente (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            acl_id INTEGER,
            acl_nexa_cliente INTEGER,
            acl_nombre TEXT,
            acl_direccion TEXT,
            acl_direccion_numero TEXT,
            acl_cobro TEXT,
            acl_fecha_pago TEXT,
            enviado INTEGER DEFAULT 0,
            actualizado INTEGER DEFAULT 0
          );
        ''');
      } catch (e) {
        print('Aviso onUpgrade Cliente: $e');
      }
    }
  }

  /// Limpia todas las tablas
  Future<void> clearAllTables() async {
    final db = await database;
    await db.delete('Menu');
    await db.delete('Perfiles');
    await db.delete('Usuario', where: 'enviado = 1');
    await db.delete('MenuFuncion', where: 'enviado = 1');
    await db.delete('Equipo', where: 'enviado = 1');
    await db.delete('EquipoUsuario', where: 'enviado = 1');
    await db.delete('Cliente', where: 'enviado = 1');
  }

  /// Cierra conexión
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
