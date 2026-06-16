import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/auth_service.dart';
import '../../dashboard/pages/dashboard_router_page.dart';

class FirstLoginChangePasswordPage extends StatefulWidget {
  final User user;
  final List<String> availableRoles;
  final String? selectedRole;

  const FirstLoginChangePasswordPage({
    super.key,
    required this.user,
    required this.availableRoles,
    this.selectedRole,
  });

  @override
  State<FirstLoginChangePasswordPage> createState() =>
      _FirstLoginChangePasswordPageState();
}

class _FirstLoginChangePasswordPageState
    extends State<FirstLoginChangePasswordPage> {
  final _authService = AuthService();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;
  bool _isNewPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isFirstLogin = true;
  bool _isChecking = true;

  // Palette de couleurs premium
  static const Color primaryDark = Color(0xFF0D1B3E);
  static const Color primaryLight = Color(0xFF2A3F7A);
  static const Color backgroundColor = Color(0xFFF8F9FC);
  static const Color surfaceColor = Colors.white;
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color dividerColor = Color(0xFFE2E8F0);
  static const Color successGreen = Color(0xFF10B981);
  static const Color warningOrange = Color(0xFFF59E0B);
  static const Color errorRed = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    _checkIfFirstLogin();
  }

  Future<void> _checkIfFirstLogin() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .get();

      if (!userDoc.exists) {
        await _createUserDocument();
        setState(() {
          _isFirstLogin = true;
          _isChecking = false;
        });
      } else {
        bool firstLogin = userDoc.get('firstLogin') ?? true;

        setState(() {
          _isFirstLogin = firstLogin;
          _isChecking = false;
        });

        if (!firstLogin && mounted) {
          await _navigateToNextPage();
        }
      }
    } catch (e) {
      print('Erreur: $e');
      setState(() {
        _isChecking = false;
        _isFirstLogin = true;
      });
    }
  }

  Future<void> _createUserDocument() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .set({
        'email': widget.user.email,
        'roles': widget.availableRoles,
        'selectedRole': widget.selectedRole ?? widget.availableRoles.first,
        'firstLogin': true,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Erreur création document: $e');
    }
  }

  Future<void> _changePassword() async {
    if (_newPasswordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      _showSnackBar('Veuillez remplir tous les champs', errorRed);
      return;
    }

    if (_newPasswordController.text.length < 6) {
      _showSnackBar('Minimum 6 caractères', errorRed);
      return;
    }

    if (_newPasswordController.text != _confirmPasswordController.text) {
      _showSnackBar('Les mots de passe ne correspondent pas', errorRed);
      return;
    }

    setState(() => _isLoading = true);

    try {
      await widget.user.updatePassword(_newPasswordController.text);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
        'firstLogin': false,
        'passwordChangedAt': FieldValue.serverTimestamp(),
      });

      _showSnackBar('Mot de passe changé avec succès !', successGreen);
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) await _navigateToNextPage();
    } on FirebaseAuthException catch (e) {
      String message = 'Erreur';
      if (e.code == 'weak-password') {
        message = 'Mot de passe trop faible';
      } else if (e.code == 'requires-recent-login') {
        message = 'Session expirée';
        _redirectToLogin();
      }
      _showSnackBar(message, errorRed);
    } catch (e) {
      _showSnackBar('Erreur: $e', errorRed);
    }
    setState(() => _isLoading = false);
  }

  Future<void> _skipForNow() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
        'firstLogin': false,
        'passwordSkipped': true,
        'skippedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) await _navigateToNextPage();
      _showSnackBar('Vous pourrez changer plus tard', warningOrange);
    } catch (e) {
      _showSnackBar('Erreur: $e', errorRed);
    }
    setState(() => _isLoading = false);
  }

  Future<void> _navigateToNextPage() async {
    final preferredRole = _authService.resolvePreferredRole(
      widget.availableRoles,
      selectedRole: widget.selectedRole,
    );

    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.user.uid)
        .update({'selectedRole': preferredRole});

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const DashboardRouterPage()),
    );
  }

  void _redirectToLogin() {
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double padding = screenSize.width * 0.06;

    if (_isChecking) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: primaryDark),
              const SizedBox(height: 16),
              Text('Vérification...', style: TextStyle(color: textSecondary)),
            ],
          ),
        ),
      );
    }

    if (!_isFirstLogin) return const SizedBox.shrink();

    return WillPopScope(
      onWillPop: () async {
        _showSnackBar(
            'Changez votre mot de passe pour continuer', warningOrange);
        return false;
      },
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          flexibleSpace: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryDark, primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          title: const Text(
            'Sécurité',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
          ),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              children: [
                // Carte principale
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Icône
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [primaryDark, primaryLight],
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: primaryDark.withOpacity(0.2),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.security,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Titre
                            const Text(
                              'Bienvenue sur SyndiPRO',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Message
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: primaryLight.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Pour des raisons de sécurité, veuillez changer votre mot de passe temporaire.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: textSecondary,
                                  height: 1.4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),

                            const SizedBox(height: 24),

                            // Email
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: dividerColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.email_outlined,
                                      size: 18, color: textSecondary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      widget.user.email ?? '',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Nouveau mot de passe
                            _buildPasswordField(
                              controller: _newPasswordController,
                              label: 'Nouveau mot de passe',
                              isVisible: _isNewPasswordVisible,
                              onToggle: () => setState(() =>
                                  _isNewPasswordVisible =
                                      !_isNewPasswordVisible),
                            ),

                            const SizedBox(height: 12),

                            // Confirmation
                            _buildPasswordField(
                              controller: _confirmPasswordController,
                              label: 'Confirmer',
                              isVisible: _isConfirmPasswordVisible,
                              onToggle: () => setState(() =>
                                  _isConfirmPasswordVisible =
                                      !_isConfirmPasswordVisible),
                            ),

                            if (_newPasswordController.text.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _buildPasswordStrengthIndicator(),
                            ],

                            const SizedBox(height: 24),

                            // Boutons
                            Row(
                              children: [
                                Expanded(
                                  child: _buildOutlinedButton(
                                    text: 'Plus tard',
                                    onPressed: _isLoading ? null : _skipForNow,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildGradientButton(
                                    text: 'Changer',
                                    onPressed:
                                        _isLoading ? null : _changePassword,
                                    isLoading: _isLoading,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Info
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: primaryLight.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      size: 14, color: primaryLight),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      widget.availableRoles.length > 1
                                          ? 'Choisissez votre espace après avoir changé votre mot de passe'
                                          : 'Vous serez redirigé vers votre espace',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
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
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool isVisible,
    required VoidCallback onToggle,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: dividerColor),
      ),
      child: TextField(
        controller: controller,
        obscureText: !isVisible,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 12, color: textSecondary),
          floatingLabelStyle: const TextStyle(
            color: primaryDark,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          prefixIcon: Icon(Icons.lock_outline, size: 18, color: textSecondary),
          suffixIcon: IconButton(
            icon: Icon(
              isVisible ? Icons.visibility_off : Icons.visibility,
              size: 18,
              color: textSecondary,
            ),
            onPressed: onToggle,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildOutlinedButton({
    required String text,
    required VoidCallback? onPressed,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: primaryLight),
      ),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: primaryLight,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(text,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildGradientButton({
    required String text,
    required VoidCallback? onPressed,
    required bool isLoading,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(colors: [primaryDark, primaryLight]),
        boxShadow: [
          BoxShadow(
              color: primaryDark.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : Text(text,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildPasswordStrengthIndicator() {
    String password = _newPasswordController.text;
    double strength = 0;
    String strengthText = '';
    Color strengthColor = errorRed;

    if (password.length >= 6) strength += 0.3;
    if (password.contains(RegExp(r'[A-Z]'))) strength += 0.2;
    if (password.contains(RegExp(r'[0-9]'))) strength += 0.2;
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength += 0.3;

    if (strength < 0.3) {
      strengthText = 'Faible';
      strengthColor = errorRed;
    } else if (strength < 0.6) {
      strengthText = 'Moyen';
      strengthColor = warningOrange;
    } else if (strength < 0.8) {
      strengthText = 'Bon';
      strengthColor = successGreen;
    } else {
      strengthText = 'Fort';
      strengthColor = successGreen;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Force', style: TextStyle(fontSize: 11, color: textSecondary)),
            Text(strengthText,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: strengthColor)),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: strength,
          backgroundColor: dividerColor,
          valueColor: AlwaysStoppedAnimation<Color>(strengthColor),
          minHeight: 3,
          borderRadius: BorderRadius.circular(2),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
