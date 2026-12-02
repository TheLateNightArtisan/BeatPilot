import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';

/// Shared modal bottom sheet for CSV bulk import across Master Data screens.
class BulkCsvUploadSheet {
  static Future<void> show({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String sampleCsv,
    required String hintCsv,
    required Color accentColor,
    required String entityPluralLabel,
    required List<Map<String, dynamic>> Function(String csvText) parser,
    required String Function(Map<String, dynamic> row) previewFormatter,
    required Future<Map<String, dynamic>> Function(List<Map<String, dynamic>> rows, String rawCsv) onSubmit,
    required VoidCallback onCompleted,
  }) {
    final csvTextCtrl = TextEditingController();
    String? pickedFileName;
    List<Map<String, dynamic>> parsedRows = [];
    bool isProcessing = false;

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void updatePreview(String text) {
            final parsed = parser(text);
            setSheetState(() => parsedRows = parsed);
          }

          return Padding(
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
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.upload_file_rounded, color: accentColor, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                title,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final result = await FilePicker.platform.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['csv', 'txt'],
                                withData: true,
                              );
                              if (result != null && result.files.isNotEmpty) {
                                final file = result.files.first;
                                String content = '';
                                if (file.bytes != null) {
                                  content = utf8.decode(file.bytes!);
                                } else if (!kIsWeb && file.path != null) {
                                  content = await File(file.path!).readAsString();
                                }
                                csvTextCtrl.text = content;
                                setSheetState(() => pickedFileName = file.name);
                                updatePreview(content);
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error reading file: $e')),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.folder_open_rounded),
                          label: Text(pickedFileName ?? 'Choose CSV File'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Copy Sample CSV Format',
                        icon: const Icon(Icons.copy_rounded, color: AppConstants.royalBlue),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: sampleCsv));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Sample CSV template copied to clipboard!')),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: csvTextCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Or Paste CSV Content Here',
                      hintText: hintCsv,
                    ),
                    onChanged: updatePreview,
                  ),
                  const SizedBox(height: 14),

                  if (parsedRows.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accentColor.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.check_circle_outline, color: accentColor, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                '${parsedRows.length} $entityPluralLabel ready to import',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: accentColor),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...parsedRows.take(3).map((r) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${previewFormatter(r)}',
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )),
                          if (parsedRows.length > 3)
                            Text(
                              '+ ${parsedRows.length - 3} more $entityPluralLabel...',
                              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: context.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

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
                        child: ElevatedButton.icon(
                          onPressed: (parsedRows.isEmpty || isProcessing)
                              ? null
                              : () async {
                                  setSheetState(() => isProcessing = true);
                                  try {
                                    final res = await onSubmit(parsedRows, csvTextCtrl.text.trim());
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    onCompleted();
                                    final count = res['imported'] ?? parsedRows.length;
                                    final errors = res['errors'] is List ? (res['errors'] as List).length : 0;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          errors > 0
                                              ? 'Imported $count records ($errors skipped with errors).'
                                              : 'Successfully imported $count $entityPluralLabel!',
                                        ),
                                        backgroundColor: const Color(0xFF16A34A),
                                      ),
                                    );
                                  } catch (e) {
                                    setSheetState(() => isProcessing = false);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed to import: $e')),
                                      );
                                    }
                                  }
                                },
                          icon: isProcessing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.cloud_upload_rounded),
                          label: Text(
                            isProcessing
                                ? 'Importing...'
                                : 'Import ${parsedRows.isNotEmpty ? '(${parsedRows.length})' : ''}',
                          ),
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
    );
  }
}
