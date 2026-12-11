import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/result/result.dart';
import '../../../data/export/report_export_service.dart';
import '../../../domain/reports/report_export_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/motion_widgets.dart';
import 'reports_view_model.dart';

class ReportExportDialog extends StatefulWidget {
  const ReportExportDialog({
    super.key,
    required this.viewModel,
    required this.exportService,
  });

  final ReportsViewModel viewModel;
  final ReportExportService exportService;

  @override
  State<ReportExportDialog> createState() => ReportExportDialogState();
}

class ReportExportDialogState extends State<ReportExportDialog> {
  late ReportExportScope selectedScope;
  ReportExportFormat selectedFormat = ReportExportFormat.markdown;
  bool isExporting = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    selectedScope = widget.viewModel.activeSection == ReportSection.trends
        ? ReportExportScope.trendWindow
        : ReportExportScope.selectedMonth;
  }

  void selectScope(ReportExportScope scope) {
    setState(() {
      selectedScope = scope;
      errorMessage = null;
    });
  }

  void handleFormatChanged(Set<ReportExportFormat> selection) {
    if (selection.isEmpty) return;
    setState(() {
      selectedFormat = selection.first;
      errorMessage = null;
    });
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> copyMarkdownToClipboard() async {
    final bundle = widget.viewModel.buildExportBundle(selectedScope);
    final markdownText = ReportMarkdownFormatter.format(bundle);
    await Clipboard.setData(ClipboardData(text: markdownText));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Copied Markdown report to clipboard.')),
    );
  }

  Future<void> runFileExport() async {
    setState(() {
      isExporting = true;
      errorMessage = null;
    });

    final renderObject = context.findRenderObject();
    final shareOrigin = renderObject is RenderBox
        ? renderObject.localToGlobal(Offset.zero) & renderObject.size
        : null;
    final bundle = widget.viewModel.buildExportBundle(selectedScope);
    final result = await widget.exportService.exportReport(
      bundle: bundle,
      format: selectedFormat,
      shareOrigin: shareOrigin,
    );

    if (!mounted) return;
    switch (result) {
      case Ok<String?>(value: final statusText):
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        if (statusText != null) {
          messenger.showSnackBar(SnackBar(content: Text(statusText)));
        }
      case Err<String?>(message: final message):
        setState(() {
          isExporting = false;
          errorMessage = message;
        });
    }
  }

  Widget buildScopeOption({
    required BuildContext context,
    required ReportExportScope scope,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    final isSelected = selectedScope == scope;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SmoothSurfaceCard(
        highlighted: isSelected,
        elevation: AppElevation.subtle,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: isExporting ? null : () => selectScope(scope),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;

    return AlertDialog(
      title: const Text('Export Report'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Scope', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              buildScopeOption(
                context: context,
                scope: ReportExportScope.selectedMonth,
                title: 'Selected Month (${viewModel.selectedMonthLabel})',
                subtitle:
                    'Monthly summary, category breakdown, events & net worth.',
              ),
              buildScopeOption(
                context: context,
                scope: ReportExportScope.trendWindow,
                title: 'Trend Window (Last ${viewModel.trendMonthCount} Months)',
                subtitle:
                    'Includes month-by-month cash flow and net worth trajectory.',
              ),
              buildScopeOption(
                context: context,
                scope: ReportExportScope.allTime,
                title: 'All Time',
                subtitle:
                    'Complete financial history, monthly trajectory & events.',
              ),
              const SizedBox(height: 6),
              Text('Format', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<ReportExportFormat>(
                segments: const [
                  ButtonSegment(
                    value: ReportExportFormat.markdown,
                    icon: Icon(Icons.description_outlined, size: 18),
                    label: Text('Markdown (.md)'),
                  ),
                  ButtonSegment(
                    value: ReportExportFormat.xlsx,
                    icon: Icon(Icons.table_chart_outlined, size: 18),
                    label: Text('Excel (.xlsx)'),
                  ),
                ],
                selected: {selectedFormat},
                onSelectionChanged: isExporting ? null : handleFormatChanged,
              ),
              const SizedBox(height: 10),
              Text(
                'Respects active Report Lenses and preserves whole Rupiah amounts.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              SmoothExpandable(
                visible: errorMessage != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorMessage ?? '',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isExporting ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        if (selectedFormat == ReportExportFormat.markdown)
          OutlinedButton.icon(
            onPressed: isExporting ? null : copyMarkdownToClipboard,
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text('Copy'),
          ),
        FilledButton.icon(
          onPressed: isExporting ? null : runFileExport,
          icon: Icon(
            selectedFormat == ReportExportFormat.markdown
                ? Icons.ios_share_outlined
                : Icons.table_view_outlined,
            size: 18,
          ),
          label: Text(isExporting ? 'Exporting...' : 'Save / Share'),
        ),
      ],
    );
  }
}
