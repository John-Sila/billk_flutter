import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:billkmotolinkltd/services/toast_service.dart';
import 'package:billkmotolinkltd/theme/app_theme.dart';

class Devices extends StatefulWidget {
  const Devices({super.key});

  @override
  State<Devices> createState() => _DevicesState();


}

class _DevicesState extends State<Devices> {

  String _formatTime(DateTime dateTime) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _devicesStream = FirebaseFirestore.instance
      .collection('users')
      .where('device_info', isNotEqualTo: null)
      .snapshots();

  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _devicesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Could not load devices: ${snapshot.error}'));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final all = snapshot.data!.docs
              .where((d) => d.data()['device_info'] is Map)
              .map((d) => _Device(d.id, d.data()))
              .toList()
            ..sort((a, b) => (b.seen ?? DateTime(2000)).compareTo(a.seen ?? DateTime(2000)));

          final q = _query.trim().toLowerCase();
          final shown = all.where((d) {
            if (_filter == 'Low battery' && !d.isLow) return false;
            if (_filter == 'Inactive 7d+' && !d.isStale) return false;
            return '${d.name} ${d.email} ${d.model}'.toLowerCase().contains(q);
          }).toList();

          final counts = {
            'All': all.length,
            'Low battery': all.where((d) => d.isLow).length,
            'Inactive 7d+': all.where((d) => d.isStale).length,
          };

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search name, email or model',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in counts.entries)
                    ChoiceChip(
                      label: Text('${e.key} (${e.value})'),
                      selected: _filter == e.key,
                      onSelected: (_) => setState(() => _filter = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text('No devices to show', style: TextStyle(color: scheme.onSurfaceVariant)),
                  ),
                ),
              for (final d in shown) _tile(theme, d),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(ThemeData theme, _Device d) {
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    Widget stat(IconData icon, String text, [Color? color]) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color ?? scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(text, style: muted?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ],
        );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _showDetails(d),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primary.withValues(alpha: 0.12),
                child: Icon(d.isAndroid ? Icons.android : Icons.phone_iphone, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text(d.model, style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        stat(
                          d.isLow ? Icons.battery_alert_rounded : Icons.battery_std_rounded,
                          d.battery == null ? 'N/A' : '${d.battery}%',
                          d.isLow ? scheme.error : null,
                        ),
                        stat(Icons.wifi_rounded, d.text('networkType')),
                        stat(Icons.schedule_rounded, d.ago, d.isStale ? AppTheme.warning : null),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetails(_Device d) {
    final info = d.info;
    final width = info['screenWidth'], height = info['screenHeight'];
    final pad = info['screenPadding'];

    final sections = <String, Map<String, String>>{
      'User': {'Name': d.name, 'Email': d.email, 'UID': d.uid},
      'Device': {
        'Model': d.model,
        'Manufacturer': d.text('manufacturer'),
        'Brand': d.text('brand'),
        'Device ID': d.text('deviceId'),
        'Product': d.text('product'),
        'Hardware': d.text('hardware'),
        'Physical device': d.text('isPhysicalDevice'),
      },
      'System': {
        'Platform': d.text('platform'),
        'OS version': d.text(d.isAndroid ? 'osVersion' : 'systemVersion'),
        'API level': d.text('apiLevel'),
        'Display build': d.text('display'),
        'Host': d.text('host'),
        'Supported ABIs': d.text('supportedAbis'),
      },
      'Status': {
        'Battery': d.battery == null ? 'N/A' : '${d.battery}%',
        'Battery state': d.text('batteryState'),
        'Network': d.text('networkType'),
        'Last upload': d.seen == null ? 'N/A' : '${d.seen!.day}/${d.seen!.month}/${d.seen!.year} ${_formatTime(d.seen!)}',
      },
      'Screen': {
        'Size': width is num && height is num ? '${width.toInt()} x ${height.toInt()}' : 'N/A',
        'Pixel ratio': d.text('pixelRatio'),
        if (pad is Map)
          'Padding (T, B, L, R)': [pad['top'], pad['bottom'], pad['left'], pad['right']].join(', '),
      },
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final scheme = theme.colorScheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.95,
          builder: (ctx, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text('Long-press a value to copy it', style: theme.textTheme.bodySmall),
              for (final section in sections.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 18, bottom: 6),
                  child: Text(
                    section.key.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800),
                  ),
                ),
                for (final field in section.value.entries)
                  InkWell(
                    onLongPress: () async {
                      await Clipboard.setData(ClipboardData(text: field.value));
                      ToastService.success('${field.key} copied');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 120,
                            child: Text(field.key, style: TextStyle(color: scheme.onSurfaceVariant)),
                          ),
                          Expanded(
                            child: Text(field.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One user's uploaded device snapshot.
class _Device {
  final String uid;
  final Map<String, dynamic> user;
  final Map<String, dynamic> info;

  _Device(this.uid, this.user) : info = Map<String, dynamic>.from(user['device_info'] as Map);

  String text(String key) => info[key]?.toString() ?? 'N/A';
  String get name => user['userName']?.toString() ?? 'N/A';
  String get email => user['email']?.toString() ?? 'N/A';
  String get model => text('model');
  bool get isAndroid => info['platform'] == 'android';

  int? get battery {
    final level = info['batteryLevel'];
    return level is num ? level.toInt() : null;
  }

  DateTime? get seen {
    final stamp = info['lastUploadTimestamp'];
    return stamp is Timestamp ? stamp.toDate() : null;
  }

  bool get isLow => battery != null && battery! <= 20;
  bool get isStale => seen != null && DateTime.now().difference(seen!).inDays >= 7;

  String get ago {
    if (seen == null) return 'Never';
    final d = DateTime.now().difference(seen!);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}