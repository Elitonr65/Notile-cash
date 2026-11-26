import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/database_backup_service.dart';
import '../../theme/app_colors.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final DatabaseBackupService _service = DatabaseBackupService();

  bool _busy = false;

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmationController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _requestPassword({required bool confirmation}) async {
    final formKey = GlobalKey<FormState>();

    _passwordController.clear();
    _confirmationController.clear();

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            confirmation ? 'Proteger novo backup' : 'Senha do backup',
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha do backup',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().length < 10) {
                        return 'Use pelo menos 10 caracteres.';
                      }

                      return null;
                    },
                  ),
                  if (confirmation) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _confirmationController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirmar senha',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'As senhas nao coincidem.';
                        }

                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'A senha nao sera armazenada pelo aplicativo. '
                    'Guarde-a em local seguro. Sem ela, nao sera '
                    'possivel abrir este arquivo de backup.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;

                Navigator.of(dialogContext).pop(_passwordController.text);
              },
              child: Text(confirmation ? 'Criar backup' : 'Continuar'),
            ),
          ],
        );
      },
    );

    if (!mounted) return null;

    _passwordController.clear();
    _confirmationController.clear();

    return result;
  }

  Future<bool> _confirmRestore(Map<String, int> counts) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        Widget line(String label, String key) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                Text(
                  (counts[key] ?? 0).toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }

        return AlertDialog(
          title: const Text('Confirmar restauracao?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'O arquivo passou pelas verificacoes. '
                  'Confira os registros que serao restaurados:',
                ),
                const SizedBox(height: 14),
                line('Pedidos', 'orders'),
                line('Bonus', 'bonuses'),
                line('Recompensas', 'rewards'),
                line('Saques', 'withdrawals'),
                line('Historico de pedidos', 'order_events'),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  'ATENCAO: os dados atuais serao substituidos pelos '
                  'dados deste backup. Uma copia interna do banco '
                  'atual sera criada antes da substituicao.',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Restaurar dados'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _createBackup() async {
    setState(() => _busy = true);

    try {
      final password = await _requestPassword(confirmation: true);

      if (!mounted || password == null) return;

      final savedPath = await _service.createEncryptedBackup(
        password: password,
      );

      if (!mounted) return;

      if (savedPath == null) {
        _showMessage('Exportacao cancelada.');
      } else {
        _showMessage('Backup protegido salvo com sucesso.');
      }
    } catch (error) {
      _showMessage('Nao foi possivel criar o backup: $error');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restoreBackup() async {
    setState(() => _busy = true);

    try {
      final selected = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['ntcbackup'],
      );

      if (!mounted || selected == null) return;

      final fileLength = selected.lengthSync() ?? await selected.length();

      if (fileLength == null ||
          fileLength <= 0 ||
          fileLength > DatabaseBackupService.maxEncryptedBackupBytes) {
        throw const FormatException(
          'Arquivo vazio ou acima do limite de 150 MB.',
        );
      }

      final password = await _requestPassword(confirmation: false);

      if (!mounted || password == null) return;

      final bytes = await selected.readAsBytes();

      final result = await _service.restoreEncryptedBackup(
        encryptedBytes: bytes,
        password: password,
        confirmRestore: _confirmRestore,
      );

      if (!mounted) return;

      if (result == null) {
        _showMessage('Restauracao cancelada. Os dados atuais foram mantidos.');
        return;
      }

      Navigator.of(context).pop(true);
    } catch (error) {
      _showMessage('Nao foi possivel restaurar o backup: $error');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String description,
    required Widget button,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 30),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: button),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Backup e restauracao',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: AppColors.primary,
                      size: 26,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Proteja seus dados financeiros',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(height: 7),
                          Text(
                            'Crie um arquivo protegido por senha e '
                            'guarde-o em local seguro. O backup inclui '
                            'pedidos, bonus, recompensas, saques, metas '
                            'e historico.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              _buildActionCard(
                icon: Icons.backup_outlined,
                title: 'Criar backup',
                description:
                    'Gera uma copia criptografada do banco de dados. '
                    'Voce escolhe onde salvar o arquivo.',
                button: FilledButton.icon(
                  onPressed: _busy ? null : _createBackup,
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: const Text('Criar backup protegido'),
                ),
              ),

              const SizedBox(height: 14),

              _buildActionCard(
                icon: Icons.settings_backup_restore_rounded,
                title: 'Restaurar backup',
                description:
                    'Selecione um arquivo .ntcbackup e informe a senha. '
                    'O aplicativo valida o arquivo e mostra os registros '
                    'antes de confirmar a restauracao.',
                button: OutlinedButton.icon(
                  onPressed: _busy ? null : _restoreBackup,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: const Text('Selecionar arquivo de backup'),
                ),
              ),

              const SizedBox(height: 18),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IMPORTANTE',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.7,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '• Guarde a senha separadamente do arquivo.\n'
                      '• O aplicativo nao consegue recuperar uma senha esquecida.\n'
                      '• A restauracao substitui os registros atuais.\n'
                      '• Antes da substituicao, e criada uma copia interna '
                      'do banco atual.\n'
                      '• Somente backups compativeis com a versao atual '
                      'do banco sao aceitos.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              const Center(
                child: Text(
                  'POWERED BY NOTILE\nSustain Solution Technology',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),

          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black26,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 14),
                        Text(
                          'Processando dados...',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Nao feche o aplicativo.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
