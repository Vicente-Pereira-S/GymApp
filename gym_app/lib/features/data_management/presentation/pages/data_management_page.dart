import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_app/app/theme/app_colors.dart';
import 'package:gym_app/features/data_management/services/backup_service.dart';
import 'package:gym_app/features/workout_state/providers/workout_state_provider.dart';

class DataManagementPage extends ConsumerStatefulWidget {
  const DataManagementPage({super.key});

  @override
  ConsumerState<DataManagementPage> createState() => _DataManagementPageState();
}

class _DataManagementPageState extends ConsumerState<DataManagementPage> {
  bool _isLoading = false;
  String _lastAction = 'No backup created in this session.';

  Future<void> _exportBackup() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final File file = await BackupService.exportBackup();
      await BackupService.shareBackupFile(file);

      if (!mounted) {
        return;
      }

      setState(() {
        _lastAction = 'Backup exported successfully.';
      });

      _showMessage('Backup exported.');
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Could not export backup.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _confirmImport() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Import backup?'),
          content: const Text(
            'This will replace your current local data with the selected backup file.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Import'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _importBackup();
    }
  }

  Future<void> _importBackup() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final bool imported = await BackupService.importBackup();

      if (!mounted) {
        return;
      }

      if (!imported) {
        _showMessage('Import cancelled.');
        return;
      }

      ref.read(workoutStateProvider.notifier).reload();

      setState(() {
        _lastAction = 'Backup imported successfully.';
      });

      _showMessage('Backup imported.');
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Could not import backup.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data Management')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Backup & Restore',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _lastAction,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Export Data',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Create a backup file with your notes, workout history and weight history.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _exportBackup,
              child: const Text('Export Backup'),
            ),
          ),
          const SizedBox(height: 32),
          const Divider(color: AppColors.border),
          const SizedBox(height: 24),
          const Text(
            'Import Data',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Restore your data from a JSON backup file. Current local data will be replaced.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: _isLoading ? null : _confirmImport,
              child: const Text('Import Backup'),
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Backup format: JSON v1',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
