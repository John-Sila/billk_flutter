import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:billkmotolinkltd/utils/week_utils.dart';
import 'package:billkmotolinkltd/widgets/app_charts.dart';

class RiderDailyStatistics extends StatefulWidget {
  const RiderDailyStatistics({super.key});

  @override
  State<RiderDailyStatistics> createState() => _RiderDailyStatisticsState();
}

enum _DailyFilter { all, today, yesterday, thisWeek, graphs }

class _RiderDailyStatisticsState extends State<RiderDailyStatistics> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ScrollController _listController = ScrollController();
  final GlobalKey _listAreaKey = GlobalKey();
  final ValueNotifier<String?> _stickyUserId = ValueNotifier<String?>(null);

  final Map<String, Map<String, dynamic>> _usersClockouts = {};
  Map<String, String> _usernames = {};
  final Set<String> _fetchedUsers = {};
  final Map<String, GlobalKey> _riderKeys = {};
  List<String> _displayedUserIds = [];
  double _lastStickyCheckOffset = 0;
  bool _loadingUsers = true;
  bool _loadingFilterData = false;
  _DailyFilter _filter = _DailyFilter.all;

  @override
  void initState() {
    super.initState();
    _listController.addListener(_updateStickyRider);
    _fetchUsers();
  }

  @override
  void dispose() {
    _listController.removeListener(_updateStickyRider);
    _listController.dispose();
    _stickyUserId.dispose();
    super.dispose();
  }

  Future<void> _selectFilter(_DailyFilter filter) async {
    if (_filter == filter) return;
    if (_listController.hasClients) _listController.jumpTo(0);
    _lastStickyCheckOffset = 0;
    setState(() {
      _filter = filter;
      _loadingFilterData = filter != _DailyFilter.all;
    });
    _stickyUserId.value = null;
    if (filter != _DailyFilter.all) {
      await Future.wait(_usernames.keys.map(_fetchClockoutsForUser));
      if (mounted) setState(() => _loadingFilterData = false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateStickyRider());
  }

  Future<void> _refreshData() async {
    if (_listController.hasClients) _listController.jumpTo(0);
    _lastStickyCheckOffset = 0;
    setState(() {
      _loadingUsers = true;
      _loadingFilterData = false;
      _usersClockouts.clear();
      _fetchedUsers.clear();
      _riderKeys.clear();
    });
    _displayedUserIds = [];
    _stickyUserId.value = null;
    await _fetchUsers();
    if (_filter != _DailyFilter.all && mounted) {
      setState(() => _loadingFilterData = true);
      await Future.wait(_usernames.keys.map(_fetchClockoutsForUser));
      if (mounted) setState(() => _loadingFilterData = false);
    }
  }

  List<MapEntry<String, dynamic>> _visibleClockouts(Map<String, dynamic> clockouts) {
    if (_filter == _DailyFilter.all || _filter == _DailyFilter.graphs) {
      return clockouts.entries.toList();
    }
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final from = _filter == _DailyFilter.yesterday
        ? start.subtract(const Duration(days: 1))
        : _filter == _DailyFilter.thisWeek
            ? start.subtract(Duration(days: today.weekday - 1))
            : start;
    final until = _filter == _DailyFilter.yesterday
        ? start
        : start.add(const Duration(days: 1));
    return clockouts.entries.where((entry) {
      final day = WeekUtils.parseDayKey(entry.key);
      return day != null && !day.isBefore(from) && day.isBefore(until);
    }).toList();
  }

  void _updateStickyRider() {
    if (!_listController.hasClients || !_listController.position.hasPixels) return;
    final offset = _listController.offset;
    final jumped = (offset - _lastStickyCheckOffset).abs() > 180;
    _lastStickyCheckOffset = offset;
    if (_displayedUserIds.isEmpty) {
      if (_stickyUserId.value != null) _stickyUserId.value = null;
      return;
    }
    if (_listController.offset < 48) {
      if (_stickyUserId.value != null) _stickyUserId.value = null;
      return;
    }
    final areaContext = _listAreaKey.currentContext;
    final areaObject = areaContext?.findRenderObject();
    if (areaObject is! RenderBox) return;
    final currentIndex = _displayedUserIds.indexOf(_stickyUserId.value ?? '');
    final firstIndex = currentIndex < 0
        ? 0
        : (currentIndex - 1).clamp(0, _displayedUserIds.length - 1).toInt();
    final lastIndex = currentIndex < 0
        ? 1.clamp(0, _displayedUserIds.length - 1).toInt()
        : (currentIndex + 1).clamp(0, _displayedUserIds.length - 1).toInt();
    String? nextUser;
    double closestTop = double.negativeInfinity;
    for (var i = firstIndex; i <= lastIndex; i++) {
      final userId = _displayedUserIds[i];
      final itemObject = _riderKeys[userId]?.currentContext?.findRenderObject();
      if (itemObject is! RenderBox || !itemObject.attached) continue;
      final top = areaObject.globalToLocal(itemObject.localToGlobal(Offset.zero)).dy;
      final bottom = top + itemObject.size.height;
      if (top <= 4 && bottom > 0 && top > closestTop) {
        closestTop = top;
        nextUser = userId;
      }
    }
    // A fast fling can skip several rider cards between frames. Only in that
    // case, recover by checking mounted cards; ordinary frames inspect at most
    // three cards.
    if (nextUser == null && jumped) {
      for (final userId in _displayedUserIds) {
        final itemObject = _riderKeys[userId]?.currentContext?.findRenderObject();
        if (itemObject is! RenderBox || !itemObject.attached) continue;
        final top = areaObject.globalToLocal(itemObject.localToGlobal(Offset.zero)).dy;
        final bottom = top + itemObject.size.height;
        if (top <= 4 && bottom > 0 && top > closestTop) {
          closestTop = top;
          nextUser = userId;
        }
      }
    }
    if (nextUser != null && _stickyUserId.value != nextUser) {
      _stickyUserId.value = nextUser;
    }
  }

  void _scrollToTop() {
    if (_listController.hasClients) {
      final distance = _listController.offset;
      if (distance < 1) return;
      _listController.animateTo(
        0,
        duration: Duration(milliseconds: (distance / 6).round().clamp(600, 2400).toInt()),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // Ordered and filtered field labels - ONLY wanted fields
  final Map<String, String> fieldLabels = {
    'grossIncome': 'Gross Income',
    'netIncome': 'Net Income',
    'todaysInAppBalance': "Today's In-App Balance",
    'previousInAppBalance': 'Previous In-App Balance',
    'timeElapsed': 'Time Elapsed',
  };

  // Define the exact display order
  final List<String> displayOrder = [
    'grossIncome',
    'netIncome',
    'todaysInAppBalance',
    'previousInAppBalance',
    'timeElapsed',
  ];

  Future<void> _fetchUsers() async {
    final usersSnapshot = await _firestore
      .collection('users')
      .where('userRank', isEqualTo: 'Rider')
      .get();

    final Map<String, String> finalUsernames = {};

    for (var doc in usersSnapshot.docs) {
      final data = doc.data();
      final clockouts = data['clockouts'] as Map<String, dynamic>? ?? {};

      if (clockouts.isNotEmpty) {
        finalUsernames[doc.id] = data['userName'] ?? doc.id;
      }
    }

    if (!mounted) return;
    setState(() {
      _usernames = finalUsernames;
      _loadingUsers = false;
    });
  }

  Future<void> _fetchClockoutsForUser(String userId) async {
    if (_fetchedUsers.contains(userId)) return;
    Map<String, dynamic> clockouts;
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final data = userDoc.data();
      clockouts = data?['clockouts'] as Map<String, dynamic>? ?? {};
    } catch (error) {
      debugPrint('Could not load clock-outs for $userId: $error');
      if (mounted) {
        setState(() {
          _usersClockouts[userId] = {};
          _fetchedUsers.add(userId);
        });
      }
      return;
    }

    // This should never be empty because we filtered earlier.
    if (clockouts.isEmpty) {
      if (mounted) {
        setState(() {
          _usersClockouts[userId] = {};
          _fetchedUsers.add(userId);
        });
      }
      return;
    }

    final entriesWithDate = clockouts.entries.map((e) {
      final dayData = Map<String, dynamic>.from(e.value);
      final ts = dayData['posted_at'] as Timestamp?;
      // Order by the DAY the entry belongs to (its key), so a correction
      // stays exactly where its day is instead of jumping to the top just
      // because it was made most recently.
      final keyDay = WeekUtils.parseDayKey(e.key);
      final date = keyDay ?? ts?.toDate() ?? DateTime(0);
      return MapEntry(e.key, {...dayData, 'dateTime': date, 'sortTime': ts?.toDate() ?? date});
    }).toList();

    entriesWithDate.sort((a, b) {
      final byDay = (b.value['dateTime'] as DateTime).compareTo(a.value['dateTime'] as DateTime);
      if (byDay != 0) return byDay;
      return (b.value['sortTime'] as DateTime).compareTo(a.value['sortTime'] as DateTime);
    });

    if (!mounted) return;
    setState(() {
      _usersClockouts[userId] = Map.fromEntries(entriesWithDate);
      _fetchedUsers.add(userId);
    });
  }

  String _formatDate(Timestamp? ts) {
    if (ts == null) return '';
    return DateFormat('dd MMM yyyy • HH:mm').format(ts.toDate());
  }

  String _formatValue(String value, String fieldKey) {
    if (value.isEmpty) return value;

    double? numValue = double.tryParse(value.replaceAll(',', ''));

    // Guard clause: Bail out if NaN or Infinity
    if (numValue == null || numValue.isNaN || numValue.isInfinite) {
      return value; // return raw string safely
    }

    // Currency fields
    return 'KSh ${_formatNumberWithCommas(numValue.toInt())}';
  }


  String _formatNumberWithCommas(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Rider Daily Statistics',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: theme.colorScheme.onSurface),
            onPressed: _refreshData,
          ),
        ],
      ),
      body: _loadingUsers
          ? Center(child: CircularProgressIndicator(color: theme.colorScheme.primary))
          : _usernames.isEmpty
              ? _buildEmptyState(context)
              : Column(
                  children: [
                    _buildFilterBar(theme),
                    Expanded(
                      child: Stack(
                        key: _listAreaKey,
                        children: [
                          if (_loadingFilterData)
                            Center(child: CircularProgressIndicator(color: theme.colorScheme.primary))
                          else
                            Builder(
                              builder: (context) {
                                final filteredEntries = _usernames.entries.where((entry) {
                                  final clockouts = _usersClockouts[entry.key];
                                  if (clockouts == null) return true;
                                  return _filter == _DailyFilter.graphs ||
                                      _visibleClockouts(clockouts).isNotEmpty;
                                }).toList();
                                _displayedUserIds = filteredEntries.map((entry) => entry.key).toList();
                                if (filteredEntries.isEmpty) {
                                  return _buildEmptyState(
                                    context,
                                    title: 'No matching clock-outs',
                                    message: 'No riders have clock-outs in this period.',
                                  );
                                }
                                return ListView.builder(
                                  controller: _listController,
                                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                                  itemCount: filteredEntries.length,
                                  itemBuilder: (context, index) {
                                    final userEntry = filteredEntries[index];
                                    final userId = userEntry.key;
                                    final userClockouts = _usersClockouts[userId];
                                    final riderKey = _riderKeys.putIfAbsent(userId, () => GlobalKey());
                                    return _buildRiderCard(
                                      userEntry.value,
                                      userId,
                                      userClockouts,
                                      theme,
                                      key: riderKey,
                                    );
                                  },
                                );
                              },
                            ),
                          if (!_loadingFilterData)
                            Positioned(
                              top: 0,
                              left: 12,
                              right: 12,
                              child: _buildStickyRider(theme),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    String title = 'No Riders Found',
    String message = 'No rider data available at the moment.',
  }) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.people_outline,
              size: 80,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(ThemeData theme) {
    const labels = {
      _DailyFilter.all: 'All',
      _DailyFilter.today: 'Today',
      _DailyFilter.yesterday: 'Yesterday',
      _DailyFilter.thisWeek: 'This Week',
      _DailyFilter.graphs: 'Graphs',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final filter in _DailyFilter.values)
              ChoiceChip(
                label: Text(labels[filter]!),
                selected: _filter == filter,
                onSelected: (_) => _selectFilter(filter),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: _filter == filter
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
                selectedColor: theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.surfaceContainerLow,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                shape: const StadiumBorder(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyRider(ThemeData theme) {
    final scheme = theme.colorScheme;
    return ValueListenableBuilder<String?>(
      valueListenable: _stickyUserId,
      builder: (context, userId, _) {
        if (userId == null) return const SizedBox.shrink();
        final username = _usernames[userId] ?? userId;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, -0.1), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: Material(
            key: ValueKey(userId),
            color: scheme.surfaceContainerHigh,
            elevation: 3,
            shadowColor: Colors.black.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _scrollToTop,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        username.isEmpty ? '?' : username[0].toUpperCase(),
                        style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Icon(Icons.keyboard_double_arrow_up_rounded, color: scheme.onSurfaceVariant, size: 20),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Layout: a rider is a flat card; each shift is a "slip" - date on the left
  // margin, the two headline figures (gross / net) up top, then plain ledger
  // lines for everything else. No gradients, no stacked boxes.
  // ---------------------------------------------------------------------------

  Widget _buildRiderCard(
    String username,
    String userId,
    Map<String, dynamic>? clockouts,
    ThemeData theme, {
    required Key key,
  }) {
    final scheme = theme.colorScheme;
    final filteredClockouts = clockouts == null ? null : _visibleClockouts(clockouts);

    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey('$userId-$_filter'),
          initiallyExpanded: _filter == _DailyFilter.graphs,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          shape: const Border(),
          collapsedShape: const Border(),
          leading: CircleAvatar(
            radius: 19,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              username.isEmpty ? '?' : username[0].toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          title: Text(
            username,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            clockouts == null
                ? 'Tap to load shifts'
                : '${filteredClockouts!.length} ${filteredClockouts.length == 1 ? 'shift' : 'shifts'}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          onExpansionChanged: (expanded) {
            if (expanded) _fetchClockoutsForUser(userId);
          },
          children: clockouts == null || clockouts.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Loading shifts...',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ]
              : [
                  _buildTrendChart(clockouts),
                  if (_filter != _DailyFilter.graphs)
                    ...filteredClockouts!.map((dayEntry) => _buildDayCard(dayEntry, theme)),
                ],
        ),
      ),
    );
  }

  /// Gross (bars) vs net (line) for the most recent shifts, oldest → newest.
  Widget _buildTrendChart(Map<String, dynamic> clockouts) {
    double numOf(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
    final recent = clockouts.entries.take(14).toList().reversed.toList();
    final labels = <String>[];
    final fullLabels = <String>[];
    final gross = <double>[];
    final net = <double>[];
    for (final e in recent) {
      final d = WeekUtils.parseDayKey(e.key);
      // Compact axis tag: "02N" = 2 November. The tooltip shows the full date.
      labels.add(d == null ? e.key : '${DateFormat('dd').format(d)}${DateFormat('MMM').format(d)[0]}');
      fullLabels.add(d == null ? e.key : DateFormat('d MMM yyyy').format(d));
      final m = e.value as Map<String, dynamic>;
      gross.add(numOf(m['grossIncome']));
      net.add(numOf(m['netIncome']));
    }
    final scheme = Theme.of(context).colorScheme;
    return ChartCard(
      title: 'Income trend',
      subtitle: 'Last ${recent.length} shifts',
      height: 190,
      legend: [
        LegendItem('Gross', scheme.primary),
        LegendItem('Net', scheme.secondary, isLine: true),
      ],
      child: AppComboChart(
        labels: labels,
        tooltipLabels: fullLabels,
        bars: ChartSeries('Gross', gross),
        line: ChartSeries('Net', net),
      ),
    );
  }

  Widget _buildDayCard(MapEntry<String, dynamic> dayEntry, ThemeData theme) {
    final scheme = theme.colorScheme;
    final day = dayEntry.key;
    final details = dayEntry.value as Map<String, dynamic>;
    final correctedAt = details['correctedAt'] as Timestamp?;
    final isCorrection = correctedAt != null || details['isCorrection'] == true;
    // A correction keeps its own day's slot; show when it was corrected
    // instead of the (synthetic) posting time.
    final postedAt = correctedAt != null
        ? 'Corrected ${_formatDate(correctedAt)}'
        : (isCorrection ? 'Corrected' : _formatDate(details['posted_at'] as Timestamp?));

    final hasGross = details.containsKey('grossIncome');
    final hasNet = details.containsKey('netIncome');

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date line
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  day,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (postedAt.isNotEmpty)
                Container(
                  padding: isCorrection
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                      : EdgeInsets.zero,
                  decoration: isCorrection
                      ? BoxDecoration(
                          color: scheme.tertiary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  child: Text(
                    postedAt,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isCorrection ? scheme.tertiary : scheme.onSurfaceVariant,
                      fontWeight: isCorrection ? FontWeight.w700 : null,
                    ),
                  ),
                ),
            ],
          ),

          // Headline figures
          if (hasGross || hasNet) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasGross)
                  Expanded(
                    child: _headline(
                      theme,
                      fieldLabels['grossIncome'] ?? 'Gross Income',
                      _formatValue(details['grossIncome'].toString(), 'grossIncome'),
                      scheme.onSurface,
                    ),
                  ),
                if (hasGross && hasNet) const SizedBox(width: 12),
                if (hasNet)
                  Expanded(
                    child: _headline(
                      theme,
                      fieldLabels['netIncome'] ?? 'Net Income',
                      _formatValue(details['netIncome'].toString(), 'netIncome'),
                      scheme.primary,
                    ),
                  ),
              ],
            ),
          ],

          // Remaining lines
          _buildMetricsList(details, theme),

          // Expenses
          if (details['expenses'] != null)
            _buildExpensesSection(details['expenses'] as Map<String, dynamic>, theme),
        ],
      ),
    );
  }

  Widget _headline(ThemeData theme, String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _ledgerLine(ThemeData theme, String label, String value) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsList(Map<String, dynamic> details, ThemeData theme) {
    // Gross / net are shown as headline figures above; the rest are ledger lines.
    final lines = displayOrder
        .where((k) => k != 'grossIncome' && k != 'netIncome' && details.containsKey(k))
        .toList();
    if (lines.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: lines
            .map((fieldKey) => _ledgerLine(
                  theme,
                  fieldLabels[fieldKey] ?? fieldKey,
                  _formatValue(details[fieldKey].toString(), fieldKey),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildExpensesSection(Map<String, dynamic> expenses, ThemeData theme) {
    final scheme = theme.colorScheme;
    if (expenses.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'EXPENSES',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            ...expenses.entries.map(
              (expense) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        expense.key,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _formatValue(expense.value.toString(), 'expenses'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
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
