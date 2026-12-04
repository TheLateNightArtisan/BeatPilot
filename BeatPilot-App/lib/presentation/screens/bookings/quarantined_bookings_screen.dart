import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';

class QuarantinedBookingsScreen extends ConsumerStatefulWidget {
  const QuarantinedBookingsScreen({super.key});

  @override
  ConsumerState<QuarantinedBookingsScreen> createState() =>
      _QuarantinedBookingsScreenState();
}

class _QuarantinedBookingsScreenState
    extends ConsumerState<QuarantinedBookingsScreen> {
  bool _isLoading = true;
  final Set<String> _busyIds = {};
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _loadQuarantined();
  }

  Future<void> _loadQuarantined() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(masterApiProvider).getQuarantinedBookings();
      if (!mounted) return;
      setState(() {
        _items = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load quarantined bookings.')),
      );
    }
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  Future<void> _handleDecision(Map<String, dynamic> booking, bool approve) async {
    final id = booking['id']?.toString() ?? '';
    final bookingNo = booking['booking_no']?.toString() ?? 'this order';
    if (id.isEmpty || _busyIds.contains(id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: Text(approve ? 'Approve Rescued Order?' : 'Discard Quarantined Order?'),
        content: Text(
          approve
              ? 'Approving $bookingNo restores it as an active order and includes it in daily summaries.'
              : 'Discarding $bookingNo permanently removes it as cancelled and excludes it from reports.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  approve ? AppConstants.successGreen : AppConstants.errorRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? 'Approve Order' : 'Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(id));
    try {
      final api = ref.read(masterApiProvider);
      if (approve) {
        await api.approveQuarantinedBooking(id);
      } else {
        await api.discardQuarantinedBooking(id);
      }
      if (!mounted) return;
      setState(() {
        _items.removeWhere((b) => b['id']?.toString() == id);
        _busyIds.remove(id);
      });
      ref.read(bookingRevisionProvider.notifier).state++;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? '$bookingNo approved and moved to active bookings.'
                : '$bookingNo discarded.',
          ),
          backgroundColor:
              approve ? AppConstants.successGreen : AppConstants.textSecondary,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busyIds.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approve
              ? 'Failed to approve order. Please try again.'
              : 'Failed to discard order. Please try again.'),
          backgroundColor: AppConstants.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('Quarantined Orders'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _loadQuarantined,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 64,
                          color: context.softGreenText,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No Quarantined Orders',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Offline orders rescued from deactivated field executives appear here for review.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadQuarantined,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    itemBuilder: (ctx, i) {
                      final booking = _items[i];
                      final id = booking['id']?.toString() ?? '';
                      final isBusy = _busyIds.contains(id);
                      final bookingNo = booking['booking_no']?.toString() ?? 'Order';
                      final partyName = booking['party_name']?.toString() ?? 'Retailer';
                      final beatName = booking['beat_name']?.toString() ?? '-';
                      final areaName = booking['area_name']?.toString() ?? '-';
                      final execName = booking['executive_name']?.toString() ??
                          booking['created_by_name']?.toString() ??
                          'Deactivated Executive';
                      final totalQty = booking['total_qty']?.toString() ?? '0';
                      final createdAt = _formatDate(
                          booking['device_created_at']?.toString() ??
                              booking['booking_date']?.toString());
                      final rawItems = booking['items'];
                      final lineItems = rawItems is List
                          ? rawItems
                              .whereType<Map>()
                              .map((e) => Map<String, dynamic>.from(e))
                              .toList()
                          : <Map<String, dynamic>>[];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        color: context.cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                          side: BorderSide(color: context.softOrangeBorder),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: context.softOrange,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'QUARANTINED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: context.softOrangeText,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      bookingNo,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$totalQty units',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: context.brandPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                partyName,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$beatName • $areaName',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Executive: $execName • Captured $createdAt',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textTertiary,
                                ),
                              ),
                              if (lineItems.isNotEmpty) ...[
                                const Divider(height: 18),
                                ...lineItems.map((line) {
                                  final prodName = line['product_name']?.toString() ?? 'Product';
                                  final qty = line['qty']?.toString() ?? '0';
                                  final uom = line['unit']?.toString() ??
                                      line['uom']?.toString() ??
                                      '';
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            prodName,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: context.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '$qty $uom'.trim(),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: context.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: isBusy
                                          ? null
                                          : () => _handleDecision(booking, false),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppConstants.errorRed,
                                        side: const BorderSide(
                                            color: AppConstants.errorRed),
                                      ),
                                      icon: const Icon(Icons.delete_outline_rounded,
                                          size: 18),
                                      label: const Text('Discard'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: isBusy
                                          ? null
                                          : () => _handleDecision(booking, true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppConstants.successGreen,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: isBusy
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(Icons.check_circle_outline_rounded,
                                              size: 18),
                                      label: const Text('Approve Order'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class QuarantineAlertCard extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const QuarantineAlertCard({
    super.key,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.softOrange,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: context.softOrangeBorder, width: 1.5),
      ),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: AppConstants.primaryOrange,
          foregroundColor: Colors.white,
          child: Text(
            '$count',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          'Quarantined Orders Need Review',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: context.softOrangeText,
          ),
        ),
        subtitle: Text(
          '$count offline order${count == 1 ? '' : 's'} from deactivated staff awaiting approval or discard.',
          style: TextStyle(fontSize: 12, color: context.textSecondary),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: context.softOrangeText),
      ),
    );
  }
}
