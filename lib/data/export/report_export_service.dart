import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:excel/excel.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/result/result.dart';
import '../../domain/reports/report_export_data.dart';

class ReportExportService {
  const ReportExportService();

  Uint8List buildXlsxBytes(ReportExportBundle bundle) {
    final workbook = Excel.createExcel();
    workbook.rename('Sheet1', 'Summary');

    populateSummarySheet(workbook['Summary'], bundle);
    populateCategoriesSheet(workbook['Categories'], bundle);
    if (bundle.trendPoints.isNotEmpty) {
      populateTrendSheet(workbook['Monthly Trend'], bundle);
    }
    populateEventsSheet(workbook['Events'], bundle);
    populateNetWorthSheet(workbook['Net Worth & Obligations'], bundle);

    final encodedBytes = workbook.encode();
    if (encodedBytes == null) {
      throw StateError('Failed to encode Excel workbook.');
    }
    return Uint8List.fromList(encodedBytes);
  }

  void populateSummarySheet(Sheet sheet, ReportExportBundle bundle) {
    final report = bundle.periodReport;
    final snapshot = bundle.snapshot;
    final ratioValue = report.spendToIncomePercent;

    sheet.appendRow([
      TextCellValue('Metric'),
      TextCellValue('Value'),
    ]);
    sheet.appendRow([
      TextCellValue('Scope'),
      TextCellValue(bundle.scopeLabel),
    ]);
    sheet.appendRow([
      TextCellValue('Lenses'),
      TextCellValue(ReportMarkdownFormatter.formatLensSummary(bundle.lens)),
    ]);
    sheet.appendRow([
      TextCellValue('Total Inflows (Rp)'),
      IntCellValue(report.totalInflowsRp),
    ]);
    sheet.appendRow([
      TextCellValue('Total Outflows (Rp)'),
      IntCellValue(report.totalOutflowsRp),
    ]);
    sheet.appendRow([
      TextCellValue('Net Flow (Rp)'),
      IntCellValue(report.netFlowRp),
    ]);
    sheet.appendRow([
      TextCellValue('Spend / Income (%)'),
      ratioValue == null
          ? TextCellValue('—')
          : DoubleCellValue(double.parse(ratioValue.toStringAsFixed(1))),
    ]);
    if (report.temporaryExpenseNoteRp > 0) {
      sheet.appendRow([
        TextCellValue('Fronted Temporary Expenses (Rp)'),
        IntCellValue(report.temporaryExpenseNoteRp),
      ]);
    }
    if (report.grossOutflowsBeforeRefundsRp != report.totalOutflowsRp) {
      sheet.appendRow([
        TextCellValue('Gross Pre-Refund Outflows (Rp)'),
        IntCellValue(report.grossOutflowsBeforeRefundsRp),
      ]);
    }
    sheet.appendRow([
      TextCellValue('Current Net Worth (Rp)'),
      IntCellValue(snapshot.currentNetWorthRp),
    ]);
    sheet.appendRow([
      TextCellValue('Projected Net Worth (Rp)'),
      IntCellValue(snapshot.projectedNetWorthRp),
    ]);
  }

  void populateCategoriesSheet(Sheet sheet, ReportExportBundle bundle) {
    sheet.appendRow([
      TextCellValue('Flow'),
      TextCellValue('Category'),
      TextCellValue('Amount (Rp)'),
      TextCellValue('Share (%)'),
      TextCellValue('Events'),
    ]);

    void appendRows(String flowLabel, List<ExportCategoryRow> rows) {
      for (final row in rows) {
        sheet.appendRow([
          TextCellValue(flowLabel),
          TextCellValue(row.categoryPath),
          IntCellValue(row.amountRp),
          DoubleCellValue(double.parse(row.sharePercent.toStringAsFixed(1))),
          IntCellValue(row.eventCount),
        ]);
      }
    }

    appendRows('Outflow', bundle.outflowCategories);
    appendRows('Inflow', bundle.inflowCategories);
  }

  void populateTrendSheet(Sheet sheet, ReportExportBundle bundle) {
    sheet.appendRow([
      TextCellValue('Month'),
      TextCellValue('Inflows (Rp)'),
      TextCellValue('Outflows (Rp)'),
      TextCellValue('Net Flow (Rp)'),
      TextCellValue('Spend / Income (%)'),
      TextCellValue('Current Net Worth (Rp)'),
      TextCellValue('Projected Net Worth (Rp)'),
    ]);

    for (final point in bundle.trendPoints) {
      final date = DateTime.fromMillisecondsSinceEpoch(
        point.range.startMilliseconds,
      );
      final monthLabel =
          ReportExportBuilder.formatYearMonth(date.year, date.month);
      final ratioValue = point.spendToIncomePercent;
      sheet.appendRow([
        TextCellValue(monthLabel),
        IntCellValue(point.inflowsRp),
        IntCellValue(point.outflowsRp),
        IntCellValue(point.netFlowRp),
        ratioValue == null
            ? TextCellValue('—')
            : DoubleCellValue(double.parse(ratioValue.toStringAsFixed(1))),
        IntCellValue(point.currentNetWorthRp),
        IntCellValue(point.projectedNetWorthRp),
      ]);
    }
  }

