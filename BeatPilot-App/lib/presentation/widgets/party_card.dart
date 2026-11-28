import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

class PartyCard extends StatelessWidget {
  final Map<String, dynamic> party;
  final bool isSelected;
  final VoidCallback onTap;

  const PartyCard({
    super.key,
    required this.party,
    this.isSelected = false,
    required this.onTap,
  });

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'SH';
  }

  @override
  Widget build(BuildContext context) {
    final name = party['name'] as String? ?? 'Unnamed Retailer';
    final owner = party['owner_name'] as String?;
    final address = party['address'] as String?;
    final phone = party['phone'] as String?;
    final areaName = party['area_name'] as String?;
    final initials = _getInitials(name);

    return Card(
      color: context.cardBg,
      elevation: isSelected ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(
          color: isSelected ? context.brandPrimary : context.cardBorder,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar with shop initials
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? context.brandPrimary : context.softBlue,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? context.brandPrimary : context.softBlueBorder,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : context.softBlueText,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Shop Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (owner != null && owner.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Owner: $owner',
                        style: TextStyle(fontSize: 13, color: context.textSecondary),
                      ),
                    ],
                    if (address != null && address.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        address,
                        style: TextStyle(fontSize: 12, color: context.textTertiary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (areaName != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: context.surfaceBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: context.cardBorder),
                            ),
                            child: Text(
                              areaName,
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (phone != null && phone.isNotEmpty) ...[
                          Icon(Icons.phone_rounded, size: 12, color: context.brandPrimary),
                          const SizedBox(width: 4),
                          Text(
                            phone,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: context.brandPrimary),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Selection Radio Indicator
              Radio<bool>(
                value: true,
                groupValue: isSelected ? true : null,
                onChanged: (_) => onTap(),
                activeColor: context.brandPrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
