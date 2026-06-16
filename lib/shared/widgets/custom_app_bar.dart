import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

// Ensure a notification action exists on all pages using CustomAppBar.
// The icon navigates to the notifications route. Pages that need a
// specialized notifications action can still provide their own via
// the `actions` parameter which will be preserved and the default
// icon appended.

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final Widget? leading;
  final double elevation;
  final TextStyle? titleStyle; // Paramètre existant
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool centerTitle;
  final bool showNotifications;

  const CustomAppBar({
    super.key,
    required this.title,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.leading,
    this.titleStyle, // Paramètre existant
    this.elevation = 0,
    this.backgroundColor,
    this.foregroundColor,
    this.centerTitle = false,
    this.showNotifications = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(
        title,
        style: titleStyle ??
            const TextStyle(
              // 👈 APPLIQUER titleStyle ICI
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
      ),
      centerTitle: centerTitle,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      // Merge provided actions with a default notifications action so the
      // bell is always visible on pages that use CustomAppBar. If a
      // notifications IconButton is already present, don't duplicate it.
      actions: (() {
        final provided = actions ?? <Widget>[];
        if (!showNotifications) {
          return provided;
        }
        final hasNotif = provided.any((w) {
          if (w is IconButton) {
            final child = w.icon;
            if (child is Icon &&
                (child.icon == Icons.notifications ||
                    child.icon == Icons.notifications_outlined)) {
              return true;
            }
          }
          return false;
        });

        return hasNotif
            ? provided
            : [
                ...provided,
                IconButton(
                  icon: const Icon(Icons.notifications, color: Colors.white),
                  onPressed: () {
                    Navigator.pushNamed(context, '/notifications');
                  },
                )
              ];
      })(),
      elevation: elevation,
      backgroundColor: backgroundColor ?? AppColors.background,
      foregroundColor: foregroundColor ?? Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(20),
        ),
      ),
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryDark, AppColors.primaryLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(20),
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
