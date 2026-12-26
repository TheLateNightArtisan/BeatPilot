import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/booking_register_export_service.dart';
import '../../data/local/master_cache_service.dart';
import '../../data/repositories/booking_repository.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';

class ExportRegisterSheet extends ConsumerStatefulWidget {
  const ExportRegisterSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ExportRegisterSheet(),
    );
  }

  @override
  ConsumerState<ExportRegisterSheet> createState() => _ExportRegisterSheetState();
}

class _ExportRegisterSheetState extends ConsumerState<ExportRegisterSheet> {
  String _period = 'daily'; // daily | weekly | monthly | custom
  String _format = 'pdf'; // pdf | xlsx
  String _pageMode = 'auto_pack'; // auto_pack | one_per_page
  bool _includeZeroItems = true;
  DateTime _anchorDate = DateTime.now();
  DateTime _customFromDate = DateTime.now().subtract(const Duration(days: 6));
  DateTime _customToDate = DateTime.now();

  String? _selectedBeatId;
  String? _selectedPartyId;
  String? _selectedExecutiveId;

  List<Map<String, dynamic>> _beats = [];
  List<Map<String, dynamic>> _parties = [];
  List<Map<String, dynamic>> _executives = [];
  bool _isGenerating = false;

  bool get _isAdminOrManager {
    final role = ref.read(authNotifierProvider).role ?? 'executive';
    return ['super_admin', 'admin', 'manager'].contains(role);
  }

  @override
  void initState() {
    super.initState();
    _loadFilters();
  }

  Future<void> _loadFilters() async {
    try {
      final cache = ref.read(masterCacheServiceProvider);
      final cached = await cache.loadAll();
      final cachedBeats = (cached['beats'] as List<Map<String, dynamic>>?) ?? [];
      final cachedParties = (cached['parties'] as List<Map<String, dynamic>>?) ?? [];
      if (mounted && (cachedBeats.isNotEmpty || cachedParties.isNotEmpty)) {
        setState(() {
          _beats = cachedBeats;
          _parties = cachedParties;
        });
      }

      final masterApi = ref.read(masterApiProvider);
      final beats = await masterApi.getBeats();
      final parties = await masterApi.getParties();
      List<Map<String, dynamic>> execs = [];
      if (_isAdminOrManager) {
        execs = await masterApi.getExecutives();
      }
      if (!mounted) return;
      setState(() {
        _beats = beats;
        _parties = parties;
        _executives = execs;
      });
    } catch (_) {
      // Offline fallback uses cached beats and parties cleanly
    }
  }

  ({String fromDate, String toDate}) _resolveDates() {
    final fmt = DateFormat('yyyy-MM-dd');
    if (_period == 'custom') {
      return (fromDate: fmt.format(_customFromDate), toDate: fmt.format(_customToDate));
    }
    final endStr = fmt.format(_anchorDate);
    if (_period == 'weekly') {
      final start = _anchorDate.subtract(const Duration(days: 6));
      return (fromDate: fmt.format(start), toDate: endStr);
    }
    if (_period == 'monthly') {
      final start = DateTime(_anchorDate.year, _anchorDate.month, 1);
      return (fromDate: fmt.format(start), toDate: endStr);
    }
    return (fromDate: endStr, toDate: endStr);
  }

