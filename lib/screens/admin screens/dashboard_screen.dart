import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.initialRole});

  final String? initialRole;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const Color _primary = AppColors.primary;
  static const Color _secondary = AppColors.secondary;
  static const Color _surfaceBg = AppColors.surfaceBg;

  bool _isLoading = true;
  String _role = 'kasir';
  String _namaUser = '';

  int _totalProduk = 0;
  int _produkTersedia = 0;
  int _totalTransaksiHariIni = 0;
  int _omzetHariIni = 0;

  int _chartDays = 7;
  int? _selectedPointIndex;
  List<_DailyRevenue> _revenueSeries = [];

  bool get _isAdmin => _role == 'admin';

  @override
  void initState() {
    super.initState();
    _role = (widget.initialRole ?? 'kasir').toLowerCase().trim();
    _loadDashboard();
  }

  String _formatRupiah(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp ${buf.toString()}';
  }

  String _formatShortRupiah(int amount) {
    if (amount >= 1000000) {
      final jt = amount / 1000000;
      return '${jt.toStringAsFixed(jt >= 10 ? 0 : 1)}jt';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).round()}rb';
    }
    return '$amount';
  }

  String _dayLabel(DateTime date) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return days[date.weekday - 1];
  }

  Future<void> _loadDashboard({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() => _isLoading = true);
    }

    final user = supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final profile = await supabase
          .from('profiles')
          .select('role, nama')
          .eq('id', user.id)
          .maybeSingle();

      final role =
          (profile?['role'] as String?)?.toLowerCase().trim() ?? _role;
      final nama = (profile?['nama'] as String?)?.trim() ?? '';

      final productsRes = await supabase
          .from('products')
          .select('id, is_tersedia')
          .isFilter('deleted_at', null);

      final productsList = productsRes as List;
      final totalProduk = productsList.length;
      final produkTersedia = productsList
          .where((item) => item['is_tersedia'] == true)
          .length;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final startRange = today.subtract(Duration(days: _chartDays - 1));

      final Map<DateTime, int> dailyTotals = {
        for (int i = 0; i < _chartDays; i++)
          startRange.add(Duration(days: i)): 0,
      };

      int totalTransaksi = 0;
      int omzetHariIni = 0;

      try {
        final txRes = await supabase
            .from('transactions')
            .select('total_harga, waktu_transaksi')
            .gte('waktu_transaksi', startRange.toIso8601String());

        final txList = txRes as List;
        for (final row in txList) {
          final rawPrice = row['total_harga'];
          final price = rawPrice is int
              ? rawPrice
              : (rawPrice is num ? rawPrice.toInt() : 0);

          final waktuRaw = row['waktu_transaksi'] as String?;
          final parsed = waktuRaw != null
              ? DateTime.tryParse(waktuRaw)?.toLocal()
              : null;
          if (parsed == null) continue;

          final dayKey = DateTime(parsed.year, parsed.month, parsed.day);
          if (dailyTotals.containsKey(dayKey)) {
            dailyTotals[dayKey] = (dailyTotals[dayKey] ?? 0) + price;
          }
          if (dayKey == today) {
            totalTransaksi++;
            omzetHariIni += price;
          }
        }
      } on PostgrestException {
        // Fallback aman jika query gagal atau RLS membatasi.
      }

      final series = dailyTotals.entries
          .map(
            (e) => _DailyRevenue(
              date: e.key,
              label: _dayLabel(e.key),
              amount: e.value,
            ),
          )
          .toList();

      if (!mounted) return;
      setState(() {
        _role = role;
        _namaUser = nama;
        _totalProduk = totalProduk;
        _produkTersedia = produkTersedia;
        _totalTransaksiHariIni = totalTransaksi;
        _omzetHariIni = omzetHariIni;
        _revenueSeries = series;
        _selectedPointIndex = series.isNotEmpty ? series.length - 1 : null;
        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack('Gagal memuat dashboard: ${e.message}', isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack('Gagal memuat dashboard: $e', isError: true);
    }
  }

  void _changeChartDays(int days) {
    if (_chartDays == days) return;
    setState(() {
      _chartDays = days;
      _selectedPointIndex = null;
    });
    _loadDashboard(showLoading: false);
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade700,
      ),
    );
  }

  List<_DashboardMenuItem> get _menuItems => [
        _DashboardMenuItem(
          title: 'Kasir POS',
          subtitle: 'Buka grid menu, keranjang & transaksi',
          icon: Icons.point_of_sale_rounded,
          badge: 'Utama',
          onTap: () => Navigator.pushNamed(
            context,
            '/home',
            arguments: {'role': _role, 'nama': _namaUser},
          ),
        ),
        _DashboardMenuItem(
          title: 'Kelola Menu',
          subtitle: 'Tambah, edit harga & status ketersediaan',
          icon: Icons.restaurant_menu_rounded,
          badge: _isAdmin ? 'Admin' : 'Lihat',
          onTap: () => Navigator.pushNamed(context, '/products'),
        ),
        _DashboardMenuItem(
          title: 'Riwayat Order',
          subtitle: 'Cek struk, status bayar & rekap harian',
          icon: Icons.receipt_long_rounded,
          onTap: () => Navigator.pushNamed(context, '/orders'),
        ),
        _DashboardMenuItem(
          title: 'Profil Akun',
          subtitle: 'Informasi akun, ubah password & logout',
          icon: Icons.manage_accounts_rounded,
          onTap: () => Navigator.pushNamed(context, '/profile'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final statCards = [
      _StatCard(
        label: 'Omzet Hari Ini',
        value: _formatRupiah(_omzetHariIni),
        icon: Icons.payments_outlined,
        accentColor: Colors.green.shade700,
      ),
      _StatCard(
        label: 'Transaksi',
        value: '$_totalTransaksiHariIni',
        icon: Icons.receipt_outlined,
        accentColor: _secondary,
      ),
      _StatCard(
        label: 'Menu Tersedia',
        value: '$_produkTersedia / $_totalProduk',
        icon: Icons.fastfood_outlined,
        accentColor: Colors.orange.shade800,
      ),
      _StatCard(
        label: 'Mode Akses',
        value: _isAdmin ? 'Admin' : 'Kasir',
        icon: Icons.verified_user_outlined,
        accentColor: _isAdmin
            ? Colors.amber.shade800
            : Colors.blueGrey.shade700,
      ),
    ];

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: Center(
          child: const Text(
            'Dashboard',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : SafeArea(
              top: false,
              child: RefreshIndicator(
                color: _primary,
                onRefresh: () => _loadDashboard(showLoading: false),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final isCompact = width < Responsive.compactPhoneMax;
                    final isTablet = width >= Responsive.tabletMin;
                    final horizontalPad = Responsive.horizontalPadding(width);
                    final statColumns = width >= 920
                        ? 4
                        : (width < 320 ? 1 : 2);
                    final menuColumns = width >= 1024
                        ? 4
                        : (isTablet ? 2 : 1);

                    return ResponsiveContent(
                      maxWidth: 1200,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          18,
                          horizontalPad,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: [
                          _RevenueLineChartCard(
                            namaUser: _namaUser,
                            isAdmin: _isAdmin,
                            primaryColor: _primary,
                            surfaceColor: _surfaceBg,
                            days: _chartDays,
                            series: _revenueSeries,
                            selectedIndex: _selectedPointIndex,
                            chartHeight: width >= 920
                                ? 220
                                : (isTablet ? 190 : 156),
                            onDaysChanged: _changeChartDays,
                            onSelectPoint: (idx) =>
                                setState(() => _selectedPointIndex = idx),
                            formatRupiah: _formatRupiah,
                            formatShortRupiah: _formatShortRupiah,
                          ),
                          const SizedBox(height: 18),
                          const _SectionTitle(title: 'Ringkasan Hari Ini'),
                          const SizedBox(height: 10),
                          _ResponsiveCardRows(
                            columns: statColumns,
                            spacing: isCompact ? 10 : 12,
                            children: statCards,
                          ),
                          const SizedBox(height: 22),
                          const _SectionTitle(title: 'Menu Cepat'),
                          const SizedBox(height: 10),
                          _ResponsiveCardRows(
                            columns: menuColumns,
                            spacing: 12,
                            children: _menuItems
                                .map(
                                  (item) => _MenuTileCard(
                                    item: item,
                                    primaryColor: _primary,
                                    surfaceColor: _surfaceBg,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}

class _DailyRevenue {
  const _DailyRevenue({
    required this.date,
    required this.label,
    required this.amount,
  });

  final DateTime date;
  final String label;
  final int amount;
}

class _RevenueLineChartCard extends StatelessWidget {
  const _RevenueLineChartCard({
    required this.namaUser,
    required this.isAdmin,
    required this.primaryColor,
    required this.surfaceColor,
    required this.days,
    required this.series,
    required this.selectedIndex,
    required this.chartHeight,
    required this.onDaysChanged,
    required this.onSelectPoint,
    required this.formatRupiah,
    required this.formatShortRupiah,
  });

  final String namaUser;
  final bool isAdmin;
  final Color primaryColor;
  final Color surfaceColor;
  final int days;
  final List<_DailyRevenue> series;
  final int? selectedIndex;
  final double chartHeight;
  final ValueChanged<int> onDaysChanged;
  final ValueChanged<int> onSelectPoint;
  final String Function(int) formatRupiah;
  final String Function(int) formatShortRupiah;

  @override
  Widget build(BuildContext context) {
    final totalPeriod = series.fold<int>(0, (sum, e) => sum + e.amount);
    final maxAmount = series.fold<int>(
      0,
      (maxVal, e) => e.amount > maxVal ? e.amount : maxVal,
    );

    final activeIdx =
        (selectedIndex != null && selectedIndex! < series.length)
            ? selectedIndex!
            : (series.isNotEmpty ? series.length - 1 : -1);
    final activePoint = activeIdx >= 0 ? series[activeIdx] : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isAdmin
                              ? Colors.amber.shade50
                              : primaryColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isAdmin
                                ? Colors.amber.shade300
                                : primaryColor.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          isAdmin ? 'ADMIN PANEL' : 'KASIR PANEL',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: isAdmin
                                ? Colors.amber.shade900
                                : primaryColor,
                          ),
                        ),
                      ),
                      if (namaUser.isNotEmpty)
                        Text(
                          namaUser,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Chart Pendapatan',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Total $days hari: ${formatRupiah(totalPeriod)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RangePill(
                      label: '7H',
                      selected: days == 7,
                      primaryColor: primaryColor,
                      onTap: () => onDaysChanged(7),
                    ),
                    _RangePill(
                      label: '14H',
                      selected: days == 14,
                      primaryColor: primaryColor,
                      onTap: () => onDaysChanged(14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (activePoint != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.show_chart_rounded, size: 16, color: primaryColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${activePoint.label}, ${activePoint.date.day}/${activePoint.date.month}: ',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          TextSpan(
                            text: formatRupiah(activePoint.amount),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: chartHeight,
            child: series.isEmpty
                ? Center(
                    child: Text(
                      'Belum ada data pendapatan.',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatShortRupiah(maxAmount),
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                            ),
                          ),
                          Text(
                            formatShortRupiah(maxAmount ~/ 2),
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                            ),
                          ),
                          Text(
                            '0',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final count = series.length;
                            const horizontalPad = 12.0;
                            final usableWidth =
                                (constraints.maxWidth - horizontalPad * 2)
                                    .clamp(1.0, double.infinity);

                            int nearestIndex(double dx) {
                              if (count <= 1) return 0;
                              final step = usableWidth / (count - 1);
                              final raw = (dx - horizontalPad) / step;
                              return raw.round().clamp(0, count - 1);
                            }

                            return MouseRegion(
                              onHover: (event) {
                                final idx = nearestIndex(
                                  event.localPosition.dx,
                                );
                                if (idx != activeIdx) onSelectPoint(idx);
                              },
                              child: GestureDetector(
                                onTapDown: (details) => onSelectPoint(
                                  nearestIndex(details.localPosition.dx),
                                ),
                                onPanUpdate: (details) => onSelectPoint(
                                  nearestIndex(details.localPosition.dx),
                                ),
                                child: CustomPaint(
                                  size: Size(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  ),
                                  painter: _RevenueLinePainter(
                                    series: series,
                                    maxAmount: maxAmount,
                                    selectedIndex: activeIdx,
                                    primaryColor: primaryColor,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 34),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(series.length, (i) {
                    final showLabel =
                        days <= 7 || i.isEven || i == series.length - 1;
                    return Expanded(
                      child: Text(
                        showLabel ? series[i].label : '',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: i == activeIdx
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: i == activeIdx
                              ? primaryColor
                              : Colors.grey.shade500,
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
    required this.label,
    required this.selected,
    required this.primaryColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }
}

class _RevenueLinePainter extends CustomPainter {
  const _RevenueLinePainter({
    required this.series,
    required this.maxAmount,
    required this.selectedIndex,
    required this.primaryColor,
  });

  final List<_DailyRevenue> series;
  final int maxAmount;
  final int selectedIndex;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;

    const horizontalPad = 12.0;
    const verticalPad = 10.0;
    final chartWidth = (size.width - horizontalPad * 2).clamp(1.0, size.width);
    final chartHeight =
        (size.height - verticalPad * 2).clamp(1.0, size.height);

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;

    for (final ratio in [0.0, 0.5, 1.0]) {
      final y = verticalPad + chartHeight * ratio;
      canvas.drawLine(
        Offset(horizontalPad, y),
        Offset(size.width - horizontalPad, y),
        gridPaint,
      );
    }

    final points = <Offset>[];
    for (int i = 0; i < series.length; i++) {
      final x = series.length == 1
          ? size.width / 2
          : horizontalPad + (chartWidth * i / (series.length - 1));
      final factor = maxAmount > 0 ? (series[i].amount / maxAmount) : 0.0;
      final y = verticalPad + chartHeight * (1.0 - factor.clamp(0.0, 1.0));
      points.add(Offset(x, y));
    }

    // Area fill tipis di bawah garis
    final areaPath = Path()..moveTo(points.first.dx, verticalPad + chartHeight);
    for (final p in points) {
      areaPath.lineTo(p.dx, p.dy);
    }
    areaPath
      ..lineTo(points.last.dx, verticalPad + chartHeight)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primaryColor.withValues(alpha: 0.18),
          primaryColor.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromLTWH(0, verticalPad, size.width, chartHeight),
      );
    canvas.drawPath(areaPath, areaPaint);

    // Garis utama line chart
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }

    final linePaint = Paint()
      ..color = primaryColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    // Garis bantu vertikal pada titik aktif
    if (selectedIndex >= 0 && selectedIndex < points.length) {
      final active = points[selectedIndex];
      canvas.drawLine(
        Offset(active.dx, verticalPad),
        Offset(active.dx, verticalPad + chartHeight),
        Paint()
          ..color = primaryColor.withValues(alpha: 0.22)
          ..strokeWidth = 1.2,
      );
    }

    // Marker titik tiap hari
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final isSelected = i == selectedIndex;

      if (isSelected) {
        canvas.drawCircle(
          p,
          8,
          Paint()..color = primaryColor.withValues(alpha: 0.18),
        );
      }

      canvas.drawCircle(
        p,
        isSelected ? 5.2 : 3.5,
        Paint()..color = primaryColor,
      );
      canvas.drawCircle(
        p,
        isSelected ? 2.2 : 1.5,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueLinePainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.maxAmount != maxAmount ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.primaryColor != primaryColor;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
    );
  }
}

class _ResponsiveCardRows extends StatelessWidget {
  const _ResponsiveCardRows({
    required this.columns,
    required this.spacing,
    required this.children,
  });

  final int columns;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: spacing),
            children[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (int i = 0; i < children.length; i += columns) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
      final rowItems = <Widget>[];
      for (int col = 0; col < columns; col++) {
        if (col > 0) rowItems.add(SizedBox(width: spacing));
        final index = i + col;
        rowItems.add(
          Expanded(
            child: index < children.length ? children[index] : const SizedBox(),
          ),
        );
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rowItems,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DashboardMenuItem {
  const _DashboardMenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final String? badge;
}

class _MenuTileCard extends StatelessWidget {
  const _MenuTileCard({
    required this.item,
    required this.primaryColor,
    required this.surfaceColor,
  });

  final _DashboardMenuItem item;
  final Color primaryColor;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Icon(item.icon, color: primaryColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (item.badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.badge!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}