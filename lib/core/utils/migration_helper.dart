import 'package:cloud_firestore/cloud_firestore.dart';

class MigrationHelper {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Exécute la migration complète pour un utilisateur
  static Future<void> migrateUser(String userId) async {
    final helper = MigrationHelper();
    await helper._migrateSingleUser(userId);
  }

  /// Exécute la migration pour tous les utilisateurs
  static Future<void> migrateAllUsers() async {
    final helper = MigrationHelper();
    await helper._migrateAllUsers();
  }

  /// Vérifie l'état des champs d'un utilisateur
  static Future<void> checkUserFields(String userId) async {
    final helper = MigrationHelper();
    await helper._checkFields(userId);
  }

  Future<void> _migrateSingleUser(String userId) async {
    try {
      print('🟡 Migration de l\'utilisateur: $userId');

      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        print('❌ Utilisateur non trouvé');
        return;
      }

      final data = doc.data() as Map<String, dynamic>;
      final updates = <String, dynamic>{};

      // 1. Migrer le nom
      final nameSources = ['fullName', 'fullname', 'name', 'displayName'];
      String? normalizedName;

      for (var source in nameSources) {
        if (data[source] != null && data[source].toString().isNotEmpty) {
          normalizedName = data[source].toString();
          print('  - Nom trouvé dans "$source": $normalizedName');
          break;
        }
      }

      if (normalizedName != null) {
        updates['fullName'] = normalizedName;
      }

      // 2. Migrer l'appartement
      final aptSources = [
        'apartmentNumber',
        'lot',
        'apartment',
        'appartement',
        'apt'
      ];
      String? normalizedApt;

      for (var source in aptSources) {
        if (data[source] != null && data[source].toString().isNotEmpty) {
          normalizedApt = data[source].toString();
          print('  - Appartement trouvé dans "$source": $normalizedApt');
          break;
        }
      }

      if (normalizedApt != null) {
        updates['apartmentNumber'] = normalizedApt;
        updates['lot'] = normalizedApt;
      }

      // 3. Migrer le bâtiment
      final buildingSources = ['building', 'batiment', 'bâtiment', 'bloc'];
      String? normalizedBuilding;

      for (var source in buildingSources) {
        if (data[source] != null && data[source].toString().isNotEmpty) {
          normalizedBuilding = data[source].toString();
          print('  - Bâtiment trouvé dans "$source": $normalizedBuilding');
          break;
        }
      }

      if (normalizedBuilding != null) {
        updates['building'] = normalizedBuilding;
        updates['batiment'] = normalizedBuilding;
      }

      // 4. Migrer l'étage
      final floorSources = ['floor', 'etage', 'floorNumber'];
      int? normalizedFloor;

      for (var source in floorSources) {
        if (data[source] != null) {
          if (data[source] is int) {
            normalizedFloor = data[source];
          } else {
            normalizedFloor = int.tryParse(data[source].toString());
          }
          if (normalizedFloor != null) {
            print('  - Étage trouvé dans "$source": $normalizedFloor');
            break;
          }
        }
      }

      if (normalizedFloor != null) {
        updates['floor'] = normalizedFloor;
        updates['etage'] = normalizedFloor;
      }

      // 5. Migrer les rôles
      final rolesSources = ['roles', 'availableRoles', 'userRoles'];
      List<String>? normalizedRoles;

      for (var source in rolesSources) {
        if (data[source] != null && data[source] is List) {
          normalizedRoles = List<String>.from(data[source]);
          print('  - Rôles trouvés dans "$source": $normalizedRoles');
          break;
        }
      }

      if (normalizedRoles != null && normalizedRoles.isNotEmpty) {
        updates['roles'] = normalizedRoles;
        updates['availableRoles'] = normalizedRoles;
      }

      // Appliquer les mises à jour
      if (updates.isNotEmpty) {
        updates['migratedAt'] = FieldValue.serverTimestamp();
        updates['migrationVersion'] = '1.0.0';

        await _firestore.collection('users').doc(userId).update(updates);
        print('✅ Migration réussie pour $userId');
        print('   Mise à jour: ${updates.keys}');
      } else {
        print('ℹ️ Aucune migration nécessaire pour $userId');
      }
    } catch (e) {
      print('❌ Erreur lors de la migration: $e');
    }
  }

  Future<void> _migrateAllUsers() async {
    try {
      print('🟡 Migration de tous les utilisateurs...');

      final users = await _firestore.collection('users').get();
      int success = 0;
      int failed = 0;

      for (var doc in users.docs) {
        try {
          await _migrateSingleUser(doc.id);
          success++;
        } catch (e) {
          print('❌ Échec pour ${doc.id}: $e');
          failed++;
        }
      }

      print('✅ Migration terminée: $success succès, $failed échecs');
    } catch (e) {
      print('❌ Erreur globale: $e');
    }
  }

  Future<void> _checkFields(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        print('❌ Utilisateur non trouvé');
        return;
      }

      final data = doc.data() as Map<String, dynamic>;

      print('\n📊 RAPPORT DES CHAMPS POUR $userId');
      print('═' * 50);

      // Nom
      print('\n📝 CHAMPS DE NOM:');
      print(
          '  - fullName: ${data.containsKey('fullName') ? '✓' : '✗'} (${data['fullName'] ?? 'null'})');
      print(
          '  - fullname: ${data.containsKey('fullname') ? '✓' : '✗'} (${data['fullname'] ?? 'null'})');
      print(
          '  - name: ${data.containsKey('name') ? '✓' : '✗'} (${data['name'] ?? 'null'})');
      print(
          '  - displayName: ${data.containsKey('displayName') ? '✓' : '✗'} (${data['displayName'] ?? 'null'})');

      // Appartement
      print('\n🏠 CHAMPS D\'APPARTEMENT:');
      print(
          '  - apartmentNumber: ${data.containsKey('apartmentNumber') ? '✓' : '✗'} (${data['apartmentNumber'] ?? 'null'})');
      print(
          '  - lot: ${data.containsKey('lot') ? '✓' : '✗'} (${data['lot'] ?? 'null'})');
      print(
          '  - apartment: ${data.containsKey('apartment') ? '✓' : '✗'} (${data['apartment'] ?? 'null'})');

      // Bâtiment
      print('\n🏢 CHAMPS DE BÂTIMENT:');
      print(
          '  - building: ${data.containsKey('building') ? '✓' : '✗'} (${data['building'] ?? 'null'})');
      print(
          '  - batiment: ${data.containsKey('batiment') ? '✓' : '✗'} (${data['batiment'] ?? 'null'})');

      // Étage
      print('\n📏 CHAMPS D\'ÉTAGE:');
      print(
          '  - floor: ${data.containsKey('floor') ? '✓' : '✗'} (${data['floor'] ?? 'null'})');
      print(
          '  - etage: ${data.containsKey('etage') ? '✓' : '✗'} (${data['etage'] ?? 'null'})');

      // Rôles
      print('\n👥 CHAMPS DE RÔLES:');
      print('  - roles: ${data.containsKey('roles') ? '✓' : '✗'}');
      print(
          '  - availableRoles: ${data.containsKey('availableRoles') ? '✓' : '✗'}');

      print('\n${'═' * 50}');
    } catch (e) {
      print('❌ Erreur: $e');
    }
  }
}
