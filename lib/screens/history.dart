import 'package:aegis/models/alert_model.dart';
import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/themes/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class History extends ConsumerWidget {
  const History({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Alert History',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
      ),
      body: alerts.when(
        loading: () => Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Could not load alert history.'),
              TextButton(
                onPressed: () => ref.invalidate(alertsProvider),
                child: Text('Try again'),
              ),
            ],
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  'No alerts yet.',
                  style: TextStyle(color: AppColors.muted),
                ),
              )
            : ListView.builder(
                padding: EdgeInsets.all(12),
                itemCount: items.length,
                itemBuilder: (context, index) =>
                    _AlertTile(alert: items[index]),
              ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert});

  final AlertModel alert;

  @override
  Widget build(BuildContext context) {
    final active = alert.isActive;
    final failed = alert.failedCount > 0 || alert.endFailedCount > 0;
    final location = alert.latitude == null || alert.longitude == null
        ? null
        : '${alert.latitude}, ${alert.longitude}';
    return Card(
      color: AppColors.surface,
      margin: EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  active
                      ? Icons.emergency_share_outlined
                      : failed
                      ? Icons.warning_amber_outlined
                      : Icons.check_circle_outline,
                  color: active || failed
                      ? AppColors.secondary
                      : AppColors.tertiary,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    active
                        ? 'Alert active'
                        : failed
                        ? 'Partially sent'
                        : 'Alert sent',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                _StatusPill(
                  label: active ? 'ONGOING' : 'ENDED',
                  active: active,
                ),
              ],
            ),
            SizedBox(height: 16),
            _TimeRow(
              icon: Icons.play_arrow_rounded,
              label: 'STARTED',
              time: _formatDate(alert.createdAt),
              active: true,
            ),
            Padding(
              padding: EdgeInsets.only(left: 9),
              child: Container(
                width: 2,
                height: 14,
                color: AppColors.muted.withAlpha(35),
              ),
            ),
            _TimeRow(
              icon: active ? Icons.more_horiz : Icons.stop_rounded,
              label: active ? 'END TIME' : 'ENDED',
              time: alert.endedAt == null
                  ? 'Ongoing'
                  : _formatDate(alert.endedAt!),
              active: active,
            ),
            if (alert.description?.isNotEmpty == true) ...[
              SizedBox(height: 14),
              Text(
                alert.description!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _Detail(
                  icon: Icons.sms_outlined,
                  text:
                      'SMS ${alert.submittedCount} sent · ${alert.failedCount} failed',
                ),
                if (alert.endedAt != null)
                  _Detail(
                    icon: Icons.mark_chat_read_outlined,
                    text:
                        'End SMS ${alert.endSubmittedCount} sent · ${alert.endFailedCount} failed',
                  ),
                if (location != null)
                  _Detail(
                    icon: Icons.location_on_outlined,
                    text: location,
                    onTap: () async {
                      await launchUrl(
                        Uri.https('www.google.com', '/maps/search/', {
                          'api': '1',
                          'query': '${alert.latitude},${alert.longitude}',
                        }),
                        mode: LaunchMode.externalApplication,
                      );
                    },
                  ),
              ],
            ),
            if (alert.endDescription?.isNotEmpty == true) ...[
              SizedBox(height: 10),
              Text(
                'End note: ${alert.endDescription}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime value) =>
    DateFormat('EEE, d MMM · h:mm a').format(value.toLocal());

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.icon,
    required this.label,
    required this.time,
    required this.active,
  });

  final IconData icon;
  final String label;
  final String time;
  final bool active;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: 20,
        color: active ? AppColors.secondary : AppColors.muted,
      ),
      SizedBox(width: 10),
      SizedBox(
        width: 66,
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.muted,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
      Expanded(
        child: Text(
          time,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: (active ? AppColors.secondary : AppColors.tertiary).withAlpha(20),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: active ? AppColors.secondary : AppColors.tertiary,
      ),
    ),
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text, this.onTap});

  final IconData icon;
  final String text;
  final Future<void> Function()? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: onTap == null ? AppColors.muted : AppColors.primary,
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: onTap == null ? AppColors.muted : AppColors.primary,
              decoration: onTap == null ? null : TextDecoration.underline,
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            const Icon(Icons.open_in_new, size: 13, color: AppColors.primary),
          ],
        ],
      ),
    ),
  );
}
