import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../domain/models/booking_draft.dart';
import '../../../providers/auth_provider.dart';

class SelectProductsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> party;
  final Map<String, dynamic> beat;
  final Map<String, dynamic> area;
  final List<Map<String, dynamic>>? initialProducts;

  const SelectProductsScreen({
    super.key,
    required this.party,
    required this.beat,
    required this.area,
    this.initialProducts,
  });

  @override
  ConsumerState<SelectProductsScreen> createState() => _SelectProductsScreenState();
}

class _SelectProductsScreenState extends ConsumerState<SelectProductsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _products = [];
  final Map<String, BookingItemDraft> _selectedItems = {};
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialProducts != null && widget.initialProducts!.isNotEmpty) {
      _products = widget.initialProducts!;
    } else {
      _loadProducts();
    }
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(masterApiProvider).getProducts();
      setState(() {
        _products = list;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _totalSelectedItems =>
      _selectedItems.values.where((item) => item.hasSelection).length;

  int get _totalFullUnits =>
      _selectedItems.values.fold(0, (sum, item) => sum + item.quantity);

  int get _totalLooseUnits =>
      _selectedItems.values.fold(0, (sum, item) => sum + item.looseQuantity);

  int get _totalSinglePieces =>
      _selectedItems.values.fold(0, (sum, item) => sum + item.totalPieces);

  void _showQuantitySheet(Map<String, dynamic> p) {
    final pId = p['id'] as String;
    final pName = p['name'] as String? ?? 'Product';
    final unit = p['unit'] as String? ?? 'Bag';
    final packSize = (p['pack_size'] as num?)?.toInt() ?? 1;
    final secondaryUnit = p['secondary_unit'] as String? ?? 'Nos';

    final currentDraft = _selectedItems[pId] ??
        BookingItemDraft(
          productId: pId,
          productName: pName,
          unit: unit,
          packSize: packSize,
          secondaryUnit: secondaryUnit,
          quantity: 0,
          looseQuantity: 0,
        );

    int currentUnits = currentDraft.quantity;
    int currentLoose = currentDraft.looseQuantity;

    final unitsTextController = TextEditingController(text: currentUnits > 0 ? '$currentUnits' : '0');
    final looseTextController = TextEditingController(text: currentLoose > 0 ? '$currentLoose' : '0');
    final smartTextController = TextEditingController();

    void syncSmartText() {
      if (currentUnits > 0 || currentLoose > 0) {
        if (currentUnits > 0 && currentLoose > 0) {
          smartTextController.text = '$currentUnits.$currentLoose';
        } else if (currentUnits > 0) {
          smartTextController.text = '$currentUnits';
        } else {
          smartTextController.text = '.$currentLoose';
        }
      } else {
        smartTextController.text = '';
      }
    }

    syncSmartText();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomPadding = MediaQuery.of(ctx).viewInsets.bottom;

            void updateValuesFromSmartText(String val) {
              final parsed = BookingItemDraft.parseSmartInput(val, packSize);
              setSheetState(() {
                currentUnits = parsed.units;
                currentLoose = parsed.loose;
                unitsTextController.text = '$currentUnits';
                looseTextController.text = '$currentLoose';
              });
            }

            void onUnitsChanged(String val) {
              final u = int.tryParse(val.trim()) ?? 0;
              setSheetState(() {
                currentUnits = u;
                syncSmartText();
              });
            }

            void onLooseChanged(String val) {
              final raw = int.tryParse(val.trim()) ?? 0;
              setSheetState(() {
                if (packSize > 1 && raw >= packSize) {
                  currentUnits += raw ~/ packSize;
                  currentLoose = raw % packSize;
                  unitsTextController.text = '$currentUnits';
                  looseTextController.text = '$currentLoose';
                  looseTextController.selection = TextSelection.fromPosition(
                    TextPosition(offset: looseTextController.text.length),
                  );
                } else {
                  currentLoose = raw;
                }
                syncSmartText();
              });
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: bottomPadding + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Modal Header
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: context.softOrange,
                          child: Icon(Icons.inventory_2_rounded, color: context.brandSecondary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pName,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                packSize > 1
                                    ? '1 $unit = $packSize $secondaryUnit'
                                    : 'Unit: $unit',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.brandPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: context.textSecondary),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Quick Shorthand Entry (e.g. .24 for 24 nos, 1.24 for 1 bag + 24 nos)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.softBlue,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.softBlueBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.bolt_rounded, size: 16, color: context.softBlueText),
                              const SizedBox(width: 6),
                              Text(
                                'Quick Shorthand Entry (e.g. .24 or 1.24)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: context.softBlueText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: smartTextController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Type 1 for full $unit, or .24 for 24 $secondaryUnit',
                              hintStyle: TextStyle(fontSize: 13, color: context.textSecondary),
                              fillColor: context.inputBg,
                              filled: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.cardBorder),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.cardBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.brandPrimary, width: 2),
                              ),
                            ),
                            onChanged: updateValuesFromSmartText,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Primary Full Units Selector (with Direct Typing)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Full $unit(s):',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: context.textPrimary,
                                ),
                              ),
                              Text(
                                'Type or use + / - buttons',
                                style: TextStyle(fontSize: 11, color: context.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.remove_circle_outline_rounded, color: context.brandPrimary, size: 28),
                          onPressed: currentUnits > 0
                              ? () {
                                  setSheetState(() {
                                    currentUnits--;
                                    unitsTextController.text = '$currentUnits';
                                    syncSmartText();
                                  });
                                }
                              : null,
                        ),
                        SizedBox(
                          width: 76,
                          height: 44,
                          child: TextFormField(
                            controller: unitsTextController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.brandPrimary,
                            ),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: context.inputBg,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.cardBorder),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.cardBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: context.brandPrimary, width: 2),
                              ),
                            ),
                            onChanged: onUnitsChanged,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.add_circle_rounded, color: context.brandPrimary, size: 28),
                          onPressed: () {
                            setSheetState(() {
                              currentUnits++;
                              unitsTextController.text = '$currentUnits';
                              syncSmartText();
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Loose Pieces Selector (with Direct Typing if packSize > 1)
                    if (packSize > 1) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Loose $secondaryUnit(s):',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: context.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Type directly or use + / - (Max ${packSize - 1})',
                                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.remove_circle_outline_rounded, color: context.brandSecondary, size: 28),
                            onPressed: currentLoose > 0
                                ? () {
                                    setSheetState(() {
                                      currentLoose--;
                                      looseTextController.text = '$currentLoose';
                                      syncSmartText();
                                    });
                                  }
                                : null,
                          ),
                          SizedBox(
                            width: 76,
                            height: 44,
                            child: TextFormField(
                              controller: looseTextController,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: context.brandSecondary,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: context.inputBg,
                                contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: context.cardBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: context.cardBorder),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: context.brandSecondary, width: 2),
                                ),
                              ),
                              onChanged: onLooseChanged,
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.add_circle_rounded, color: context.brandSecondary, size: 28),
                            onPressed: () {
                              setSheetState(() {
                                currentLoose++;
                                if (currentLoose >= packSize) {
                                  currentUnits++;
                                  currentLoose = 0;
                                  unitsTextController.text = '$currentUnits';
                                }
                                looseTextController.text = '$currentLoose';
                                syncSmartText();
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Quick Loose Preset Chips
                      Wrap(
                        spacing: 8,
                        children: [
                          if (packSize >= 2)
                            ActionChip(
                              backgroundColor: context.softBlue,
                              side: BorderSide(color: context.softBlueBorder),
                              label: Text('+${packSize ~/ 2} (Half)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.softBlueText)),
                              onPressed: () {
                                setSheetState(() {
                                  currentLoose += packSize ~/ 2;
                                  if (currentLoose >= packSize) {
                                    currentUnits += currentLoose ~/ packSize;
                                    currentLoose = currentLoose % packSize;
                                    unitsTextController.text = '$currentUnits';
                                  }
                                  looseTextController.text = '$currentLoose';
                                  syncSmartText();
                                });
                              },
                            ),
                          if (packSize >= 4)
                            ActionChip(
                              backgroundColor: context.softBlue,
                              side: BorderSide(color: context.softBlueBorder),
                              label: Text('+${packSize ~/ 4} (Quarter)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.softBlueText)),
                              onPressed: () {
                                setSheetState(() {
                                  currentLoose += packSize ~/ 4;
                                  if (currentLoose >= packSize) {
                                    currentUnits += currentLoose ~/ packSize;
                                    currentLoose = currentLoose % packSize;
                                    unitsTextController.text = '$currentUnits';
                                  }
                                  looseTextController.text = '$currentLoose';
                                  syncSmartText();
                                });
                              },
                            ),
                          if (currentLoose > 0)
                            ActionChip(
                              label: Text('Clear Loose', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.softRedText)),
                              backgroundColor: context.softRed,
                              side: BorderSide(color: context.softRedBorder),
                              onPressed: () {
                                setSheetState(() {
                                  currentLoose = 0;
                                  looseTextController.text = '0';
                                  syncSmartText();
                                });
                              },
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Live Order Summary Box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (currentUnits > 0 || currentLoose > 0) ? context.softGreen : context.surfaceBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (currentUnits > 0 || currentLoose > 0) ? context.softGreenBorder : context.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            (currentUnits > 0 || currentLoose > 0) ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                            color: (currentUnits > 0 || currentLoose > 0) ? context.softGreenText : context.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (currentUnits > 0 || currentLoose > 0)
                                  ? (packSize > 1
                                      ? 'Selected: $currentUnits $unit + $currentLoose $secondaryUnit = ${(currentUnits * packSize) + currentLoose} total $secondaryUnit'
                                      : 'Selected: $currentUnits $unit')
                                  : 'No quantity selected (Item will be removed)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: (currentUnits > 0 || currentLoose > 0) ? context.softGreenText : context.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Apply Button
                    ElevatedButton(
                      onPressed: () {
                        FocusScope.of(ctx).unfocus();
                        setState(() {
                          if (currentUnits <= 0 && currentLoose <= 0) {
                            _selectedItems.remove(pId);
                          } else {
                            _selectedItems[pId] = BookingItemDraft(
                              productId: pId,
                              productName: pName,
                              unit: unit,
                              packSize: packSize,
                              secondaryUnit: secondaryUnit,
                              quantity: currentUnits,
                              looseQuantity: currentLoose,
                            );
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.primaryOrange,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 48),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Apply Quantity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final partyName = widget.party['name'] as String? ?? 'Retailer Shop';
    final beatName = widget.beat['name'] as String? ?? '';
    final areaName = widget.area['name'] as String? ?? '';

    final filteredProducts = _products.where((p) {
      if (_searchQuery.isEmpty) return true;
      final name = (p['name'] as String?)?.toLowerCase() ?? '';
      return name.contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(partyName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (beatName.isNotEmpty || areaName.isNotEmpty)
              Text(
                '$beatName • $areaName',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
      ),
      bottomNavigationBar: (_totalFullUnits > 0 || _totalLooseUnits > 0)
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: context.cardBg,
                border: Border(top: BorderSide(color: context.cardBorder)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(context.isDark ? 0.35 : 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _totalLooseUnits > 0
                                  ? '$_totalFullUnits units + $_totalLooseUnits loose'
                                  : '$_totalFullUnits units',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppConstants.royalBlue,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$_totalSelectedItems products • $_totalSinglePieces total items',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final draft = BookingDraft(
                              partyId: widget.party['id'] as String? ?? '',
                              partyName: partyName,
                              beatId: widget.beat['id'] as String? ?? '',
                              beatName: beatName,
                              areaId: widget.area['id'] as String? ?? '',
                              areaName: areaName,
                              items: _selectedItems,
                            );

                            context.push('/executive/new/review', extra: draft);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.primaryOrange,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(116, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                          label: const Text(
                            'Review',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : filteredProducts.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 56, color: AppConstants.royalBlue),
                        const SizedBox(height: 16),
                        const Text(
                          'No Products Available',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Sync with server to load your vendor catalog products.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadProducts,
                          icon: const Icon(Icons.sync_rounded),
                          label: const Text('Sync Products'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Container(
                      color: context.cardBg,
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search products by name...',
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
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 90),
                        itemCount: filteredProducts.length,
                        itemBuilder: (ctx, i) {
                          final p = filteredProducts[i];
                          final pId = p['id'] as String;
                          final unit = p['unit'] as String? ?? 'Bag';
                          final packSize = (p['pack_size'] as num?)?.toInt() ?? 1;
                          final secondaryUnit = p['secondary_unit'] as String? ?? 'Nos';
                          final itemDraft = _selectedItems[pId];
                          final isSelected = itemDraft != null && itemDraft.hasSelection;

                          return Card(
                            color: context.cardBg,
                            elevation: isSelected ? 2 : 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                              side: BorderSide(
                                color: isSelected ? context.brandSecondary : context.cardBorder,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isSelected
                                            ? context.softOrange
                                            : context.softBlue,
                                        child: Icon(
                                          Icons.inventory_2_rounded,
                                          color: isSelected ? context.brandSecondary : context.brandPrimary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p['name'] as String? ?? 'Product',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: context.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: context.softBlue,
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(color: context.softBlueBorder),
                                                  ),
                                                  child: Text(
                                                    packSize > 1 ? '1 $unit = $packSize $secondaryUnit' : 'Unit: $unit',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.bold,
                                                      color: context.softBlueText,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Stepper Buttons
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (isSelected) ...[
                                            IconButton(
                                              icon: Icon(Icons.remove_circle_outline_rounded, color: context.brandPrimary),
                                              onPressed: () {
                                                setState(() {
                                                  if (itemDraft.quantity > 0) {
                                                    itemDraft.quantity--;
                                                    if (!itemDraft.hasSelection) {
                                                      _selectedItems.remove(pId);
                                                    }
                                                  } else if (itemDraft.looseQuantity > 0) {
                                                    itemDraft.looseQuantity = 0;
                                                    if (!itemDraft.hasSelection) {
                                                      _selectedItems.remove(pId);
                                                    }
                                                  }
                                                });
                                              },
                                            ),
                                          ],
                                          IconButton(
                                            icon: Icon(Icons.add_circle_rounded, color: context.brandPrimary),
                                            onPressed: () {
                                              setState(() {
                                                if (itemDraft == null) {
                                                  _selectedItems[pId] = BookingItemDraft(
                                                    productId: pId,
                                                    productName: p['name'] as String? ?? 'Product',
                                                    unit: unit,
                                                    packSize: packSize,
                                                    secondaryUnit: secondaryUnit,
                                                    quantity: 1,
                                                  );
                                                } else {
                                                  itemDraft.quantity++;
                                                }
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  // Quantity Display / Custom Loose Button Row
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      if (isSelected)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: context.softOrange,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: context.softOrangeBorder),
                                          ),
                                          child: Text(
                                            itemDraft.displayQuantity,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: context.softOrangeText,
                                            ),
                                          ),
                                        )
                                      else
                                        Text('0 selected', style: TextStyle(fontSize: 11, color: context.textSecondary)),

                                      TextButton.icon(
                                        onPressed: () => _showQuantitySheet(p),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        icon: Icon(Icons.edit_note_rounded, size: 16, color: context.brandPrimary),
                                        label: Text(
                                          packSize > 1 ? 'Add Loose / .nos' : 'Custom Qty',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.brandPrimary),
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
                  ],
                ),
    );
  }
}
