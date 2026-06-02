import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'admin_home_page.dart';
import 'home_page.dart';

class RoleBasedHomePage extends StatefulWidget {
  const RoleBasedHomePage({super.key});

  @override
  State<RoleBasedHomePage> createState() => _RoleBasedHomePageState();
}

class _RoleBasedHomePageState extends State<RoleBasedHomePage> {
  String? _currentRole;
  bool _isLoading = true;

  static const List<String> adminRoles = ['ADMIN', 'PRESIDENT', 'TRESORIER'];

  @override
  void initState() {
    super.initState();
    _loadUserRole();
    _listenToRoleChanges();
  }

  void _listenToRoleChanges() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((doc) {
      if (doc.exists && mounted) {
        final newRole = doc.data()?['selectedRole'] ?? 'COPROPRIETAIRE';
        setState(() {
          _currentRole = newRole;
        });
      }
    });
  }

  Future<void> _loadUserRole() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _redirectToLogin();
        return;
      }

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists) {
        setState(() {
          _currentRole = doc.data()?['selectedRole'] ?? 'COPROPRIETAIRE';
          _isLoading = false;
        });
      } else {
        await _createDefaultUserDocument(user);
        setState(() {
          _currentRole = 'COPROPRIETAIRE';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Erreur chargement rôle: $e');
      setState(() {
        _currentRole = 'COPROPRIETAIRE';
        _isLoading = false;
      });
    }
  }

  Future<void> _createDefaultUserDocument(User user) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'email': user.email,
        'fullName': user.displayName ?? user.email?.split('@').first ?? 'Utilisateur',
        'selectedRole': 'COPROPRIETAIRE',
        'roles': ['COPROPRIETAIRE'],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'isActive': true,
      });
    } catch (e) {
      print('Erreur création utilisateur: $e');
    }
  }

  void _redirectToLogin() {
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Chargement de votre espace...'),
            ],
          ),
        ),
      );
    }

    if (adminRoles.contains(_currentRole)) {
      return const AdminHomePage();
    }
    return const HomePage();
  }
}