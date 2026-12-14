import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_charts.dart';

/// One real file found on disk.
class _StoredFile {
  final String path;
  final int bytes;
  const _StoredFile(this.path, this.bytes);
  String get name => path.split(RegExp(r'[\\/]')).last;
}

/// A group of files shown as one slice of the pie.
class _Category {
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool clearable;
  final List<_StoredFile> files = [];
  _Category(this.key, this.title, this.subtitle, this.icon, {this.clearable = true});
  int get bytes => files.fold(0, (s, f) => s + f.bytes);
}

class ViewAndClearAppData extends StatefulWidget {
  const ViewAndClearAppData({super.key});

  @override
  State<ViewAndClearAppData> createState() => _ViewAndClearAppDataState();
}

class _ViewAndClearAppDataState extends State<ViewAndClearAppData> {
  bool _isLoading = true;
  String? _error;
  int _prefsKeys = 0;
  int _imageCacheBytes = 0;
  List<_Category> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ── Scanning ───────────────────────────────────────────────────────────
  Future<List<_StoredFile>> _scan(Directory dir) async {
    final out = <_StoredFile>[];
    try {
      if (!await dir.exists()) return out;
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (e is File) {
          try {
            out.add(_StoredFile(e.path, await e.length()));
          } catch (_) {}
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final seen = <String>{};
      List<_StoredFile> fresh(List<_StoredFile> files) =>
          files.where((f) => seen.add(f.path)).toList();

      final cache = _Category('cache', 'Cache', 'Temporary files and cached downloads', Icons.cached_rounded);
      final fonts = _Category('fonts', 'Downloaded fonts', 'Plus Jakarta Sans & Inter, fetched once', Icons.font_download_outlined);
      final docs = _Category('docs', 'App documents', 'Files the app saved on this device', Icons.folder_outlined);
      final db = _Category('db', 'Offline database', 'Firestore offline copy (managed by Firestore)', Icons.storage_rounded, clearable: false);

      final tmp = await getTemporaryDirectory();
      cache.files.addAll(fresh(await _scan(tmp)));

      final support = await getApplicationSupportDirectory();
      for (final f in fresh(await _scan(support))) {
        final n = f.name.toLowerCase();
        if (n.endsWith('.ttf') || n.endsWith('.otf')) {
          fonts.files.add(f);
        } else if (n.contains('firestore') || n.endsWith('.db') || n.endsWith('.sqlite') || n.contains('leveldb')) {
          db.files.add(f);
        } else {
          docs.files.add(f);
        }
      }

      final documents = await getApplicationDocumentsDirectory();
      docs.files.addAll(fresh(await _scan(documents)));

      // Android keeps the Firestore SQLite database next to the files dir.
      try {
        final databases = Directory('${documents.parent.path}${Platform.pathSeparator}databases');
        db.files.addAll(fresh(await _scan(databases)));
      } catch (_) {}

      final prefs = await SharedPreferences.getInstance();

      if (!mounted) return;
      setState(() {
        _prefsKeys = prefs.getKeys().length;
        _imageCacheBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
        _categories = [cache, fonts, docs, db];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // ── Clearing (empties folder contents, never the folder itself) ───────
  Future<void> _emptyDir(Directory dir, {bool Function(File)? only}) async {
    try {
      if (!await dir.exists()) return;
      await for (final e in dir.list(followLinks: false)) {
        try {
          if (only == null) {
            await e.delete(recursive: true);
          } else if (e is File) {
            if (only(e)) await e.delete();
          } else if (e is Directory) {
            await _emptyDir(e, only: only);
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  bool _isFont(File f) {
    final p = f.path.toLowerCase();
    return p.endsWith('.ttf') || p.endsWith('.otf');
  }

  Future<void> _clear(String key) async {
    switch (key) {
      case 'cache':
        await _emptyDir(await getTemporaryDirectory());
        await DefaultCacheManager().emptyCache();
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        break;
      case 'fonts':
        await _emptyDir(await getApplicationSupportDirectory(), only: _isFont);
        break;
      case 'docs':
        await _emptyDir(await getApplicationDocumentsDirectory());
        break;
    }
  }

  Future<void> _clearPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    return ok == true;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _clearCategory(_Category c) async {
    if (!await _confirm('Clear ${c.title.toLowerCase()}?', 'This frees ${_fmt(c.bytes)}. Nothing here is account data.')) return;
    await _clear(c.key);
    _toast('${c.title} cleared');
    await _load();
  }

  Future<void> _clearAll() async {
    if (!await _confirm('Clear everything?', 'Clears cache, downloaded fonts, app documents and saved settings. You will stay signed in; the app re-downloads what it needs.')) return;
    for (final k in ['cache', 'fonts', 'docs']) {
      await _clear(k);
    }
    await _clearPrefs();
    _toast('All local data cleared');
    await _load();
  }

  // ── Formatting ─────────────────────────────────────────────────────────
  String _fmt(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ── UI ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage Manager'),
        actions: [
          IconButton(tooltip: 'Rescan', icon: const Icon(Icons.refresh_rounded), onPressed: _isLoading ? null : _load),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(
                  padding: AppTheme.pagePadding,
                  child: Text('Could not read storage: $_error', style: TextStyle(color: scheme.error)),
                )
              : _buildBody(theme, scheme),
    );
  }

  Widget _buildBody(ThemeData theme, ColorScheme scheme) {
    final palette = AppTheme.chartPalette(scheme);
    final total = _categories.fold<int>(0, (s, c) => s + c.bytes);
    final allFiles = _categories.expand((c) => c.files).toList();

    final pie = <String, double>{};
    final colors = <String, Color>{};
    for (var i = 0; i < _categories.length; i++) {
      final c = _categories[i];
      pie[c.title] = c.bytes.toDouble();
      colors[c.title] = palette[i % palette.length];
    }

    return ListView(
      padding: AppTheme.pagePadding,
      children: [
        ChartCard(
          title: 'Where your storage goes',
          subtitle: '${allFiles.length} files on this device',
          height: 176,
          child: AppPieChart(
            data: pie,
            colors: colors,
            centerValue: _fmt(total),
            centerTitle: 'total',
            valueFormatter: (v) => _fmt(v.round()),
          ),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < _categories.length; i++) _categoryTile(theme, scheme, _categories[i], palette[i % palette.length]),
        Card(
          child: ListTile(
            leading: Icon(Icons.tune_rounded, color: scheme.secondary),
            title: const Text('Saved settings'),
            subtitle: Text('$_prefsKeys saved preference${_prefsKeys == 1 ? '' : 's'}  ·  image cache in memory ${_fmt(_imageCacheBytes)}'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
            onPressed: _clearAll,
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Clear all local data'),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _categoryTile(ThemeData theme, ColorScheme scheme, _Category c, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Icon(c.icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text('${c.subtitle}  ·  ${c.files.length} file${c.files.length == 1 ? '' : 's'}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Text(_fmt(c.bytes), style: AppTheme.number(fontSize: 15, color: scheme.onSurface)),
            if (c.clearable)
              IconButton(
                tooltip: 'Clear',
                icon: Icon(Icons.delete_outline_rounded, color: c.files.isEmpty ? scheme.outline : scheme.error),
                onPressed: c.files.isEmpty ? null : () => _clearCategory(c),
              )
            else
              const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}
