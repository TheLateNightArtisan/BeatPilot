import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../data/local/master_cache_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/party_card.dart';

class SelectBeatPartyScreen extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>>? beats;
  final List<Map<String, dynamic>>? areas;
  final List<Map<String, dynamic>>? parties;
  final Function(Map<String, dynamic> beat, Map<String, dynamic> area, Map<String, dynamic> party)? onPartySelected;

  const SelectBeatPartyScreen({
    super.key,
    this.beats,
    this.areas,
    this.parties,
    this.onPartySelected,
  });

  @override
  ConsumerState<SelectBeatPartyScreen> createState() => _SelectBeatPartyScreenState();
}

class _SelectBeatPartyScreenState extends ConsumerState<SelectBeatPartyScreen> {
  bool _isLoading = false;
  bool _isOfflineMode = false;
  List<Map<String, dynamic>> _beats = [];
  List<Map<String, dynamic>> _areas = [];
  List<Map<String, dynamic>> _parties = [];

  String? _selectedBeatId;
  String? _selectedAreaId;
  String? _selectedPartyId;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.beats != null && widget.beats!.isNotEmpty) {
      _beats = widget.beats!;
      _areas = widget.areas ?? [];
      _parties = widget.parties ?? [];
      _selectedBeatId = _beats.first['id']?.toString();
    } else {
      _fetchDynamicData();
    }
  }

  Future<void> _fetchDynamicData() async {
    final cacheService = ref.read(masterCacheServiceProvider);
    final cached = await cacheService.loadAll();
    final cachedBeats = (cached['beats'] as List<Map<String, dynamic>>?) ?? [];
    final cachedAreas = (cached['areas'] as List<Map<String, dynamic>>?) ?? [];
    final cachedParties = (cached['parties'] as List<Map<String, dynamic>>?) ?? [];

    if (cachedBeats.isNotEmpty && mounted) {
      setState(() {
        _beats = cachedBeats;
        _areas = cachedAreas;
        _parties = cachedParties;
        _selectedBeatId ??= _beats.first['id']?.toString();
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final masterApi = ref.read(masterApiProvider);
      final results = await Future.wait([
        masterApi.getBeats(),
        masterApi.getAreas(),
        masterApi.getParties(),
      ]);
      final beats = results[0];
      final areas = results[1];
      final parties = results[2];

      await cacheService.saveAll(beats: beats, areas: areas, parties: parties);

      if (!mounted) return;
      setState(() {
        _beats = beats;
        _areas = areas;
        _parties = parties;
        _isOfflineMode = false;
        if (_beats.isNotEmpty && (_selectedBeatId == null || !_beats.any((b) => b['id']?.toString() == _selectedBeatId))) {
          _selectedBeatId = _beats.first['id']?.toString();
        }
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isOfflineMode = true;
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showQuickAddPartyDialog() {
    if (_beats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No route beats found. Please ask your manager or admin to setup beats.')),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final newAreaCtrl = TextEditingController();

    String currentBeatId = _selectedBeatId ?? (_beats.first['id'] as String);
    List<Map<String, dynamic>> beatAreas = _areas.where((a) => a['beat_id'] == currentBeatId).toList();
    String? currentAreaId = (_selectedAreaId != null && beatAreas.any((a) => a['id'] == _selectedAreaId))
        ? _selectedAreaId
        : (beatAreas.isNotEmpty ? beatAreas.first['id'] as String : null);

    bool isCreatingNewArea = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppConstants.primaryOrange.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.add_business_rounded, color: AppConstants.primaryOrange, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Add New Retailer Shop',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Beat Selector
                DropdownButtonFormField<String>(
                  value: currentBeatId,
                  decoration: const InputDecoration(
                    labelText: 'Route Beat *',
                    prefixIcon: Icon(Icons.route_outlined),
                  ),
                  items: _beats.map((b) => DropdownMenuItem(
                    value: b['id'] as String,
                    child: Text(b['name'] as String),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setSheetState(() {
                        currentBeatId = val;
                        beatAreas = _areas.where((a) => a['beat_id'] == currentBeatId).toList();
                        currentAreaId = beatAreas.isNotEmpty ? beatAreas.first['id'] as String : null;
                        if (beatAreas.isEmpty) isCreatingNewArea = true;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),

                // Area Selector or Create Area (Optional)
                if (!isCreatingNewArea) ...[
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          value: currentAreaId,
                          decoration: const InputDecoration(
                            labelText: 'Sub-Area (Optional)',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('No Sub-Area (Direct on Beat)'),
                            ),
                            ...beatAreas.map((a) => DropdownMenuItem<String?>(
                              value: a['id'] as String,
                              child: Text(a['name'] as String),
                            )),
                          ],
                          onChanged: (val) => setSheetState(() => currentAreaId = val),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Add new sub-area',
                        icon: const Icon(Icons.add_circle_outline, color: AppConstants.primaryOrange),
                        onPressed: () => setSheetState(() => isCreatingNewArea = true),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: newAreaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'New Sub-Area Name (Optional)',
                            hintText: 'e.g. Station Road (leave blank to skip)',
                            prefixIcon: Icon(Icons.add_location_alt_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setSheetState(() => isCreatingNewArea = false),
                        child: const Text('Select Existing', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),

                // Shop Name
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Shop / Retailer Name *',
                    hintText: 'Enter shop name',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),

                // Owner Name
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Proprietor / Contact Name',
                    hintText: 'Enter contact name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),

                // Phone
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    hintText: 'Enter mobile number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),

                // Address
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Shop Address / Landmark',
                    hintText: 'Enter shop address',
                    prefixIcon: Icon(Icons.pin_drop_outlined),
                  ),
                ),
                const SizedBox(height: 20),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () async {
                          final name = nameCtrl.text.trim();
                          if (name.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please enter a shop name.')),
                            );
                            return;
                          }

                          String? areaIdToUse = currentAreaId;
                          if (isCreatingNewArea && newAreaCtrl.text.trim().isNotEmpty) {
                            final newAreaName = newAreaCtrl.text.trim();
                            try {
                              final createdArea = await ref.read(masterApiProvider).createArea(
                                beatId: currentBeatId,
                                name: newAreaName,
                              );
                              areaIdToUse = createdArea['id']?.toString() ?? 'area-${DateTime.now().millisecondsSinceEpoch}';
                              _areas.add({
                                'id': areaIdToUse,
                                'beat_id': currentBeatId,
                                'name': newAreaName,
                              });
                            } catch (_) {
                              areaIdToUse = null;
                            }
                          } else if (isCreatingNewArea) {
                            areaIdToUse = null;
                          }

                          Navigator.pop(ctx);
                          setState(() => _isLoading = true);

                          try {
                            final party = await ref.read(masterApiProvider).createParty(
                              beatId: currentBeatId,
                              areaId: areaIdToUse,
                              name: name,
                              ownerName: ownerCtrl.text.trim().isNotEmpty ? ownerCtrl.text.trim() : null,
                              phone: phoneCtrl.text.trim().isNotEmpty ? phoneCtrl.text.trim() : null,
                              address: addrCtrl.text.trim().isNotEmpty ? addrCtrl.text.trim() : null,
                            );

                            final newPartyId = party['id']?.toString() ?? 'party-${DateTime.now().millisecondsSinceEpoch}';
                            final existingIndex = _parties.indexWhere((p) => p['id']?.toString() == newPartyId);
                            if (existingIndex == -1) {
                              _parties.insert(0, {
                                ...party,
                                'id': newPartyId,
                                'beat_id': currentBeatId,
                                'area_id': areaIdToUse,
                                'name': name,
                                'owner_name': ownerCtrl.text.trim(),
                                'phone': phoneCtrl.text.trim(),
                                'address': addrCtrl.text.trim(),
                              });
                            }

                            setState(() {
                              _selectedBeatId = currentBeatId;
                              _selectedAreaId = areaIdToUse;
                              _selectedPartyId = newPartyId;
                              _searchQuery = '';
                              _searchController.clear();
                              _isLoading = false;
                            });

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Retailer "$name" added & selected!'),
                                  backgroundColor: const Color(0xFF16A34A),
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              setState(() => _isLoading = false);
                              final isOffline = e is DioException && e.response == null;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isOffline
                                        ? 'Internet connection is required to add a new retailer.'
                                        : 'Failed to add party. Please try again.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('Add & Select Retailer'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredAreas = _areas
        .where((a) => a['beat_id']?.toString() == _selectedBeatId)
        .toList();

    final filteredParties = _parties.where((p) {
      final matchesBeat = p['beat_id']?.toString() == _selectedBeatId;
      final matchesArea = _selectedAreaId == null || p['area_id']?.toString() == _selectedAreaId;
      final matchesSearch = _searchQuery.isEmpty ||
          ((p['name']?.toString().toLowerCase().contains(_searchQuery.toLowerCase())) ?? false) ||
          ((p['owner_name']?.toString().toLowerCase().contains(_searchQuery.toLowerCase())) ?? false);
      return matchesBeat && matchesArea && matchesSearch;
    }).toList();

    final selectedBeat = _beats.firstWhere(
      (b) => b['id']?.toString() == _selectedBeatId,
      orElse: () => {'id': '', 'name': 'Beat'},
    );
    final selectedArea = _areas.firstWhere(
      (a) => a['id']?.toString() == _selectedAreaId,
      orElse: () => {'id': '', 'name': 'All Areas'},
    );

    final authRole = ref.watch(authNotifierProvider).role ?? 'executive';
    final isManagerOrAdmin = ['super_admin', 'admin', 'manager'].contains(authRole);

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('Select Beat & Retailer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _showQuickAddPartyDialog,
            tooltip: 'Add New Retailer',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchDynamicData,
            tooltip: 'Refresh',
          ),
        ],
      ),
      bottomNavigationBar: _selectedPartyId != null
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardBg,
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -4)),
                ],
              ),
              child: SafeArea(
                child: ElevatedButton(
                  onPressed: () {
                    final selectedParty = _parties.firstWhere(
                      (p) => p['id']?.toString() == _selectedPartyId,
                      orElse: () => {},
                    );
                    if (selectedParty.isEmpty) return;

                    final pAreaId = selectedParty['area_id']?.toString() ?? '';
                    Map<String, dynamic> resolvedArea = {'id': '', 'name': ''};
                    if (selectedParty['area'] is Map) {
                      resolvedArea = Map<String, dynamic>.from(selectedParty['area'] as Map);
                    } else if (pAreaId.isNotEmpty) {
                      resolvedArea = _areas.firstWhere(
                        (a) => a['id']?.toString() == pAreaId,
                        orElse: () => {'id': pAreaId, 'name': ''},
                      );
                    } else if (_selectedAreaId != null) {
                      resolvedArea = selectedArea;
                    }

                    if (widget.onPartySelected != null) {
                      widget.onPartySelected!(selectedBeat, resolvedArea, selectedParty);
                    } else {
                      context.push('/executive/new/products', extra: {
                        'beat': selectedBeat,
                        'area': resolvedArea,
                        'party': selectedParty,
                      });
                    }
                  },
                  child: const Text('Continue to Select Products'),
                ),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _beats.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.storefront_outlined, size: 64, color: AppConstants.primaryOrange),
                        const SizedBox(height: 16),
                        Text(
                          'No Route Beats or Retailers Found',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isManagerOrAdmin
                              ? 'You have not created any Route Beats yet. Add your first beat and shops so orders can be taken.'
                              : 'No beats are registered for your distributor. Ask your manager to setup beats or sync master data.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        if (isManagerOrAdmin) ...[
                          ElevatedButton.icon(
                            onPressed: () async {
                              await context.push('/master/beats');
                              _fetchDynamicData();
                            },
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add Route Beats'),
                          ),
                        ] else ...[
                          ElevatedButton.icon(
                            onPressed: _fetchDynamicData,
                            icon: const Icon(Icons.sync_rounded),
                            label: const Text('Sync Now'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (_isOfflineMode)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: context.softOrange,
                          border: Border(bottom: BorderSide(color: context.softOrangeBorder)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off_rounded, size: 16, color: context.softOrangeText),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Offline mode • Showing saved beats & retailers',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.softOrangeText),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Beat & Area Selector Header
                    Container(
                      color: context.cardBg,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'SELECT ROUTE BEAT',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                  color: context.textSecondary,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _showQuickAddPartyDialog,
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Add Shop', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _beats.map((b) {
                                final isSelected = b['id'] == _selectedBeatId;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(b['name'] as String? ?? 'Beat'),
                                    selected: isSelected,
                                    backgroundColor: context.surfaceBg,
                                    selectedColor: context.brandPrimary,
                                    checkmarkColor: Colors.white,
                                    labelStyle: TextStyle(
                                      color: isSelected ? Colors.white : context.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                    side: BorderSide(
                                      color: isSelected ? context.brandPrimary : context.cardBorder,
                                    ),
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedBeatId = b['id'] as String;
                                        _selectedAreaId = null;
                                        _selectedPartyId = null;
                                      });
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          if (filteredAreas.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: const Text('All Areas'),
                                      selected: _selectedAreaId == null,
                                      backgroundColor: context.surfaceBg,
                                      selectedColor: context.softBlue,
                                      checkmarkColor: context.softBlueText,
                                      side: BorderSide(
                                        color: _selectedAreaId == null ? context.softBlueBorder : context.cardBorder,
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedAreaId == null ? context.softBlueText : context.textPrimary,
                                        fontWeight: _selectedAreaId == null ? FontWeight.bold : FontWeight.w500,
                                        fontSize: 11,
                                      ),
                                      onSelected: (_) => setState(() => _selectedAreaId = null),
                                    ),
                                  ),
                                  ...filteredAreas.map((a) {
                                    final isSelected = a['id'] == _selectedAreaId;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                        label: Text(a['name'] as String? ?? 'Area'),
                                        selected: isSelected,
                                        backgroundColor: context.surfaceBg,
                                        selectedColor: context.softBlue,
                                        checkmarkColor: context.softBlueText,
                                        side: BorderSide(
                                          color: isSelected ? context.softBlueBorder : context.cardBorder,
                                        ),
                                        labelStyle: TextStyle(
                                          color: isSelected ? context.softBlueText : context.textPrimary,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                          fontSize: 11,
                                        ),
                                        onSelected: (_) => setState(() => _selectedAreaId = a['id'] as String),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search retailer shop name...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val.trim()),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Retailers List
                    Expanded(
                      child: filteredParties.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.store_mall_directory_outlined, size: 48, color: AppConstants.textSecondary),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No Retailers in this Beat/Area',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Add shops to this beat so they appear in executive order booking.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      onPressed: _showQuickAddPartyDialog,
                                      icon: const Icon(Icons.add_rounded),
                                      label: const Text('Add Retailer Shop'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: filteredParties.length,
                              itemBuilder: (ctx, i) {
                                final party = filteredParties[i];
                                final isSelected = party['id'] == _selectedPartyId;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: PartyCard(
                                    party: party,
                                    isSelected: isSelected,
                                    onTap: () {
                                      setState(() => _selectedPartyId = party['id'] as String);
                                    },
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
