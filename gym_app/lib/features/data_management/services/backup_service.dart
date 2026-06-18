import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:gym_app/core/storage/app_storage_keys.dart';
import 'package:gym_app/core/storage/local_storage_service.dart';
import 'package:gym_app/features/workout_state/state/workout_state.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class BackupService {
  static const int backupVersion = 1;

  static Future<File> exportBackup() async {
    final rawData = LocalStorageService.read(AppStorageKeys.workoutState);

    final Map<String, dynamic> backup = {
      'version': backupVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'app': 'gym_app',
      'data': rawData ?? {},
    };

    final String encoded = const JsonEncoder.withIndent('  ').convert(backup);

    final Directory directory = await getTemporaryDirectory();
    final String date = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;

    final File file = File('${directory.path}/gym_backup_$date.json');
    await file.writeAsString(encoded);

    return file;
  }

  static Future<void> shareBackupFile(File file) async {
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Gym App Backup',
      text: 'Gym App backup file',
    );
  }

  static Future<bool> importBackup() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      allowMultiple: false,
    );

    if (result == null || result.files.single.path == null) {
      return false;
    }

    final File file = File(result.files.single.path!);
    final String content = await file.readAsString();

    final dynamic decoded = jsonDecode(content);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid backup file.');
    }

    if (decoded['version'] != backupVersion) {
      throw Exception('Unsupported backup version.');
    }

    final dynamic data = decoded['data'];

    if (data is! Map) {
      throw Exception('Invalid backup data.');
    }

    final WorkoutState restoredState = WorkoutState.fromMap(data);

    await LocalStorageService.write(
      AppStorageKeys.workoutState,
      restoredState.toMap(),
    );

    return true;
  }
}
