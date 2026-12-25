import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:geprekbrotherid/service/pdf_report_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const Color _primary = AppColors.primary;
  static const Color _surfaceBg = AppColors.surfaceBg;

  final TextEditingController _searchCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isExportingPdf = false;
  String _query = '';
  String _filter = 'today'; // today | week | range
  DateTimeRange? _customRange;
  List<_TransactionSummary> _transactions = [];
  Map<String, String> _kasirNames = {};
  _TransactionSummary? _selectedTx;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

  String _formatTanggalPendek(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTanggal(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${_formatTanggalPendek(local)}, $hh:$mm';
  }

  Future<void> _loadTransactions({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final response = await supabase
          .from('transactions')
          .select(
            'id, nomor_invoice, user_id, total_harga, jumlah_bayar, '
            'kembalian, metode_pembayaran, tipe_pesanan, waktu_transaksi',
          )
          .order('waktu_transaksi', ascending: false)
          .limit(300);

      final rows = (response as List)
          .map(
            (e) => _TransactionSummary.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();

      final userIds = rows
          .map((r) => r.userId)
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      final Map<String, String> namesMap = {};
      if (userIds.isNotEmpty) {
        try {
          final profilesRes = await supabase
              .from('profiles')
              .select('id, nama')
              .inFilter('id', userIds);

          for (final p in (profilesRes as List)) {
            final id = p['id']?.toString();
            final nama = (p['nama'] as String?)?.trim();
            if (id != null && nama != null && nama.isNotEmpty) {
              namesMap[id] = nama;
            }
          }
        } on PostgrestException {
          // Abaikan jika RLS membatasi baca profil user lain.
        }
      }

      if (!mounted) return;
      setState(() {
        _transactions = rows;
        _kasirNames = namesMap;
        if (_selectedTx != null) {
          final stillExists = rows.any((r) => r.id == _selectedTx!.id);
          if (!stillExists) _selectedTx = null;
        }
        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack('Gagal memuat riwayat order: ${e.message}', isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack('Gagal memuat riwayat order: $e', isError: true);
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final initialRange =
        _customRange ??
        DateTimeRange(
          start: now.subtract(const Duration(days: 6)),
          end: now,
        );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initialRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: _primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;
    setState(() {
      _customRange = picked;
      _filter = 'range';
    });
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

  List<_TransactionSummary> get _filteredTransactions {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));
    final startOfWeek = startOfToday.subtract(const Duration(days: 6));
    final q = _query.trim().toLowerCase();

    DateTime? rangeStart;
    DateTime? rangeEndExclusive;
    if (_filter == 'range' && _customRange != null) {
      rangeStart = DateTime(
        _customRange!.start.year,
        _customRange!.start.month,
        _customRange!.start.day,
      );
      rangeEndExclusive = DateTime(
        _customRange!.end.year,
        _customRange!.end.month,
        _customRange!.end.day,
      ).add(const Duration(days: 1));
    }

    return _transactions.where((tx) {
      final localTime = tx.waktuTransaksi?.toLocal();

      if (_filter == 'today') {
        if (localTime == null ||
            localTime.isBefore(startOfToday) ||
            !localTime.isBefore(endOfToday)) {
          return false;
        }
      } else if (_filter == 'week') {
        if (localTime == null ||
            localTime.isBefore(startOfWeek) ||
            !localTime.isBefore(endOfToday)) {
          return false;
        }
      } else if (_filter == 'range') {
        if (rangeStart == null || rangeEndExclusive == null) return false;
        if (localTime == null ||
            localTime.isBefore(rangeStart) ||
            !localTime.isBefore(rangeEndExclusive)) {
          return false;
        }
      }

      if (q.isEmpty) return true;
      final kasir = (tx.userId != null ? _kasirNames[tx.userId] : '') ?? '';
      return tx.nomorInvoice.toLowerCase().contains(q) ||
          tx.metodePembayaran.toLowerCase().contains(q) ||
          tx.tipePesanan.toLowerCase().contains(q) ||
          kasir.toLowerCase().contains(q);
    }).toList();
  }

  String get _rangeLabel {
    if (_customRange == null) return 'Rentang';
    final start = _formatTanggalPendek(_customRange!.start);
    final end = _formatTanggalPendek(_customRange!.end);
    return start == end ? start : '$start - $end';
  }

  String _filterLabelForPdf() {
    switch (_filter) {
      case 'today':
        return 'Hari Ini';
      case 'week':
        return '7 Hari Terakhir';
      case 'range':
        return _customRange == null ? 'Rentang' : 'Rentang: $_rangeLabel';
      default:
        return 'Semua';
    }
  }

  Future<void> _exportPdf() async {
    if (_isExportingPdf || _isLoading) return;

    final items = _filteredTransactions;
    final totalOmzet = items.fold<int>(0, (sum, item) => sum + item.totalHarga);
    final rows = items
        .map(
          (tx) => OrderPdfRowData(
            invoice: tx.nomorInvoice.isNotEmpty
                ? tx.nomorInvoice
                : 'INV-${tx.id}',
            waktu: _formatTanggal(tx.waktuTransaksi),
            kasir: (tx.userId != null ? _kasirNames[tx.userId] : null) ?? 'Kasir',
            tipePesanan: tx.tipePesanan,
            metodePembayaran: tx.metodePembayaran,
            totalHarga: tx.totalHarga,
          ),
        )
        .toList();

    setState(() => _isExportingPdf = true);
    try {
      await OrdersPdfExporter.exportFilteredOrders(
        rows: rows,
        totalOmzet: totalOmzet,
        filterLabel: _filterLabelForPdf(),
        searchQuery: _query,
        generatedAtLabel: _formatTanggal(DateTime.now()),
        filePrefix: _filter,
        formatRupiah: _formatRupiah,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Gagal export PDF: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  void _openDetailSheet(_TransactionSummary tx, {required bool isDesktop}) {
    if (isDesktop) {
      setState(() => _selectedTx = tx);
      return;
    }

    final kasirName =
        (tx.userId != null ? _kasirNames[tx.userId] : null) ?? 'Kasir';

    showResponsiveModal(
      context: context,
      dialogMaxWidth: 500,
      builder: (_) => _TransactionDetailSheet(
        transaction: tx,
        kasirName: kasirName,
        primaryColor: _primary,
        surfaceColor: _surfaceBg,
        formatRupiah: _formatRupiah,
        formatTanggal: _formatTanggal,
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (val) => setState(() => _query = val),
      decoration: InputDecoration(
        hintText: 'Cari invoice, metode bayar, kasir...',
        hintStyle: TextStyle(color: Colors.grey.shade500),
        prefixIcon: Icon(Icons.search_rounded, color: Colors.grey.shade500),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
              ),
        filled: true,
        fillColor: _surfaceBg,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildFilterPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChipPill(
            label: 'Hari Ini',
            selected: _filter == 'today',
            onTap: () => setState(() => _filter = 'today'),
          ),
          const SizedBox(width: 8),
          _FilterChipPill(
            label: '7 Hari',
            selected: _filter == 'week',
            onTap: () => setState(() => _filter = 'week'),
          ),
          const SizedBox(width: 8),
          _FilterChipPill(
            label: _filter == 'range' ? _rangeLabel : 'Rentang',
            icon: Icons.date_range_rounded,
            selected: _filter == 'range',
            onTap: _pickDateRange,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredTransactions;
    final totalOmzet = items.fold<int>(0, (sum, item) => sum + item.totalHarga);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= Responsive.desktopMin;
    final isWideHeader = screenWidth >= 680;
    final horizontalPad = Responsive.horizontalPadding(screenWidth);

    final activeDesktopTx = isDesktop
        ? (items.any((e) => e.id == _selectedTx?.id)
              ? _selectedTx
              : (items.isNotEmpty ? items.first : null))
        : null;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: const Text(
          'Riwayat Order',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: Colors.grey.shade200),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading
                ? null
                : () => _loadTransactions(showLoading: false),
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              onPressed: (_isLoading || _isExportingPdf) ? null : _exportPdf,
              tooltip: 'Export PDF',
              icon: _isExportingPdf
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primary,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            child: ResponsiveContent(
              maxWidth: 1320,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  12,
                  horizontalPad,
                  14,
                ),
                child: isWideHeader
                    ? Row(
                        children: [
                          Expanded(child: _buildSearchField()),
                          const SizedBox(width: 16),
                          _buildFilterPills(),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSearchField(),
                          const SizedBox(height: 10),
                          _buildFilterPills(),
                        ],
                      ),
              ),
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: _primary),
                  )
                : SafeArea(
                    top: false,
                    child: ResponsiveContent(
                      maxWidth: 1320,
                      child: isDesktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 11,
                                  child: RefreshIndicator(
                                    color: _primary,
                                    onRefresh: () =>
                                        _loadTransactions(showLoading: false),
                                    child: ListView.separated(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: EdgeInsets.fromLTRB(
                                        horizontalPad,
                                        16,
                                        16,
                                        24,
                                      ),
                                      itemCount: items.isEmpty
                                          ? 2
                                          : items.length + 1,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        if (index == 0) {
                                          return _SummaryBanner(
                                            count: items.length,
                                            totalOmzet: totalOmzet,
                                            formatRupiah: _formatRupiah,
                                          );
                                        }
                                        if (items.isEmpty) {
                                          return _buildEmptyState();
                                        }
                                        final tx = items[index - 1];
                                        final kasirName =
                                            (tx.userId != null
                                                ? _kasirNames[tx.userId]
                                                : null) ??
                                            'Kasir';
                                        return _TransactionCard(
                                          transaction: tx,
                                          kasirName: kasirName,
                                          selected:
                                              activeDesktopTx?.id == tx.id,
                                          primaryColor: _primary,
                                          surfaceColor: _surfaceBg,
                                          formatRupiah: _formatRupiah,
                                          formatTanggal: _formatTanggal,
                                          onTap: () => _openDetailSheet(
                                            tx,
                                            isDesktop: true,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 9,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      0,
                                      16,
                                      horizontalPad,
                                      24,
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(22),
                                        border: Border.all(
                                          color: Colors.grey.shade200,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: activeDesktopTx == null
                                          ? Center(
                                              child: Text(
                                                'Pilih transaksi untuk melihat detail.',
                                                style: TextStyle(
                                                  color: Colors.grey.shade500,
                                                ),
                                              ),
                                            )
                                          : _TransactionDetailSheet(
                                              key: ValueKey(activeDesktopTx.id),
                                              transaction: activeDesktopTx,
                                              kasirName:
                                                  (activeDesktopTx.userId !=
                                                          null
                                                      ? _kasirNames[activeDesktopTx
                                                            .userId]
                                                      : null) ??
                                                  'Kasir',
                                              primaryColor: _primary,
                                              surfaceColor: _surfaceBg,
                                              formatRupiah: _formatRupiah,
                                              formatTanggal: _formatTanggal,
                                              embedded: true,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : RefreshIndicator(
                              color: _primary,
                              onRefresh: () =>
                                  _loadTransactions(showLoading: false),
                              child: ListView.separated(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(
                                  horizontalPad,
                                  16,
                                  horizontalPad,
                                  24 + MediaQuery.paddingOf(context).bottom,
                                ),
                                itemCount:
                                    items.isEmpty ? 2 : items.length + 1,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  if (index == 0) {
                                    return _SummaryBanner(
                                      count: items.length,
                                      totalOmzet: totalOmzet,
                                      formatRupiah: _formatRupiah,
                                    );
                                  }

                                  if (items.isEmpty) {
                                    return _buildEmptyState();
                                  }

                                  final tx = items[index - 1];
                                  final kasirName =
                                      (tx.userId != null
                                          ? _kasirNames[tx.userId]
                                          : null) ??
                                      'Kasir';

                                  return _TransactionCard(
                                    transaction: tx,
                                    kasirName: kasirName,
                                    primaryColor: _primary,
                                    surfaceColor: _surfaceBg,
                                    formatRupiah: _formatRupiah,
                                    formatTanggal: _formatTanggal,
                                    onTap: () => _openDetailSheet(
                                      tx,
                                      isDesktop: false,
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 72),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 46,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 10),
          Text(
            _query.isEmpty
                ? 'Belum ada transaksi pada periode ini.'
                : 'Order "$_query" tidak ditemukan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? _OrdersScreenState._primary.withValues(alpha: 0.1)
              : _OrdersScreenState._surfaceBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? _OrdersScreenState._primary.withValues(alpha: 0.35)
                : Colors.grey.shade200,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? _OrdersScreenState._primary
                    : Colors.grey.shade700,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? _OrdersScreenState._primary
                    : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({
    required this.count,
    required this.totalOmzet,
    required this.formatRupiah,
  });

  final int count;
  final int totalOmzet;
  final String Function(int) formatRupiah;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Transaksi',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count order',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 36,
            color: Colors.grey.shade200,
            margin: const EdgeInsets.symmetric(horizontal: 14),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Pendapatan',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  formatRupiah(totalOmzet),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _OrdersScreenState._primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({
    required this.transaction,
    required this.kasirName,
    required this.primaryColor,
    required this.surfaceColor,
    required this.formatRupiah,
    required this.formatTanggal,
    required this.onTap,
    this.selected = false,
  });

  final _TransactionSummary transaction;
  final String kasirName;
  final Color primaryColor;
  final Color surfaceColor;
  final String Function(int) formatRupiah;
  final String Function(DateTime?) formatTanggal;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: selected ? primaryColor.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? primaryColor : Colors.grey.shade200,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Icon(Icons.receipt_long_rounded, color: primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            transaction.nomorInvoice.isNotEmpty
                                ? transaction.nomorInvoice
                                : 'INV-${transaction.id}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                            transaction.metodePembayaran.toUpperCase(),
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
                      '${formatTanggal(transaction.waktuTransaksi)} • $kasirName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    if (transaction.tipePesanan.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        transaction.tipePesanan,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(transaction.totalHarga),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionDetailSheet extends StatefulWidget {
  const _TransactionDetailSheet({
    super.key,
    required this.transaction,
    required this.kasirName,
    required this.primaryColor,
    required this.surfaceColor,
    required this.formatRupiah,
    required this.formatTanggal,
    this.embedded = false,
  });

  final _TransactionSummary transaction;
  final String kasirName;
  final Color primaryColor;
  final Color surfaceColor;
  final String Function(int) formatRupiah;
  final String Function(DateTime?) formatTanggal;
  final bool embedded;

  @override
  State<_TransactionDetailSheet> createState() => _TransactionDetailSheetState();
}

class _TransactionDetailSheetState extends State<_TransactionDetailSheet> {
  bool _isLoading = true;
  String? _error;
  List<_TransactionDetailItem> _details = [];

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    try {
      final rows = await supabase
          .from('transaction_details')
          .select(
            'id, nama_produk_snapshot, jumlah, harga_satuan, subtotal, catatan',
          )
          .eq('transaction_id', widget.transaction.id)
          .order('id', ascending: true);

      if (!mounted) return;
      setState(() {
        _details = (rows as List)
            .map(
              (e) => _TransactionDetailItem.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.transaction;
    final isPhoneModal =
        !widget.embedded &&
        MediaQuery.sizeOf(context).width < Responsive.tabletMin;

    final bodyContent = Column(
      mainAxisSize: widget.embedded ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isPhoneModal) ...[
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.nomorInvoice.isNotEmpty
                        ? tx.nomorInvoice
                        : 'INV-${tx.id}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${widget.formatTanggal(tx.waktuTransaksi)} • ${widget.kasirName}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: widget.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                tx.tipePesanan.isNotEmpty ? tx.tipePesanan : 'POS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: widget.primaryColor,
                ),
              ),
            ),
            if (!widget.embedded && !isPhoneModal) ...[
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: Colors.grey.shade600),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: Colors.grey.shade200),
        const SizedBox(height: 12),
        const Text(
          'Item Pesanan',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Gagal memuat detail: $_error',
              style: TextStyle(color: Colors.red.shade600, fontSize: 12.5),
            ),
          )
        else if (_details.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Tidak ada rincian item.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
            ),
          )
        else
          Flexible(
            fit: widget.embedded ? FlexFit.tight : FlexFit.loose,
            child: ListView.separated(
              shrinkWrap: !widget.embedded,
              itemCount: _details.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final item = _details[i];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: widget.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.jumlah}x ${item.namaProdukSnapshot}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              '@ ${widget.formatRupiah(item.hargaSatuan)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            if (item.catatan != null &&
                                item.catatan!.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  'Catatan: ${item.catatan!.trim()}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontStyle: FontStyle.italic,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        widget.formatRupiah(item.subtotal),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 14),
        Divider(height: 1, color: Colors.grey.shade200),
        const SizedBox(height: 10),
        _SummaryRow(
          label: 'Metode Pembayaran',
          value: tx.metodePembayaran.toUpperCase(),
        ),
        _SummaryRow(
          label: 'Total Harga',
          value: widget.formatRupiah(tx.totalHarga),
          isBold: true,
        ),
        _SummaryRow(
          label: 'Jumlah Bayar',
          value: widget.formatRupiah(tx.jumlahBayar),
        ),
        _SummaryRow(
          label: 'Kembalian',
          value: widget.formatRupiah(tx.kembalian),
        ),
      ],
    );

    if (widget.embedded) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: bodyContent,
      );
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: bodyContent,
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: isBold ? Colors.black87 : Colors.grey.shade600,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 15 : 13.5,
              color: isBold ? _OrdersScreenState._primary : Colors.black87,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionSummary {
  const _TransactionSummary({
    required this.id,
    required this.nomorInvoice,
    required this.userId,
    required this.totalHarga,
    required this.jumlahBayar,
    required this.kembalian,
    required this.metodePembayaran,
    required this.tipePesanan,
    required this.waktuTransaksi,
  });

  final int id;
  final String nomorInvoice;
  final String? userId;
  final int totalHarga;
  final int jumlahBayar;
  final int kembalian;
  final String metodePembayaran;
  final String tipePesanan;
  final DateTime? waktuTransaksi;

  factory _TransactionSummary.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    final rawTime = json['waktu_transaksi']?.toString();
    return _TransactionSummary(
      id: toInt(json['id']),
      nomorInvoice: (json['nomor_invoice'] ?? '').toString(),
      userId: json['user_id']?.toString(),
      totalHarga: toInt(json['total_harga']),
      jumlahBayar: toInt(json['jumlah_bayar']),
      kembalian: toInt(json['kembalian']),
      metodePembayaran: (json['metode_pembayaran'] ?? 'tunai').toString(),
      tipePesanan: (json['tipe_pesanan'] ?? '').toString(),
      waktuTransaksi: rawTime != null ? DateTime.tryParse(rawTime) : null,
    );
  }
}

class _TransactionDetailItem {
  const _TransactionDetailItem({
    required this.id,
    required this.namaProdukSnapshot,
    required this.jumlah,
    required this.hargaSatuan,
    required this.subtotal,
    this.catatan,
  });

  final int id;
  final String namaProdukSnapshot;
  final int jumlah;
  final int hargaSatuan;
  final int subtotal;
  final String? catatan;

  factory _TransactionDetailItem.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    return _TransactionDetailItem(
      id: toInt(json['id']),
      namaProdukSnapshot: (json['nama_produk_snapshot'] ?? '').toString(),
      jumlah: toInt(json['jumlah']),
      hargaSatuan: toInt(json['harga_satuan']),
      subtotal: toInt(json['subtotal']),
      catatan: json['catatan']?.toString(),
    );
  }
}