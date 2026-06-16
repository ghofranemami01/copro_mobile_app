import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:flutter/material.dart';

class UserMenuButton extends StatelessWidget {
  final String userName;
  final String userEmail;
  final String userPhone;
  final String residence;
  final String location;
  final String details;
  final VoidCallback? onRoleSelectionTap;
  final VoidCallback onLogout;

  const UserMenuButton({
    super.key,
    required this.userName,
    required this.userEmail,
    required this.userPhone,
    required this.residence,
    required this.location,
    required this.details,
    this.onRoleSelectionTap,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton(
      tooltip: '',
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.person,
          color: Colors.white,
          size: 20,
        ),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Container(
            width: 280,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Informations',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
                const Divider(),
                const SizedBox(height: 4),
                _buildMenuItemRow(Icons.person, 'Nom', userName),
                _buildMenuItemRow(Icons.email, 'Email', userEmail),
                if (userPhone.isNotEmpty)
                  _buildMenuItemRow(Icons.phone, 'Téléphone', userPhone),
                const SizedBox(height: 8),
                const Text(
                  'Résidence',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
                const Divider(),
                const SizedBox(height: 4),
                _buildMenuItemRow(Icons.apartment, 'Résidence', residence),
                _buildMenuItemRow(Icons.location_on, 'Localisation', location),
                _buildMenuItemRow(Icons.info, 'Détails', details),
              ],
            ),
          ),
        ),
        const PopupMenuItem(
          enabled: false,
          child: Divider(height: 1),
        ),
        if (onRoleSelectionTap != null)
          PopupMenuItem(
            onTap: onRoleSelectionTap,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.swap_horiz,
                    color: AppColors.primaryDark,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Sélection du rôle',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        PopupMenuItem(
          onTap: onLogout,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.logout,
                  color: AppColors.error,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Se déconnecter',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItemRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