  Future<void> _runExport({required bool shareAfter}) async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);

    try {
      final auth = ref.read(authNotifierProvider);
      final dates = _resolveDates();
      final beatLabel = _selectedBeatId == null
          ? 'All Beats'
          : (_beats.firstWhere(
                (b) => b['id']?.toString() == _selectedBeatId,
                orElse: () => {'name': 'Beat'},
              )['name']?.toString() ??
              'Beat');

      Uint8List bytes;

      if (_isAdminOrManager) {
        // Multi-executive reports come from backend engine
        final rawBytes = await ref.read(masterApiProvider).exportBookingRegisterBytes(
          format: _format,
          period: _period,
          fromDate: dates.fromDate,
          toDate: dates.toDate,
          beatId: _selectedBeatId,
          partyId: _selectedPartyId,
          executiveId: _selectedExecutiveId,
          includeZeroItems: _includeZeroItems,
          pageMode: _pageMode,
        );
        bytes = Uint8List.fromList(rawBytes);
      } else {
        // Executive: sync silently first if online, then build directly on-device so offline & pending orders work seamlessly!
        try {
          await ref.read(syncProvider.notifier).syncNow(silent: true);
        } catch (_) {}

        final cacheService = ref.read(masterCacheServiceProvider);
        var cached = await cacheService.loadAll();
        var products = (cached['products'] as List<Map<String, dynamic>>?) ?? [];
        if (products.isEmpty) {
          try {
            products = await ref.read(masterApiProvider).getProducts();
            await cacheService.saveAll(products: products);
          } catch (_) {}
        }

        final bookings = await ref.read(bookingRepositoryProvider).getExecutiveBookings(
              executiveId: auth.userId,
            );

        bytes = await BookingRegisterExportService.buildOfflineRegister(
          format: _format,
          period: _period,
          fromDate: dates.fromDate,
          toDate: dates.toDate,
          tenantName: auth.tenantName ?? 'BeatPilot',
          executiveName: auth.name ?? 'Executive',
          beatLabel: beatLabel,
          beatId: _selectedBeatId,
          partyId: _selectedPartyId,
          products: products,
          bookings: bookings,
          includeZeroItems: _includeZeroItems,
          pageMode: _pageMode,
        );
      }

      if (bytes.isEmpty) {
        throw Exception('Generated export file was empty.');
      }

      final fileName = 'BeatPilot_${_period}_${dates.fromDate}.${_format}';
      final subject = 'BeatPilot ${_period.toUpperCase()} Booking Register (${dates.fromDate} to ${dates.toDate})';

      if (shareAfter) {
        await BookingRegisterExportService.shareBytes(
          bytes: bytes,
          fileName: fileName,
          format: _format,
          subject: subject,
        );
      } else {
        final savedPath = await BookingRegisterExportService.saveBytesToDevice(
          bytes: bytes,
          fileName: fileName,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.successGreen,
            content: Text(
              savedPath != null ? 'Saved $fileName successfully!' : 'Save cancelled.',
            ),
          ),
        );
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.errorRed,
          content: Text(
            _isAdminOrManager
                ? 'Export failed. Check internet connection for multi-executive report.'
                : 'Failed to generate export: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _pickDate() async {
    if (_period == 'custom') {
      final picked = await showDateRangePicker(
        context: context,
        initialDateRange: DateTimeRange(start: _customFromDate, end: _customToDate),
        firstDate: DateTime(2024),
        lastDate: DateTime.now().add(const Duration(days: 7)),
      );
      if (picked != null) {
        setState(() {
          _customFromDate = picked.start;
          _customToDate = picked.end;
        });
      }
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchorDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) {
      setState(() => _anchorDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = _resolveDates();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: context.softBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.table_chart_rounded, color: context.brandPrimary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Export Booking Register',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        Text(
                          _isAdminOrManager
                              ? 'A4 Landscape PDF & Excel (.xlsx)'
                              : 'Offline-Ready • Your Orders Only',
                          style: TextStyle(fontSize: 11, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Period Selector
            Text('REPORT PERIOD',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.textSecondary)),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final entry in [('daily', 'Daily'), ('weekly', 'Weekly'), ('monthly', 'Monthly'), ('custom', 'Custom')])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: ChoiceChip(
                        label: Center(child: Text(entry.$2)),
                        selected: _period == entry.$1,
                        backgroundColor: context.surfaceBg,
                        selectedColor: context.brandPrimary,
                        checkmarkColor: Colors.white,
                        side: BorderSide(
                          color: _period == entry.$1 ? context.brandPrimary : context.cardBorder,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _period == entry.$1 ? Colors.white : context.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _period = entry.$1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Date Display & Picker
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(
                dates.fromDate == dates.toDate
                    ? 'Date: ${dates.fromDate}'
                    : 'Range: ${dates.fromDate} → ${dates.toDate}',
              ),
            ),
            const SizedBox(height: 12),

            // Executive Selector (Admin & Manager only)
            if (_isAdminOrManager) ...[
              DropdownButtonFormField<String?>(
                value: _selectedExecutiveId,
                decoration: const InputDecoration(
                  labelText: 'Executive Filter',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Executives'),
                  ),
                  ..._executives.map((ex) => DropdownMenuItem<String?>(
                        value: ex['id']?.toString(),
                        child: Text(ex['name']?.toString() ?? 'Executive'),
                      )),
                ],
                onChanged: (val) => setState(() => _selectedExecutiveId = val),
              ),
              const SizedBox(height: 12),
            ],

            // Beat Filter (Optional)
            DropdownButtonFormField<String?>(
              value: _selectedBeatId,
              decoration: const InputDecoration(
                labelText: 'Beat Filter (Optional)',
                prefixIcon: Icon(Icons.route_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Beats'),
                ),
                ..._beats.map((b) => DropdownMenuItem<String?>(
                      value: b['id']?.toString(),
                      child: Text(b['name']?.toString() ?? 'Beat'),
                    )),
              ],
              onChanged: (val) => setState(() {
                _selectedBeatId = val;
                _selectedPartyId = null;
              }),
            ),
            const SizedBox(height: 12),

            // Party / Retailer Filter (Optional)
            DropdownButtonFormField<String?>(
              value: _selectedPartyId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Party / Retailer Filter (Optional)',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Parties'),
                ),
                ..._parties
                    .where((p) => _selectedBeatId == null || p['beat_id']?.toString() == _selectedBeatId)
                    .map((p) => DropdownMenuItem<String?>(
                          value: p['id']?.toString(),
                          child: Text(
                            p['name']?.toString() ?? 'Party',
                            overflow: TextOverflow.ellipsis,
                          ),
                        )),
              ],
              onChanged: (val) => setState(() => _selectedPartyId = val),
            ),
            const SizedBox(height: 14),

            // Export File Format
            Text('EXPORT FORMAT',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.textSecondary)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('A4 Landscape PDF')),
                    selected: _format == 'pdf',
                    backgroundColor: context.surfaceBg,
                    selectedColor: AppConstants.accentOrangeDark,
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                      color: _format == 'pdf' ? AppConstants.accentOrangeDark : context.cardBorder,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _format == 'pdf' ? Colors.white : context.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _format = 'pdf'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Excel (.xlsx)')),
                    selected: _format == 'xlsx',
                    backgroundColor: context.surfaceBg,
                    selectedColor: const Color(0xFF15803D),
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                      color: _format == 'xlsx' ? const Color(0xFF15803D) : context.cardBorder,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _format == 'xlsx' ? Colors.white : context.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _format = 'xlsx'),
                  ),
                ),
              ],
            ),

            if (_format == 'pdf' && _period != 'daily') ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _pageMode,
                decoration: const InputDecoration(
                  labelText: 'Multi-Day A4 Page Layout',
                  prefixIcon: Icon(Icons.view_agenda_outlined),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'auto_pack',
                    child: Text('Auto-Pack Light Days on 1 Page (Save Paper)'),
                  ),
                  DropdownMenuItem(
                    value: 'one_per_page',
                    child: Text('Separate Page Per Day'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _pageMode = val);
                },
              ),
            ],

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Include All Catalog Products',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary),
              ),
              subtitle: Text(
                _includeZeroItems
                    ? 'Fixed 22–25 item columns including zero-order items'
                    : 'Only products with booked quantities',
                style: TextStyle(fontSize: 11, color: context.textSecondary),
              ),
              value: _includeZeroItems,
              onChanged: (v) => setState(() => _includeZeroItems = v),
            ),

            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isGenerating ? null : () => _runExport(shareAfter: false),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Save File'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isGenerating ? null : () => _runExport(shareAfter: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryOrange,
                      foregroundColor: Colors.white,
                    ),
                    icon: _isGenerating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.share_rounded, size: 18),
                    label: Text(_isGenerating ? 'Preparing...' : 'Share (WhatsApp / Mail)'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
