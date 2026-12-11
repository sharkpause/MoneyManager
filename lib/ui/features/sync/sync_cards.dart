import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/event_presentation.dart';
import '../../core/widgets/keyboard_dismiss.dart';
import '../../core/widgets/motion_widgets.dart';
import 'sync_view_model.dart';

class LocalSnapshotSyncCard extends StatelessWidget {
  const LocalSnapshotSyncCard({
    super.key,
    required this.viewModel,
  });

  final SyncViewModel viewModel;

  void handleDragEntered(DropEventDetails details) {
    viewModel.setDraggingFile(true);
  }

  void handleDragExited(DropEventDetails details) {
    viewModel.setDraggingFile(false);
  }

  void handleDragDone(DropDoneDetails details) {
    final paths = details.files.map((item) => item.path).toList(growable: false);
    viewModel.mergeDroppedFilePaths(paths);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: AppElevation.prominent,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Local SQLite Snapshot (.db)',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Export a clean snapshot via VACUUM INTO or drop/select a .db file from another device to smart-merge by UUID.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            DropTarget(
              onDragEntered: handleDragEntered,
              onDragExited: handleDragExited,
              onDragDone: handleDragDone,
              child: SmoothSurfaceCard(
                highlighted: viewModel.isDraggingFile,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.file_upload_outlined,
                      size: 32,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      viewModel.isDraggingFile
                          ? 'Drop .db file to merge'
                          : 'Drag & drop a .db snapshot here',
                      style: theme.textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: viewModel.isBusy ? null : viewModel.exportSnapshot,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Export .db Snapshot'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      viewModel.isBusy ? null : viewModel.pickAndMergeFile,
                  icon: const Icon(Icons.merge_type_outlined, size: 18),
                  label: const Text('Import & Merge .db'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class GoogleDriveSyncCard extends StatefulWidget {
  const GoogleDriveSyncCard({
    super.key,
    required this.viewModel,
  });

  final SyncViewModel viewModel;

  @override
  State<GoogleDriveSyncCard> createState() => GoogleDriveSyncCardState();
}

class GoogleDriveSyncCardState extends State<GoogleDriveSyncCard> {
  final TextEditingController clientIDController = TextEditingController();
  final TextEditingController clientSecretController = TextEditingController();
  bool obscureClientSecret = true;

  @override
  void initState() {
    super.initState();
    clientIDController.text = widget.viewModel.configuredClientID;
    clientSecretController.text = widget.viewModel.configuredClientSecret;
  }

  @override
  void didUpdateWidget(covariant GoogleDriveSyncCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (clientIDController.text.isEmpty &&
        widget.viewModel.configuredClientID.isNotEmpty) {
      clientIDController.text = widget.viewModel.configuredClientID;
    }
    if (clientSecretController.text.isEmpty &&
        widget.viewModel.configuredClientSecret.isNotEmpty) {
      clientSecretController.text = widget.viewModel.configuredClientSecret;
    }
  }

  @override
  void dispose() {
    clientIDController.dispose();
    clientSecretController.dispose();
    super.dispose();
  }

  void toggleClientSecretVisibility() {
    setState(() {
      obscureClientSecret = !obscureClientSecret;
    });
  }

  Future<void> copyCredentialField(String label, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $label to clipboard.')),
    );
  }

  Future<void> saveCredentials() async {
    await widget.viewModel.saveOAuthCredentials(
      clientID: clientIDController.text,
      clientSecret: clientSecretController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = widget.viewModel;
    final lastSync = viewModel.lastDriveSyncAtMilliseconds;
    final lastSyncLabel = lastSync == null
        ? 'Never synced'
        : 'Last sync: ${EventPresentation.formatShortDate(lastSync)}';

    return Card(
      elevation: AppElevation.prominent,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Google Drive Sync',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        viewModel.isDriveSignedIn
                            ? 'Connected • $lastSyncLabel'
                            : 'Not connected • $lastSyncLabel',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Configure personal OAuth credentials',
                  onPressed: viewModel.toggleOAuthSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (viewModel.isDriveSignedIn) ...[
                  FilledButton.icon(
                    onPressed:
                        viewModel.isBusy ? null : viewModel.syncGoogleDrive,
                    icon: const Icon(Icons.sync, size: 18),
                    label: const Text('Sync Now'),
                  ),
                  OutlinedButton.icon(
                    onPressed: viewModel.isBusy
                        ? null
                        : viewModel.disconnectGoogleDrive,
                    icon: const Icon(Icons.link_off, size: 18),
                    label: const Text('Disconnect'),
                  ),
                ] else
                  FilledButton.icon(
                    onPressed:
                        viewModel.isBusy ? null : viewModel.connectGoogleDrive,
                    icon: const Icon(Icons.cloud_outlined, size: 18),
                    label: const Text('Connect Google Drive'),
                  ),
              ],
            ),
            SmoothExpandable(
              visible: viewModel.showOAuthSettings || !viewModel.hasOAuthCredentials,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 20),
                    Text(
                      'Personal Google OAuth Credentials (stored locally)',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: clientIDController,
                      onTapOutside: KeyboardDismiss.onTapOutside,
                      decoration: InputDecoration(
                        labelText: 'Client ID',
                        suffixIcon: Material(
                          type: MaterialType.transparency,
                          child: IconButton(
                            tooltip: 'Copy Client ID',
                            onPressed: () => copyCredentialField(
                              'Client ID',
                              clientIDController.text,
                            ),
                            icon: const Icon(Icons.copy_outlined, size: 18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: clientSecretController,
                      obscureText: obscureClientSecret,
                      onTapOutside: KeyboardDismiss.onTapOutside,
                      decoration: InputDecoration(
                        labelText: 'Client Secret',
                        suffixIcon: Material(
                          type: MaterialType.transparency,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: obscureClientSecret
                                    ? 'Show Client Secret'
                                    : 'Hide Client Secret',
                                onPressed: toggleClientSecretVisibility,
                                icon: Icon(
                                  obscureClientSecret
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy Client Secret',
                                onPressed: () => copyCredentialField(
                                  'Client Secret',
                                  clientSecretController.text,
                                ),
                                icon: const Icon(Icons.copy_outlined, size: 18),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: saveCredentials,
                        child: const Text('Save Credentials'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({
    super.key,
    required this.viewModel,
  });

  final SyncViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final hasBanner = viewModel.isBusy ||
        viewModel.statusMessage != null ||
        viewModel.errorMessage != null;

    return SmoothExpandable(
      visible: hasBanner,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          elevation: AppElevation.subtle,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (viewModel.isBusy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    viewModel.errorMessage != null
                        ? Icons.error_outline
                        : Icons.check_circle_outline,
                    color: viewModel.errorMessage != null
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    viewModel.isBusy
                        ? 'Processing sync operation...'
                        : (viewModel.errorMessage ??
                            viewModel.statusMessage ??
                            ''),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
