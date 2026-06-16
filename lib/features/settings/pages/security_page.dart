import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/custom_app_bar.dart';
import 'change_password_page.dart';

class SecurityPage extends StatefulWidget {
  final String userId;

  const SecurityPage({super.key, required this.userId});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final _firestoreService = FirestoreService();
  bool _biometricAuth = false;
  bool _autoLock = true;
  int _autoLockTimeout = 5;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _firestoreService.getUserSettings(widget.userId);
      if (settings != null) {
        setState(() {
          _biometricAuth = settings.biometricAuth;
          _autoLock = settings.autoLock;
          _autoLockTimeout = settings.autoLockTimeout;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSetting(String key, dynamic value) async {
    await _firestoreService.updateUserSettings(widget.userId, {key: value});
    await _firestoreService.logActivity(
      widget.userId,
      'security_update',
      details: {key: value},
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Paramètre mis à jour'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement...');
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Sécurité',
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Authentification biométrique'),
                  subtitle: const Text(
                    'Utiliser l\'empreinte digitale ou Face ID',
                  ),
                  value: _biometricAuth,
                  activeColor: AppColors.primaryDark,
                  onChanged: (value) {
                    setState(() => _biometricAuth = value);
                    _updateSetting('biometricAuth', value);
                  },
                ),
                const Divider(height: 0),
                SwitchListTile(
                  title: const Text('Verrouillage automatique'),
                  subtitle: const Text(
                    'Verrouiller l\'application après inactivité',
                  ),
                  value: _autoLock,
                  activeColor: AppColors.primaryDark,
                  onChanged: (value) {
                    setState(() => _autoLock = value);
                    _updateSetting('autoLock', value);
                  },
                ),
                if (_autoLock) ...[
                  const Divider(height: 0),
                  ListTile(
                    title: const Text('Délai de verrouillage'),
                    subtitle: Text('$_autoLockTimeout minutes'),
                    trailing: DropdownButton<int>(
                      value: _autoLockTimeout,
                      items: [1, 2, 5, 10, 15, 30].map((minutes) {
                        return DropdownMenuItem(
                          value: minutes,
                          child: Text('$minutes min'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _autoLockTimeout = value);
                          _updateSetting('autoLockTimeout', value);
                        }
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.lock_outline, color: AppColors.warning),
              ),
              title: const Text('Changer le mot de passe'),
              subtitle: const Text('Mettez à jour votre mot de passe'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ChangePasswordPage(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