  void populateEventsSheet(Sheet sheet, ReportExportBundle bundle) {
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Type'),
      TextCellValue('Title'),
      TextCellValue('Amount (Rp)'),
      TextCellValue('Category'),
      TextCellValue('From Asset'),
      TextCellValue('To Asset'),
      TextCellValue('Obligation'),
      TextCellValue('Notes'),
    ]);

    for (final event in bundle.events) {
      sheet.appendRow([
        TextCellValue(event.dateLabel),
        TextCellValue(event.typeLabel),
        TextCellValue(event.title),
        IntCellValue(event.amountRp),
        TextCellValue(event.categoryPath),
        TextCellValue(event.fromAssetName),
        TextCellValue(event.toAssetName),
        TextCellValue(event.obligationName),
        TextCellValue(event.notes),
      ]);
    }
  }

  void populateNetWorthSheet(Sheet sheet, ReportExportBundle bundle) {
    sheet.appendRow([
      TextCellValue('Asset'),
      TextCellValue('Type'),
      TextCellValue('Category'),
      TextCellValue('Balance (Rp)'),
    ]);

    for (final asset in bundle.assets) {
      sheet.appendRow([
        TextCellValue(asset.name),
        TextCellValue(asset.typeLabel),
        TextCellValue(asset.categoryPath),
        IntCellValue(asset.balanceRp),
      ]);
    }

    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([
      TextCellValue('Obligation'),
      TextCellValue('Direction'),
      TextCellValue('Counterparty'),
      TextCellValue('Remaining (Rp)'),
      TextCellValue('Total (Rp)'),
    ]);

    for (final obligation in bundle.openObligations) {
      sheet.appendRow([
        TextCellValue(obligation.name),
        TextCellValue(obligation.directionLabel),
        TextCellValue(obligation.counterparty),
        IntCellValue(obligation.remainingRp),
        IntCellValue(obligation.totalCreatedRp),
      ]);
    }
  }

  Future<Result<String?>> exportReport({
    required ReportExportBundle bundle,
    required ReportExportFormat format,
    Rect? shareOrigin,
  }) async {
    try {
      final isMarkdown = format == ReportExportFormat.markdown;
      final extension = isMarkdown ? 'md' : 'xlsx';
      final mimeType = isMarkdown
          ? 'text/markdown'
          : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      final fileName = '${bundle.suggestedBaseFileName}.$extension';
      final bytes = isMarkdown
          ? Uint8List.fromList(
              utf8.encode(ReportMarkdownFormatter.format(bundle)),
            )
          : buildXlsxBytes(bundle);

      final typeGroup = XTypeGroup(
        label: isMarkdown ? 'Markdown Report' : 'Excel Workbook',
        extensions: [extension],
        uniformTypeIdentifiers: isMarkdown
            ? const ['net.daringfireball.markdown', 'public.plain-text']
            : const [
                'org.openxmlformats.spreadsheetml.sheet',
                'public.data',
              ],
      );

      try {
        final saveLocation = await getSaveLocation(
          acceptedTypeGroups: [typeGroup],
          suggestedName: fileName,
        );
        final destinationPath = saveLocation?.path;
        if (destinationPath == null) {
          return const Ok(null);
        }
        await File(destinationPath).writeAsBytes(bytes, flush: true);
        return Ok('Exported $fileName to $destinationPath');
      } on UnimplementedError {
        final tempDirectory = await getTemporaryDirectory();
        final tempFile = File(path.join(tempDirectory.path, fileName));
        await tempFile.writeAsBytes(bytes, flush: true);

        final shareResult = await SharePlus.instance.share(
          ShareParams(
            files: [XFile(tempFile.path, mimeType: mimeType)],
            subject: 'Money Manager — ${bundle.scopeLabel}',
            sharePositionOrigin: shareOrigin,
          ),
        );
        if (shareResult.status == ShareResultStatus.success) {
          return Ok('Shared $fileName');
        }
        return const Ok(null);
      }
    } catch (error) {
      return Err('Failed to export report.', error);
    }
  }
}
