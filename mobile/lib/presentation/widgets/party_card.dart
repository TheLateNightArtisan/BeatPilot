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
      elevation: isSelected ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(
          color: isSelected ? AppConstants.primaryTeal : AppConstants.borderLight,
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
                  color: isSelected ? AppConstants.primaryTeal : const Color(0xFFCCFBF1),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : AppConstants.primaryTealDark,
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
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (owner != null && owner.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Owner: $owner',
                        style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                      ),
                    ],
                    if (address != null && address.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        address,
                        style: const TextStyle(fontSize: 12, color: AppConstants.textTertiary),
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
                              color: AppConstants.surfaceLight,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppConstants.borderLight),
                            ),
                            child: Text(
                              areaName,
                              style: const TextStyle(fontSize: 11, color: AppConstants.textSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (phone != null && phone.isNotEmpty) ...[
                          Icon(Icons.phone_rounded, size: 12, color: AppConstants.primaryTeal),
                          const SizedBox(width: 4),
                          Text(
                            phone,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppConstants.primaryTeal),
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
                activeColor: AppConstants.primaryTeal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
