import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../widgets/party_card.dart';

class SelectBeatPartyScreen extends StatefulWidget {
  final List<Map<String, dynamic>> beats;
  final List<Map<String, dynamic>> areas;
  final List<Map<String, dynamic>> parties;
  final Function(Map<String, dynamic> beat, Map<String, dynamic> area, Map<String, dynamic> party) onPartySelected;

  const SelectBeatPartyScreen({
    super.key,
    required this.beats,
    required this.areas,
    required this.parties,
    required this.onPartySelected,
  });

  @override
  State<SelectBeatPartyScreen> createState() => _SelectBeatPartyScreenState();
}

class _SelectBeatPartyScreenState extends State<SelectBeatPartyScreen> {
  String? _selectedBeatId;
  String? _selectedAreaId;
  String? _selectedPartyId;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.beats.isNotEmpty) {
      _selectedBeatId = widget.beats.first['id'] as String?;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Filter areas by selected beat
    final filteredAreas = widget.areas
        .where((a) => a['beat_id'] == _selectedBeatId)
        .toList();

    // Filter parties by selected beat, area, and search query
    final filteredParties = widget.parties.where((p) {
      final matchesBeat = p['beat_id'] == _selectedBeatId;
      final matchesArea = _selectedAreaId == null || p['area_id'] == _selectedAreaId;
      final matchesSearch = _searchQuery.isEmpty ||
          (p['name'] as String).toLowerCase().contains(_searchQuery.toLowerCase()) ||
          ((p['owner_name'] as String?)?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
      return matchesBeat && matchesArea && matchesSearch;
    }).toList();

    final selectedBeat = widget.beats.firstWhere(
      (b) => b['id'] == _selectedBeatId,
      orElse: () => {'name': 'Select Beat'},
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Booking - Step 1 of 3'),
      ),
      body: Column(
        children: [
          // 3-Step Progress Stepper Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppConstants.borderLight)),
            ),
            child: Row(
              children: [
                _buildStepItem('1. Retailer', isActive: true, isDone: false),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppConstants.textTertiary),
                const SizedBox(width: 8),
                _buildStepItem('2. Products', isActive: false, isDone: false),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppConstants.textTertiary),
                const SizedBox(width: 8),
                _buildStepItem('3. Review', isActive: false, isDone: false),
              ],
            ),
          ),

          // Beat & Area Selection Header
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Beat Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedBeatId,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Beat / Route',
                    prefixIcon: Icon(Icons.map_rounded),
                  ),
                  items: widget.beats.map((b) {
                    return DropdownMenuItem<String>(
                      value: b['id'] as String,
                      child: Text(
                        b['name'] as String,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedBeatId = val;
                      _selectedAreaId = null;
                      _selectedPartyId = null;
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Area Filter Chips (Horizontal Scrollable)
                if (filteredAreas.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All Areas'),
                          selected: _selectedAreaId == null,
                          selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _selectedAreaId == null ? AppConstants.primaryTeal : AppConstants.textPrimary,
                          ),
                          onSelected: (_) => setState(() => _selectedAreaId = null),
                        ),
                        ...filteredAreas.map((a) {
                          final isSelected = _selectedAreaId == a['id'];
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              label: Text(a['name'] as String),
                              selected: isSelected,
                              selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? AppConstants.primaryTeal : AppConstants.textPrimary,
                              ),
                              onSelected: (_) => setState(() => _selectedAreaId = a['id'] as String),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Search Bar with instant debounce/clear
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search retailer by shop or owner name...',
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
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.store_mall_directory_outlined, size: 48, color: AppConstants.textTertiary),
                          const SizedBox(height: 12),
                          const Text(
                            'No retailers found',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _searchQuery.isNotEmpty
                                ? 'No retailer matched "$_searchQuery" in this beat'
                                : 'Try selecting another beat or area',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredParties.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final party = filteredParties[index];
                      final pid = party['id'] as String;
                      final isSelected = _selectedPartyId == pid;

                      return PartyCard(
                        party: party,
                        isSelected: isSelected,
                        onTap: () {
                          setState(() => _selectedPartyId = pid);
                          final area = widget.areas.firstWhere(
                            (a) => a['id'] == party['area_id'],
                            orElse: () => {'id': '', 'name': 'General Area'},
                          );
                          widget.onPartySelected(selectedBeat, area, party);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem(String title, {required bool isActive, required bool isDone}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? AppConstants.primaryTeal : (isDone ? const Color(0xFFCCFBF1) : AppConstants.surfaceLight),
        borderRadius: BorderRadius.circular(AppConstants.chipRadius),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.white : (isDone ? AppConstants.primaryTealDark : AppConstants.textSecondary),
        ),
      ),
    );
  }
}
