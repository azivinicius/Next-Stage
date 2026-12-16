import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/backup.dart';
import 'data/local_database.dart';

void main() {
  runApp(const ProviderScope(child: App()));
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(title: 'Next Stage', home: TodayScreen());
  }
}

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoje'),
        actions: [
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => _saveBackup(context, ref),
                child: const Text('Salvar backup'),
              ),
              PopupMenuItem(
                onTap: () => _restoreBackup(context, ref),
                child: const Text('Restaurar backup'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _saveBackup(BuildContext context, WidgetRef ref) async {
  try {
    final backup = await createBackup(ref.read(localDatabaseProvider));
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.saveFile(
      fileName: 'next_stage_$day.json',
      bytes: utf8.encode(backup),
      mimeType: 'application/json',
    );
    if (saved == null || !context.mounted) return;
    _showMessage(context, 'Backup salvo');
  } catch (error) {
    debugPrint('Backup failed: $error');
    if (!context.mounted) return;
    _showMessage(context, 'Não foi possível salvar o backup');
  }
}

Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
  try {
    final file = await FilePicker.pickFile();
    if (file == null) return;
    final backup = utf8.decode(await file.readAsBytes());
    await restoreBackup(ref.read(localDatabaseProvider), backup);
    if (!context.mounted) return;
    _showMessage(context, 'Backup restaurado');
  } on StateError {
    if (!context.mounted) return;
    _showMessage(context, 'Só é possível restaurar com o app vazio');
  } catch (error) {
    debugPrint('Restore failed: $error');
    if (!context.mounted) return;
    _showMessage(context, 'Não foi possível restaurar este arquivo');
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
