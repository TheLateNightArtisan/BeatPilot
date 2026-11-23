import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';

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
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.beats.isNotEmpty) {
      _selectedBeatId = widget.beats.first['id'] as String?;
    }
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
          (p['name'] as String).toLowerCase().contains(_searchQuery.toLowerCase());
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
          // Stepper Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: Row(
              children: [
                _buildStepPill('1. Party', isActive: true, isDone: false),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios, size: 12, color: AppConstants.textSecondary),
                const SizedBox(width: 8),
                _buildStepPill('2. Products', isActive: false, isDone: false),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios, size: 12, color: AppConstants.textSecondary),
                const SizedBox(width: 8),
                _buildStepPill('3. Review', isActive: false, isDone: false),
              ],
            ),
          ),
          const Divider(height: 1),

          // Filters Card
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Beat Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedBeatId,
                  decoration: const InputDecoration(labelText: 'Select Beat / Route'),
                  items: widget.beats.map((b) {
                    return DropdownMenuItem<String>(
                      value: b['id'] as String,
                      child: Text(b['name'] as String),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedBeatId = val;
                      _selectedAreaId = null; // reset area when beat changes
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Area Filter Chips
                if (filteredAreas.isNotEmpty)
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filteredAreas.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        if (idx == 0) {
                          return ChoiceChip(
                            label: const Text('All Areas'),
                            selected: _selectedAreaId == null,
                            onSelected: (_) => setState(() => _selectedAreaId = null),
                          );
                        }
                        final area = filteredAreas[idx - 1];
                        final isSelected = _selectedAreaId == area['id'];
                        return ChoiceChip(
                          label: Text(area['name'] as String),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedAreaId = selected ? (area['id'] as String) : null;
                            });
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 12),

                // Search Field
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search shop or party name...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Parties List
          Expanded(
            child: filteredParties.isEmpty
                ? const Center(
                    child: Text(
                      'No parties found for selected filters',
                      style: TextStyle(color: AppConstants.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredParties.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final party = filteredParties[index];
                      final area = widget.areas.firstWhere(
                        (a) => a['id'] == party['area_id'],
                        orElse: () => {'name': 'General Area'},
                      );

                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppConstants.primaryTealLight,
                            child: Icon(Icons.storefront_rounded, color: Colors.white),
                          ),
                          title: Text(
                            party['name'] as String,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${area['name']} • ${party['address'] ?? 'No address'}'),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                          onTap: () {
                            widget.onPartySelected(selectedBeat, area, party);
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

  Widget _buildStepPill(String label, {required bool isActive, required bool isDone}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? AppConstants.primaryTeal
            : (isDone ? AppConstants.successGreen : const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isActive || isDone ? Colors.white : AppConstants.textSecondary,
        ),
      ),
    );
  }
}
