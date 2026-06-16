import 'package:copro_mobile_app/data/models/document_model.dart';
import 'package:copro_mobile_app/features/documents/providers/document_service.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/features/documents/widgets/document_card.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/features/documents/pages/document_detail_page.dart';
import 'package:copro_mobile_app/features/documents/pages/document_upload_page.dart';
import 'package:flutter/material.dart';

enum DocumentSortField { date, titre, taille, categorie }

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final DocumentService _documentService;
  late final AuthService _authService;
  late final AnimationController _animationController;

  List<DocumentModel> _documents = [];
  List<DocumentModel> _filteredDocuments = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _hasError = false;
  String _errorMessage = '';
  String _searchQuery = '';
  DocumentCategorie? _selectedCategorie;
  DocumentStatut? _selectedStatut;
  DocumentVisibilite? _selectedVisibilite;
  int? _selectedAnnee;
  DocumentSortField _sortField = DocumentSortField.date;
  bool _sortDesc = true;
  bool _isAdmin = false;
  String? _residenceId;

  final List<DocumentCategorie> _categories = DocumentCategorie.values;
  final List<DocumentStatut> _statuts = [
    DocumentStatut.brouillon,
    DocumentStatut.aValider,
    DocumentStatut.valide,
    DocumentStatut.archive,
    DocumentStatut.rejete,
  ];
  final List<DocumentVisibilite> _visibilites = DocumentVisibilite.values;

  @override
  void initState() {
    super.initState();
    _documentService = DocumentService();
    _authService = AuthService();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _initialize();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    await _checkUserRole();
    await _loadDocuments();
  }

  Future<void> _checkUserRole() async {
    final user = await _authService.getCurrentUserModel();
    setState(() {
      _isAdmin = user?.selectedRole == 'ADMIN' ||
          user?.selectedRole == 'Administrateur';
      _residenceId = user?.residence;
    });
    debugPrint('👤 Utilisateur: admin=$_isAdmin, residenceId=$_residenceId');
  }

  Future<void> _loadDocuments() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = '';
    });

    try {
      debugPrint('📄 Chargement des documents...');
      debugPrint('🔍 residenceId: ${_residenceId ?? "non défini"}');

      // ✅ CRITIQUE: Passer le residenceId
      final documents = await _documentService.getAllDocuments(
        residenceId: _residenceId,
      );

      debugPrint('📄 ${documents.length} documents chargés');

      // ✅ Debug: Afficher les premiers documents
      if (documents.isNotEmpty) {
        debugPrint('📄 Premier document: ${documents.first.titre}');
        debugPrint('📄 Statut: ${documents.first.statut}');
        debugPrint('📄 ResidenceId: ${documents.first.residenceId}');
      } else {
        debugPrint('⚠️ Aucun document trouvé pour residenceId: $_residenceId');

        // ✅ Fallback: Charger sans filtre si aucun document
        if (_residenceId != null && _residenceId!.isNotEmpty) {
          debugPrint('🔄 Tentative de chargement sans filtre residenceId...');
          final allDocs = await _documentService.getAllDocuments(residenceId: null);
          debugPrint('📄 Sans filtre: ${allDocs.length} documents trouvés');

          if (allDocs.isNotEmpty) {
            debugPrint('⚠️ Des documents existent mais pas pour cette résidence');
          }
        }
      }

      setState(() {
        _documents = documents;
        _filteredDocuments = documents;
        _isLoading = false;
        _animationController.forward();
      });

      _applyFilters();
    } catch (e) {
      debugPrint('❌ Erreur _loadDocuments: $e');
      setState(() {
        _hasError = true;
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // ✅ Méthode pour rafraîchir - appelle simplement _loadDocuments
  Future<void> _refreshDocuments() async {
    setState(() => _isRefreshing = true);
    await _loadDocuments();
    setState(() => _isRefreshing = false);
  }

  void _applyFilters() {
    setState(() {
      final filtered = _documents.where((doc) {
        final matchesSearch = _searchQuery.isEmpty ||
            doc.titre.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (doc.description
                ?.toLowerCase()
                .contains(_searchQuery.toLowerCase()) ??
                false) ||
            doc.uploaderNom.toLowerCase().contains(_searchQuery.toLowerCase());

        final matchesCategorie =
            _selectedCategorie == null || doc.categorie == _selectedCategorie;
        final matchesStatut =
            _selectedStatut == null || doc.statut == _selectedStatut;
        final matchesVisibilite = _selectedVisibilite == null ||
            doc.visibilite == _selectedVisibilite;
        final matchesAnnee =
            _selectedAnnee == null || doc.annee == _selectedAnnee;

        return matchesSearch &&
            matchesCategorie &&
            matchesStatut &&
            matchesVisibilite &&
            matchesAnnee;
      }).toList();

      _filteredDocuments = _sortDocuments(filtered);
    });
  }

  List<DocumentModel> _sortDocuments(List<DocumentModel> documents) {
    final sorted = [...documents];
    sorted.sort((a, b) {
      int cmp;
      switch (_sortField) {
        case DocumentSortField.date:
          cmp = a.createdAt.compareTo(b.createdAt);
          break;
        case DocumentSortField.titre:
          cmp = a.titre.toLowerCase().compareTo(b.titre.toLowerCase());
          break;
        case DocumentSortField.taille:
          cmp = a.fileSize.compareTo(b.fileSize);
          break;
        case DocumentSortField.categorie:
          cmp = _getCategorieLabel(a.categorie)
              .compareTo(_getCategorieLabel(b.categorie));
          break;
      }
      return _sortDesc ? -cmp : cmp;
    });
    return sorted;
  }

  Future<void> _navigateToUpload() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const DocumentUploadPage()),
    );
    if (result == true) {
      await _refreshDocuments();
    }
  }

  void _openDocument(DocumentModel document) async {
    await _documentService.incrementerVues(document.id);
    if (!mounted) return;
    _showDocumentDetailsDialog(document);
  }

  void _showDocumentDetailsDialog(DocumentModel document) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        elevation: 8,
        titlePadding: EdgeInsets.zero,
        contentPadding: EdgeInsets.zero,
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        content: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E2A57), AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.25),
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          _getFileIcon(document.fileType),
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            document.titre,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildTopChip(
                                icon: Icons.folder_outlined,
                                label: document.categorieLabel,
                              ),
                              _buildTopChip(
                                icon: Icons.verified_outlined,
                                label: document.statutLabel,
                              ),
                              _buildTopChip(
                                icon: Icons.visibility_outlined,
                                label: _getVisibiliteLabel(document.visibilite),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildInfoCard(
                              icon: Icons.sd_storage,
                              title: 'Taille',
                              value: _formatFileSize(document.fileSize),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildInfoCard(
                              icon: Icons.download,
                              title: 'Téléchargements',
                              value: '${document.nbTelechargements}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildInfoCard(
                              icon: Icons.remove_red_eye_outlined,
                              title: 'Vues',
                              value: '${document.nbVues}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Informations',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildDocumentDetailRow(
                        Icons.person_outline,
                        'Auteur',
                        document.uploaderNom,
                      ),
                      const SizedBox(height: 8),
                      _buildDocumentDetailRow(
                        Icons.calendar_today_outlined,
                        'Date d\'upload',
                        _formatDate(document.dateUpload),
                      ),
                      const SizedBox(height: 8),
                      _buildDocumentDetailRow(
                        Icons.insert_drive_file_outlined,
                        'Type de fichier',
                        document.fileType.isEmpty
                            ? 'Non spécifié'
                            : document.fileType,
                      ),
                      if (document.description != null &&
                          document.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Description',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildDocumentDetailRow(
                          Icons.notes,
                          'Texte',
                          document.description!.trim(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey.shade700,
            ),
            child: const Text('Fermer'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DocumentDetailPage(document: document),
                ),
              ).then((_) => _refreshDocuments());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.open_in_new, color: Colors.white),
            label: const Text(
              'Ouvrir',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _validerDocument(DocumentModel document) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Valider le document'),
        content: const Text('Êtes-vous sûr de vouloir valider ce document ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _documentService.validerDocument(document.id);
              await _refreshDocuments();
              _showSnackBar('Document validé', Colors.green);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Future<void> _rejeterDocument(DocumentModel document) async {
    final motifController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rejeter le document'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Motif du rejet :'),
            const SizedBox(height: 8),
            TextField(
              controller: motifController,
              decoration: const InputDecoration(
                hintText: 'Expliquez pourquoi...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.isNotEmpty) {
                Navigator.pop(context);
                await _documentService.rejeterDocument(
                    document.id, motifController.text);
                await _refreshDocuments();
                _showSnackBar('Document rejeté', Colors.orange);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Rejeter'),
          ),
        ],
      ),
    );
  }

  Future<void> _archiverDocument(DocumentModel document) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archiver le document'),
        content: const Text(
            'Ce document sera archivé. Vous pourrez le restaurer plus tard.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _documentService.archiverDocument(document.id);
              await _refreshDocuments();
              _showSnackBar('Document archivé', Colors.blue);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            child: const Text('Archiver'),
          ),
        ],
      ),
    );
  }

  Future<void> _supprimerDocument(DocumentModel document) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le document'),
        content: const Text(
            'Cette action est irréversible. Voulez-vous vraiment supprimer ce document ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _documentService.supprimerDocument(document.id);
              await _refreshDocuments();
              _showSnackBar('Document supprimé', Colors.red);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des documents...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage.isNotEmpty
            ? _errorMessage
            : 'Erreur de chargement des documents',
        onRetry: _loadDocuments,
      );
    }

    final docsAValider =
        _documents.where((d) => d.statut == DocumentStatut.aValider).length;
    final docsValides =
        _documents.where((d) => d.statut == DocumentStatut.valide).length;
    final docsRejetes =
        _documents.where((d) => d.statut == DocumentStatut.rejete).length;
    final docsExpirant =
        _documents.where((d) => _isExpiringSoon(d.dateExpiration)).length;
    final totalSize = _documents.fold<double>(
      0,
          (sum, doc) => sum + doc.fileSize,
    );
    final anneesDisponibles = _documents
        .where((d) => d.annee != null)
        .map((d) => d.annee!)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: '',
        userEmail: '',
        userRole: '',
        onLogout: () {
          Navigator.pushReplacementNamed(context, '/login');
        },
        adminMode: true,
      ),
      appBar: CustomAppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: 'Gestion des documents',
        centerTitle: true,
        actions: [
          if (_isAdmin && docsAValider > 0)
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.fact_check, color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _selectedStatut = DocumentStatut.aValider;
                      _applyFilters();
                    });
                  },
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      docsAValider > 9 ? '9+' : '$docsAValider',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.upload_file, color: Colors.white),
            onPressed: _navigateToUpload,
          ),
          if (_isRefreshing)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDocuments,
        child: _documents.isEmpty && !_isLoading
            ? Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_open,
                  size: 80, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              const Text(
                'Aucun document trouvé',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (_residenceId != null)
                Text(
                  'Résidence ID: ${_residenceId?.substring(0, 8)}...',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary.withOpacity(0.7),
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _refreshDocuments,
                icon: const Icon(Icons.refresh),
                label: const Text('Actualiser'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                ),
              ),
            ],
          ),
        )
            : Column(
          children: [
            // KPI
            SizedBox(
              height: 108,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                scrollDirection: Axis.horizontal,
                children: [
                  _buildKpiCard(
                    title: 'Valides',
                    value: '$docsValides',
                    subtitle: _formatFileSize(totalSize),
                    color: Colors.green,
                    icon: Icons.verified,
                  ),
                  _buildKpiCard(
                    title: 'A valider',
                    value: '$docsAValider',
                    color: Colors.orange,
                    icon: Icons.pending_actions,
                  ),
                  _buildKpiCard(
                    title: 'Rejetes',
                    value: '$docsRejetes',
                    color: Colors.red,
                    icon: Icons.cancel,
                  ),
                  _buildKpiCard(
                    title: 'Expirent bientot',
                    value: '$docsExpirant',
                    color: Colors.deepOrange,
                    icon: Icons.timer,
                  ),
                ],
              ),
            ),

            // Barre de recherche
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Rechercher un document...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                        _applyFilters();
                      });
                    },
                  )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                onChanged: (value) {
                  _searchQuery = value;
                  _applyFilters();
                },
              ),
            ),

            // Filtres par catégorie
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Toutes'),
                    selected: _selectedCategorie == null,
                    onSelected: (_) {
                      _selectedCategorie = null;
                      _applyFilters();
                    },
                  ),
                  const SizedBox(width: 8),
                  ..._categories.map((cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(_getCategorieLabel(cat)),
                      selected: _selectedCategorie == cat,
                      onSelected: (_) {
                        _selectedCategorie = cat;
                        _applyFilters();
                      },
                    ),
                  )),
                ],
              ),
            ),

            // Filtres visibilite
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Toutes visibilites'),
                    selected: _selectedVisibilite == null,
                    onSelected: (_) {
                      _selectedVisibilite = null;
                      _applyFilters();
                    },
                  ),
                  const SizedBox(width: 8),
                  ..._visibilites.map((visibilite) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(_getVisibiliteLabel(visibilite)),
                      selected: _selectedVisibilite == visibilite,
                      onSelected: (_) {
                        _selectedVisibilite = visibilite;
                        _applyFilters();
                      },
                    ),
                  )),
                ],
              ),
            ),

            // Annee + tri
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 420;

                  final yearField = DropdownButtonFormField<int?>(
                    value: _selectedAnnee,
                    decoration: const InputDecoration(
                      labelText: 'Annee',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Toutes les annees'),
                      ),
                      ...anneesDisponibles.map(
                            (annee) => DropdownMenuItem<int?>(
                          value: annee,
                          child: Text('$annee'),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      _selectedAnnee = value;
                      _applyFilters();
                    },
                  );

                  final sortField =
                  DropdownButtonFormField<DocumentSortField>(
                    value: _sortField,
                    decoration: const InputDecoration(
                      labelText: 'Tri',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: DocumentSortField.date,
                        child: Text('Date'),
                      ),
                      DropdownMenuItem(
                        value: DocumentSortField.titre,
                        child: Text('Titre'),
                      ),
                      DropdownMenuItem(
                        value: DocumentSortField.taille,
                        child: Text('Taille'),
                      ),
                      DropdownMenuItem(
                        value: DocumentSortField.categorie,
                        child: Text('Categorie'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      _sortField = value;
                      _applyFilters();
                    },
                  );

                  final sortDirectionButton = IconButton(
                    tooltip: _sortDesc ? 'Tri descendant' : 'Tri ascendant',
                    onPressed: () {
                      _sortDesc = !_sortDesc;
                      _applyFilters();
                    },
                    icon: Icon(
                      _sortDesc ? Icons.arrow_downward : Icons.arrow_upward,
                    ),
                  );

                  if (isCompact) {
                    return Column(
                      children: [
                        yearField,
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: sortField),
                            const SizedBox(width: 4),
                            sortDirectionButton,
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: yearField),
                      const SizedBox(width: 8),
                      Expanded(child: sortField),
                      const SizedBox(width: 8),
                      sortDirectionButton,
                    ],
                  );
                },
              ),
            ),

            // Filtres par statut (admin uniquement)
            if (_isAdmin)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('Tous statuts'),
                      selected: _selectedStatut == null,
                      onSelected: (_) {
                        _selectedStatut = null;
                        _applyFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    ..._statuts.map((statut) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(_getStatutLabel(statut)),
                        selected: _selectedStatut == statut,
                        backgroundColor:
                        _getStatutColor(statut).withOpacity(0.1),
                        checkmarkColor: _getStatutColor(statut),
                        onSelected: (_) {
                          _selectedStatut = statut;
                          _applyFilters();
                        },
                      ),
                    )),
                  ],
                ),
              ),

            const SizedBox(height: 8),

            // Résultats
            Expanded(
              child: _filteredDocuments.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_open,
                        size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      'Aucun document trouvé',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Essayez de modifier vos filtres',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _navigateToUpload,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Ajouter un document'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _filteredDocuments.length,
                itemBuilder: (context, index) {
                  final doc = _filteredDocuments[index];
                  return DocumentCard(
                    document: doc,
                    onTap: () => _openDocument(doc),
                    onDownload: () async {
                      try {
                        await _documentService
                            .incrementerTelechargements(doc.id);
                        _showSnackBar(
                            'Téléchargement démarré', Colors.blue);
                      } catch (e) {
                        debugPrint('⚠️ incrementerTelechargements error: $e');
                      }
                    },
                    onValidate: _isAdmin &&
                        doc.statut == DocumentStatut.aValider
                        ? () => _validerDocument(doc)
                        : null,
                    onReject: _isAdmin &&
                        doc.statut == DocumentStatut.aValider
                        ? () => _rejeterDocument(doc)
                        : null,
                    onDelete: _isAdmin
                        ? () => _supprimerDocument(doc)
                        : null,
                    onArchive: _isAdmin &&
                        doc.statut != DocumentStatut.archive
                        ? () => _archiverDocument(doc)
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getCategorieLabel(DocumentCategorie cat) {
    switch (cat) {
      case DocumentCategorie.pvAg:
        return 'PV AG';
      case DocumentCategorie.pvConseil:
        return 'PV Conseil';
      case DocumentCategorie.contrat:
        return 'Contrat';
      case DocumentCategorie.reglement:
        return 'Règlement';
      case DocumentCategorie.facture:
        return 'Facture';
      case DocumentCategorie.recu:
        return 'Reçu';
      case DocumentCategorie.devis:
        return 'Devis';
      case DocumentCategorie.rapportFinancier:
        return 'Rapport';
      case DocumentCategorie.assurance:
        return 'Assurance';
      case DocumentCategorie.convocation:
        return 'Convocation';
      case DocumentCategorie.correspondance:
        return 'Courrier';
      case DocumentCategorie.photo:
        return 'Photo';
      case DocumentCategorie.autre:
        return 'Autre';
    }
  }

  String _getStatutLabel(DocumentStatut statut) {
    switch (statut) {
      case DocumentStatut.brouillon:
        return 'Brouillon';
      case DocumentStatut.aValider:
        return 'À valider';
      case DocumentStatut.valide:
        return 'Validé';
      case DocumentStatut.archive:
        return 'Archivé';
      case DocumentStatut.rejete:
        return 'Rejeté';
    }
  }

  Color _getStatutColor(DocumentStatut statut) {
    switch (statut) {
      case DocumentStatut.brouillon:
        return Colors.grey;
      case DocumentStatut.aValider:
        return Colors.orange;
      case DocumentStatut.valide:
        return Colors.green;
      case DocumentStatut.archive:
        return Colors.blue;
      case DocumentStatut.rejete:
        return Colors.red;
    }
  }

  String _getVisibiliteLabel(DocumentVisibilite visibilite) {
    switch (visibilite) {
      case DocumentVisibilite.public:
        return 'Public';
      case DocumentVisibilite.prive:
        return 'Prive';
      case DocumentVisibilite.admin:
        return 'Admin';
      case DocumentVisibilite.conseil:
        return 'Conseil';
    }
  }

  bool _isExpiringSoon(DateTime? expirationDate) {
    if (expirationDate == null) return false;
    final diff = expirationDate.difference(DateTime.now()).inDays;
    return diff >= 0 && diff <= 30;
  }

  String _formatFileSize(double bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = bytes;
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} ${units[unit]}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Widget _buildDocumentDetailRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.primaryDark.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: AppColors.primaryDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: AppColors.primaryDark),
          const SizedBox(height: 5),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getFileIcon(String fileType) {
    final value = fileType.toLowerCase();
    if (value.contains('pdf')) return Icons.picture_as_pdf_outlined;
    if (value.contains('image')) return Icons.image_outlined;
    if (value.contains('word')) return Icons.description_outlined;
    if (value.contains('excel')) return Icons.table_chart_outlined;
    return Icons.insert_drive_file_outlined;
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
    String? subtitle,
  }) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
        ],
      ),
    );
  }
}