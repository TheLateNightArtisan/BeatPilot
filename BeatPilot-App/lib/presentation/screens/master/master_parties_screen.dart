import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';

class MasterPartiesScreen extends ConsumerStatefulWidget {
  const MasterPartiesScreen({super.key});

  @override
  ConsumerState<MasterPartiesScreen> createState() => _MasterPartiesScreenState();
}

class _MasterPartiesScreenState extends ConsumerState<MasterPartiesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _parties = [];
  List<Map<String, dynamic>> _beats = [];
  List<Map<String, dynamic>> _areas = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final parties = await masterApi.getParties();
      final beats = await masterApi.getBeats();
      final areas = await masterApi.getAreas();
      setState(() {
        _parties = parties;
        _beats = beats;
        _areas = areas;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load parties.')),
        );
      }
    }
  }

  void _showAddPartyDialog() {
    if (_beats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create at least one Beat and Area before adding a Retailer shop.')),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addrCtrl = TextEditingController();

    String selectedBeatId = _beats.first['id'] as String;
    List<Map<String, dynamic>> filteredAreas = _areas.where((a) => a['beat_id'] == selectedBeatId).toList();
    String? selectedAreaId = filteredAreas.isNotEmpty ? filteredAreas.first['id'] as String : null;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Text('Add Retailer / Shop', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedBeatId,
                  decoration: const InputDecoration(labelText: 'Route Beat *'),
                  items: _beats.map((b) => DropdownMenuItem(
                    value: b['id'] as String,
                    child: Text(b['name'] as String),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedBeatId = val;
                        filteredAreas = _areas.where((a) => a['beat_id'] == selectedBeatId).toList();
                        selectedAreaId = filteredAreas.isNotEmpty ? filteredAreas.first['id'] as String : null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedAreaId,
                  decoration: const InputDecoration(labelText: 'Sub-Area *'),
                  items: filteredAreas.map((a) => DropdownMenuItem(
                    value: a['id'] as String,
                    child: Text(a['name'] as String),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedAreaId = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Shop / Business Name *', hintText: 'e.g. Krishna Kirana'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(labelText: 'Owner / Contact Person', hintText: 'e.g. Ramesh Patel'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number', hintText: 'e.g. 9876543210'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Address', hintText: 'Shop 12, Clock Tower'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty || selectedAreaId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Shop name and area are required')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                setState(() => _isLoading = true);
                try {
                  await ref.read(masterApiProvider).createParty(
                    beatId: selectedBeatId,
                    areaId: selectedAreaId!,
                    name: name,
                    ownerName: ownerCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    address: addrCtrl.text.trim(),
                  );
                  await _loadData();
                } catch (_) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not add shop.')),
                    );
                  }
                }
              },
              child: const Text('Add Shop'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Retailers & Parties'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadData),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPartyDialog,
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Add Retailer'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _parties.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.storefront_outlined, size: 64, color: Color(0xFF16A34A)),
                        const SizedBox(height: 16),
                        Text(
                          'No Retailers Added Yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add the shops and retailers on your beats so executives can select them to take orders.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _showAddPartyDialog,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add First Retailer'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _parties.length,
                  itemBuilder: (ctx, i) {
                    final party = _parties[i];
                    final beat = party['beat']?['name'] ?? '';
                    final area = party['area']?['name'] ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    party['name'] ?? 'Shop',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                                  ),
                                ),
                                if (party['phone'] != null && party['phone'].toString().isNotEmpty)
                                  Text(
                                    party['phone'].toString(),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppConstants.royalBlue),
                                  ),
                              ],
                            ),
                            if (party['owner_name'] != null && party['owner_name'].toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Prop: ${party['owner_name']}', style: TextStyle(fontSize: 13, color: context.textSecondary)),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.route_outlined, size: 14, color: AppConstants.primaryOrange),
                                const SizedBox(width: 4),
                                Text(beat.isNotEmpty ? beat : 'Beat', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                const SizedBox(width: 8),
                                const Icon(Icons.location_on_outlined, size: 14, color: AppConstants.royalBlue),
                                const SizedBox(width: 4),
                                Text(area.isNotEmpty ? area : 'Area', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
