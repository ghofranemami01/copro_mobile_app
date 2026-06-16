import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:flutter/material.dart';

class AppearancePage extends StatefulWidget {
  final String userId;

  const AppearancePage({super.key, required this.userId});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  final _firestoreService = FirestoreService();
  String _theme = 'system';
  String _language = 'fr';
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
          _theme = settings.theme;
          _language = settings.language;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSetting(String key, String value) async {
    await _firestoreService.updateUserSettings(widget.userId, {key: value});
    await _firestoreService.logActivity(
      widget.userId,
      'settings_update',
      details: {key: value},
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Préférence mise à jour'),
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
        title: 'Apparence',
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Thème'),
                  subtitle: Text(_getThemeLabel(_theme)),
                  trailing: DropdownButton<String>(
                    value: _theme,
                    items: const [
                      DropdownMenuItem(value: 'light', child: Text('Clair')),
                      DropdownMenuItem(value: 'dark', child: Text('Sombre')),
                      DropdownMenuItem(value: 'system', child: Text('Système')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _theme = value);
                        _updateSetting('theme', value);
                      }
                    },
                  ),
                ),
                const Divider(height: 0),
                ListTile(
                  title: const Text('Langue'),
                  subtitle: Text(_getLanguageLabel(_language)),
                  trailing: DropdownButton<String>(
                    value: _language,
                    items: const [
                      DropdownMenuItem(value: 'fr', child: Text('Français')),
                      DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _language = value);
                        _updateSetting('language', value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getThemeLabel(String theme) {
    switch (theme) {
      case 'light':
        return 'Clair';
      case 'dark':
        return 'Sombre';
      case 'system':
        return 'Système';
      default:
        return theme;
    }
  }

  String _getLanguageLabel(String language) {
    switch (language) {
      case 'fr':
        return 'Français';
      case 'en':
        return 'English';
      default:
        return language;
    }
  }
}
