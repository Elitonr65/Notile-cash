import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/helpers.dart';
import 'package:file_saver/file_saver.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

class BackupRestoreResult {
  final Map<String, int> counts;
  final String safetyBackupPath;

  const BackupRestoreResult({
    required this.counts,
    required this.safetyBackupPath,
  });
}

class DatabaseBackupService {
  static const int _databaseVersion = AppDatabase.schemaVersion;
  static const int _maxDatabaseBytes = 100 * 1024 * 1024;
  static const int maxEncryptedBackupBytes = 150 * 1024 * 1024;

  static const String _format = 'NOTILE_CASH_BACKUP';
  static const String _kdfName = 'argon2id-m64-t3-p2';
  static const String _cipherName = 'AES-256-GCM';
  static const String _aadV5 = 'NOTILE_CASH_BACKUP|FORMAT_1|DB_5';
  static const String _aadV6 = 'NOTILE_CASH_BACKUP|FORMAT_1|DB_6';
  static const String _aadV7 = 'NOTILE_CASH_BACKUP|FORMAT_1|DB_7';

  static final Argon2id _kdf = Argon2id(
    memory: 64 * 1000,
    parallelism: 2,
    iterations: 3,
    hashLength: 32,
  );

  static final AesGcm _cipher = AesGcm.with256bits();

  static const Map<String, List<String>> _requiredColumns = {
    'orders': [
      'id',
      'order_number',
      'code',
      'amount_cents',
      'created_at',
      'order_date',
      'status',
      'launched_at',
      'notes',
    ],
    'bonuses': [
      'id',
      'description',
      'amount_cents',
      'category',
      'created_at',
      'notes',
      'order_id',
    ],
    'rewards': ['id', 'description', 'amount_cents', 'created_at', 'notes'],
    'withdrawals': ['id', 'amount_cents', 'created_at', 'notes'],
    'financial_goals': [
      'id',
      'daily_goal_cents',
      'weekly_goal_cents',
      'monthly_goal_cents',
      'weekly_goal_mode',
      'monthly_goal_mode',
      'updated_at',
    ],
    'order_events': [
      'id',
      'order_id',
      'event_type',
      'previous_status',
      'new_status',
      'occurred_at',
      'description',
    ],
    'work_schedule_settings': ['id', 'working_weekdays', 'updated_at'],
    'workday_overrides': [
      'date_key',
      'is_working_day',
      'holiday_name',
      'holiday_confirmed',
      'note',
      'updated_at',
    ],
  };

  void _validatePassword(String password) {
    if (password.trim().length < 10) {
      throw ArgumentError(
        'A senha do backup deve ter pelo menos 10 caracteres.',
      );
    }
  }

  Future<void> _checkpoint(Database db) async {
    final rows = await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');

    if (rows.isEmpty) return;

    final busy = (rows.first['busy'] as num?)?.toInt() ?? 0;

    if (busy != 0) {
      throw StateError(
        'O banco está ocupado. Não foi possível concluir o checkpoint SQLite.',
      );
    }
  }

  Future<Map<String, int>> _validateDatabase(Database db) async {
    final versionRows = await db.rawQuery('PRAGMA user_version');

    if (versionRows.isEmpty) {
      throw const FormatException(
        'Não foi possível identificar a versão do banco.',
      );
    }

    final version = (versionRows.first.values.first as num).toInt();

    if (version != _databaseVersion) {
      throw FormatException(
        'Versão SQLite incompatível. Esperada: $_databaseVersion. Encontrada: $version.',
      );
    }

    final integrityRows = await db.rawQuery('PRAGMA integrity_check');

    if (integrityRows.length != 1 ||
        integrityRows.first.values.first.toString().toLowerCase() != 'ok') {
      throw const FormatException(
        'O banco de dados não passou na verificação de integridade.',
      );
    }

    final foreignKeyErrors = await db.rawQuery('PRAGMA foreign_key_check');
    if (foreignKeyErrors.isNotEmpty) {
      throw const FormatException(
        'O banco contém vínculos entre tabelas inconsistentes.',
      );
    }

    final tableRows = await db.rawQuery('''
      SELECT name
      FROM sqlite_master
      WHERE type = 'table'
        AND name NOT LIKE 'sqlite_%'
        AND name <> 'android_metadata'
      ''');

    final tableNames = tableRows
        .map((row) => row['name']?.toString() ?? '')
        .toSet();

    final expectedTables = _requiredColumns.keys.toList()..sort();
    final actualTables = tableNames.toList()..sort();

    final missingTables = expectedTables
        .where((name) => !tableNames.contains(name))
        .toList();

    final unexpectedTables = actualTables
        .where((name) => !_requiredColumns.containsKey(name))
        .toList();

    if (missingTables.isNotEmpty || unexpectedTables.isNotEmpty) {
      throw FormatException(
        'Estrutura de tabelas incompatível com o NOTILE CASH. '
        'Esperadas: $expectedTables. '
        'Encontradas: $actualTables. '
        'Ausentes: $missingTables. '
        'Extras: $unexpectedTables.',
      );
    }

    final unsafeObjects = await db.rawQuery('''
      SELECT name
      FROM sqlite_master
      WHERE type IN ('trigger', 'view')
      ''');

    if (unsafeObjects.isNotEmpty) {
      throw const FormatException(
        'O banco contém objetos SQLite não reconhecidos.',
      );
    }

    for (final entry in _requiredColumns.entries) {
      final columnRows = await db.rawQuery('PRAGMA table_info("${entry.key}")');

      final columnNames = columnRows
          .map((row) => row['name']?.toString() ?? '')
          .toSet();

      if (!columnNames.containsAll(entry.value)) {
        throw FormatException('A tabela ${entry.key} possui colunas ausentes.');
      }
    }

    Future<int> countRows(String table) async {
      final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM "$table"');

      return (rows.first['total'] as num).toInt();
    }

    return {
      'orders': await countRows('orders'),
      'bonuses': await countRows('bonuses'),
      'rewards': await countRows('rewards'),
      'withdrawals': await countRows('withdrawals'),
      'order_events': await countRows('order_events'),
      'financial_goals': await countRows('financial_goals'),
      'work_schedule_settings': await countRows('work_schedule_settings'),
      'workday_overrides': await countRows('workday_overrides'),
    };
  }

