import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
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
      _selectedBeatId = _beats.first['id'] as String?;
    } else {
      _fetchDynamicData();
    }
  }

  Future<void> _fetchDynamicData() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final beats = await masterApi.getBeats();
      final areas = await masterApi.getAreas();
      final parties = await masterApi.getParties();
      setState(() {
        _beats = beats;
        _areas = areas;
        _parties = parties;
        if (_beats.isNotEmpty) {
          _selectedBeatId = _beats.first['id'] as String?;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredAreas = _areas
        .where((a) => a['beat_id'] == _selectedBeatId)
        .toList();

    final filteredParties = _parties.where((p) {
      final matchesBeat = p['beat_id'] == _selectedBeatId;
      final matchesArea = _selectedAreaId == null || p['area_id'] == _selectedAreaId;
      final matchesSearch = _searchQuery.isEmpty ||
          ((p['name'] as String?)?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false) ||
          ((p['owner_name'] as String?)?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
      return matchesBeat && matchesArea && matchesSearch;
    }).toList();

    final selectedBeat = _beats.firstWhere(
      (b) => b['id'] == _selectedBeatId,
      orElse: () => {'id': '', 'name': 'Beat'},
    );
    final selectedArea = _areas.firstWhere(
      (a) => a['id'] == _selectedAreaId,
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
                    final selectedParty = _parties.firstWhere((p) => p['id'] == _selectedPartyId);
                    if (widget.onPartySelected != null) {
                      widget.onPartySelected!(selectedBeat, selectedArea, selectedParty);
                    } else {
                      context.push('/executive/new/products', extra: {
                        'beat': selectedBeat,
                        'area': selectedArea,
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
                              if (isManagerOrAdmin)
                                TextButton(
                                  onPressed: () async {
                                    await context.push('/master/parties');
                                    _fetchDynamicData();
                                  },
                                  child: const Text('+ Add Shop', style: TextStyle(fontSize: 12)),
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
                                    selectedColor: AppConstants.deepBlue,
                                    labelStyle: TextStyle(
                                      color: isSelected ? Colors.white : context.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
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
                                      selectedColor: AppConstants.royalBlue,
                                      labelStyle: TextStyle(
                                        color: _selectedAreaId == null ? Colors.white : context.textPrimary,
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
                                        selectedColor: AppConstants.royalBlue,
                                        labelStyle: TextStyle(
                                          color: isSelected ? Colors.white : context.textPrimary,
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
                                    if (isManagerOrAdmin) ...[
                                      const SizedBox(height: 16),
                                      ElevatedButton.icon(
                                        onPressed: () async {
                                          await context.push('/master/parties');
                                          _fetchDynamicData();
                                        },
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('Add Retailer Shop'),
                                      ),
                                    ],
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

                                return Card(
                                  color: context.cardBg,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                                    side: BorderSide(
                                      color: isSelected ? AppConstants.royalBlue : (context.isDark ? AppConstants.borderDark : AppConstants.borderLight),
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: ListTile(
                                    onTap: () {
                                      setState(() => _selectedPartyId = party['id'] as String);
                                    },
                                    leading: CircleAvatar(
                                      backgroundColor: isSelected ? AppConstants.royalBlue : (context.isDark ? AppConstants.surfaceDark : AppConstants.softBlueTint),
                                      child: Icon(
                                        Icons.storefront_rounded,
                                        color: isSelected ? Colors.white : AppConstants.royalBlue,
                                      ),
                                    ),
                                    title: Text(
                                      party['name'] as String? ?? 'Shop',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary),
                                    ),
                                    subtitle: Text(
                                      '${party['owner_name'] ?? 'Owner'} • ${party['phone'] ?? ''}',
                                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                                    ),
                                    trailing: isSelected
                                        ? const Icon(Icons.check_circle_rounded, color: AppConstants.royalBlue)
                                        : null,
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