  Future<Uint8List> _encryptDatabase(
    Uint8List plainBytes,
    String password,
  ) async {
    final salt = randomBytes(16);

    final key = await _kdf.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );

    final box = await _cipher.encrypt(
      plainBytes,
      secretKey: key,
      aad: utf8.encode(_aadV7),
    );

    final envelope = <String, Object>{
      'format': _format,
      'formatVersion': 1,
      'databaseVersion': _databaseVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'kdf': _kdfName,
      'cipher': _cipherName,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'ciphertext': base64Encode(box.cipherText),
    };

    return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
  }

  Future<Uint8List> _decryptDatabase(
    Uint8List encryptedBytes,
    String password,
  ) async {
    _validatePassword(password);

    if (encryptedBytes.isEmpty ||
        encryptedBytes.length > maxEncryptedBackupBytes) {
      throw const FormatException(
        'Arquivo de backup vazio ou acima do limite permitido.',
      );
    }

    final decoded = jsonDecode(utf8.decode(encryptedBytes));

    if (decoded is! Map) {
      throw const FormatException('Formato de backup invalido.');
    }

    final envelope = Map<String, dynamic>.from(decoded);

    final databaseVersion = (envelope['databaseVersion'] as num?)?.toInt();

    if (envelope['format'] != _format ||
        envelope['formatVersion'] != 1 ||
        (databaseVersion != 5 &&
            databaseVersion != 6 &&
            databaseVersion != 7) ||
        envelope['kdf'] != _kdfName ||
        envelope['cipher'] != _cipherName) {
      throw const FormatException(
        'Este arquivo não é um backup compatível do NOTILE CASH.',
      );
    }

    final salt = base64Decode(envelope['salt'] as String);
    final nonce = base64Decode(envelope['nonce'] as String);
    final mac = base64Decode(envelope['mac'] as String);
    final ciphertext = base64Decode(envelope['ciphertext'] as String);

    if (salt.length != 16 || nonce.length != 12 || mac.length != 16) {
      throw const FormatException(
        'Os parâmetros criptográficos do arquivo são inválidos.',
      );
    }

    final key = await _kdf.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );

    final box = SecretBox(ciphertext, nonce: nonce, mac: Mac(mac));

    late final List<int> plainBytes;

    try {
      plainBytes = await _cipher.decrypt(
        box,
        secretKey: key,
        aad: utf8.encode(
          databaseVersion == 5
              ? _aadV5
              : databaseVersion == 6
              ? _aadV6
              : _aadV7,
        ),
      );
    } catch (_) {
      throw const FormatException(
        'Senha incorreta ou arquivo de backup danificado.',
      );
    }

    if (plainBytes.length < 100 || plainBytes.length > _maxDatabaseBytes) {
      throw const FormatException(
        'O conteúdo do backup possui tamanho inválido.',
      );
    }

    const sqliteHeader = 'SQLite format 3\u0000';
    final expectedHeader = ascii.encode(sqliteHeader);

    for (var i = 0; i < expectedHeader.length; i++) {
      if (plainBytes[i] != expectedHeader[i]) {
        throw const FormatException(
          'O arquivo descriptografado não é um banco SQLite válido.',
        );
      }
    }

    return Uint8List.fromList(plainBytes);
  }

  Future<String?> createEncryptedBackup({required String password}) async {
    _validatePassword(password);

    final db = await AppDatabase.instance.database;

    await _validateDatabase(db);
    await _checkpoint(db);

    final dbPath = db.path;
    final tempDir = await Directory.systemTemp.createTemp(
      'notile_cash_backup_',
    );

    final snapshot = File(p.join(tempDir.path, 'notile_cash_snapshot.db'));

    await AppDatabase.instance.close();

    try {
      await File(dbPath).copy(snapshot.path);

      final fileLength = await snapshot.length();

      if (fileLength <= 0 || fileLength > _maxDatabaseBytes) {
        throw const FormatException(
          'O banco atual excede o limite permitido para backup.',
        );
      }

      final plainBytes = await snapshot.readAsBytes();

      final encryptedBytes = await _encryptDatabase(plainBytes, password);

      final savedPath = await FileSaver.instance.saveAs(
        name:
            'NOTILE_CASH_BACKUP_${DateTime.now().toIso8601String().replaceAll(':', '-')}',
        bytes: encryptedBytes,
        fileExtension: 'ntcbackup',
        mimeType: MimeType.other,
      );

      return savedPath;
    } finally {
      try {
        await AppDatabase.instance.database;
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    }
  }

  Future<BackupRestoreResult?> restoreEncryptedBackup({
    required Uint8List encryptedBytes,
    required String password,
    required Future<bool> Function(Map<String, int> counts) confirmRestore,
  }) async {
    final plainBytes = await _decryptDatabase(encryptedBytes, password);

    final tempDir = await Directory.systemTemp.createTemp(
      'notile_cash_restore_',
    );

    final candidate = File(p.join(tempDir.path, 'candidate.db'));

    try {
      await candidate.writeAsBytes(plainBytes, flush: true);

      final candidateCounts = await _validateCandidate(candidate);

      final confirmed = await confirmRestore(candidateCounts);

      if (!confirmed) return null;

      final currentDb = await AppDatabase.instance.database;

      await _validateDatabase(currentDb);
      await _checkpoint(currentDb);

      final dbPath = currentDb.path;
      final liveFile = File(dbPath);

      if (!await liveFile.exists()) {
        throw const FileSystemException(
          'Banco atual não encontrado. Restauração cancelada.',
        );
      }

      final time = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');

      final safetyBackup = File('$dbPath.pre_restore_$time.bak');

      await AppDatabase.instance.close();

      try {
        // A cópia de segurança interna é criada antes
        // de qualquer substituição do banco ativo.
        await liveFile.copy(safetyBackup.path);

        try {
          await _removeSidecars(dbPath);

          await candidate.copy(dbPath);

          final restoredDb = await AppDatabase.instance.database;

          final restoredCounts = await _validateDatabase(restoredDb);

          if (!_sameCounts(candidateCounts, restoredCounts)) {
            throw const FormatException(
              'A verificação após a restauração encontrou divergências.',
            );
          }

          return BackupRestoreResult(
            counts: restoredCounts,
            safetyBackupPath: safetyBackup.path,
          );
        } catch (restoreError) {
          // Tentativa automatica de voltar ao banco anterior.
          try {
            await AppDatabase.instance.close();
            await _removeSidecars(dbPath);

            if (await liveFile.exists()) {
              await liveFile.delete();
            }

            await safetyBackup.copy(dbPath);

            final rollbackDb = await AppDatabase.instance.database;

            await _validateDatabase(rollbackDb);
          } catch (rollbackError) {
            throw StateError(
              'A restauração falhou e o retorno automático também falhou. '
              'A cópia interna anterior permanece em: ${safetyBackup.path}. '
              'Erro da restauração: $restoreError. '
              'Erro do retorno: $rollbackError',
            );
          }

          rethrow;
        }
      } finally {
        // Garante que a aplicação tente reabrir o banco.
        try {
          await AppDatabase.instance.database;
        } catch (_) {
          // A exceção original deve continuar visível.
        }
      }
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  }

  Future<Map<String, int>> _validateCandidate(File candidate) async {
    await AppDatabase.upgradeDatabaseFileToLatest(candidate.path);

    final db = await openDatabase(
      candidate.path,
      readOnly: true,
      singleInstance: false,
    );

    try {
      return await _validateDatabase(db);
    } finally {
      await db.close();
    }
  }

  bool _sameCounts(Map<String, int> first, Map<String, int> second) {
    for (final key in first.keys) {
      if (first[key] != second[key]) return false;
    }

    return first.length == second.length;
  }

  Future<void> _removeSidecars(String dbPath) async {
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sidecar = File('$dbPath$suffix');

      if (await sidecar.exists()) {
        await sidecar.delete();
      }
    }
  }
}
