import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/models/product_model.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CheckoutSheet extends StatefulWidget {
  final List<CartItem> cart;
  final VoidCallback onCheckoutSuccess;
  final VoidCallback? onCartChanged;
  final bool embedded;

  const CheckoutSheet({
    super.key,
    required this.cart,
    required this.onCheckoutSuccess,
    this.onCartChanged,
    this.embedded = false,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  final _bayarController = TextEditingController();

  String _tipePesanan = 'Dine In';
  String _metodePembayaran = 'Tunai';
  bool _isSaving = false;

  int get _totalHarga =>
      widget.cart.fold(0, (sum, item) => sum + item.subtotal);

  int get _totalItem =>
      widget.cart.fold(0, (sum, item) => sum + item.quantity);

  int get _uangBayar => int.tryParse(_bayarController.text.trim()) ?? 0;

  int get _kembalian {
    if (_metodePembayaran != 'Tunai') return 0;
    return _uangBayar - _totalHarga;
  }

  void _notifyCartChanged() {
    widget.onCartChanged?.call();
  }

  void _editCatatan(CartItem item) {
    final catatanCtrl = TextEditingController(text: item.catatan);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Catatan: ${item.product.namaProduk}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: TextField(
            controller: catatanCtrl,
            maxLines: 3,
            minLines: 1,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Contoh: Level 5, Paha Atas, Tanpa Timun',
              filled: true,
              fillColor: AppColors.surfaceBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              setState(() {
                item.catatan = catatanCtrl.text.trim();
              });
              _notifyCartChanged();
              Navigator.pop(dialogContext);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ).then((_) => catatanCtrl.dispose());
  }

  Future<void> _simpanTransaksi() async {
    if (widget.cart.isEmpty) return;

    if (_metodePembayaran == 'Tunai' && _uangBayar < _totalHarga) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: const Text('Nominal uang bayar kurang dari total tagihan!'),
          backgroundColor: Colors.red.shade600,
        ),
      );
      return;
    }

    final int totalTransaksi = _totalHarga;
    final int uangBayarTransaksi =
        _metodePembayaran == 'Tunai' ? _uangBayar : totalTransaksi;
    final String metodeTransaksi = _metodePembayaran;
    final String tipeTransaksi = _tipePesanan;

    final payloadItems = widget.cart.map((item) => item.toRpcItem()).toList();

    final now = DateTime.now();
    final nomorInvoice =
        'INV-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(7)}';

    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final hostContext = rootNavigator.context;

    setState(() => _isSaving = true);

    try {
      final response = await supabase.rpc(
        'create_transaction_pos',
        params: {
          'p_nomor_invoice': nomorInvoice,
          'p_jumlah_bayar': uangBayarTransaksi,
          'p_metode_pembayaran': metodeTransaksi,
          'p_tipe_pesanan': tipeTransaksi,
          'p_items': payloadItems,
        },
      );

      final rows = response as List<dynamic>;
      if (rows.isEmpty) {
        throw Exception('Respons transaksi kosong dari server.');
      }

      final row = Map<String, dynamic>.from(rows.first as Map);
      final int totalServer =
          (row['total_harga'] as num?)?.toInt() ?? totalTransaksi;
      final int kembalianServer = (row['kembalian'] as num?)?.toInt() ?? 0;

      if (!mounted) return;

      _bayarController.clear();
      setState(() {
        _tipePesanan = 'Dine In';
        _metodePembayaran = 'Tunai';
      });

      if (!widget.embedded) {
        Navigator.of(context).pop();
      }

      widget.onCheckoutSuccess();

      if (!hostContext.mounted) return;

      showDialog(
        context: hostContext,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          icon: const Icon(
            Icons.check_circle_rounded,
            color: Colors.green,
            size: 60,
          ),
          title: const Text(
            'Transaksi Berhasil!',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No. Nota: $nomorInvoice',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Text(
                  'Total: ${formatRupiah(totalServer)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                if (metodeTransaksi == 'Tunai') ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kembalian: ${formatRupiah(kembalianServer)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Selesai',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          content: Text('Gagal menyimpan transaksi: ${e.message}'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          content: Text('Gagal menyimpan transaksi: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  void dispose() {
    _bayarController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(String label, {Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surfaceBg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
    );
  }

  Widget _buildCartItemRow(CartItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.namaProduk,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatRupiah(item.product.harga)} × ${item.quantity}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _editCatatan(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      item.catatan.isEmpty
                          ? '+ Tambah catatan'
                          : 'Catatan: ${item.catatan}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: item.catatan.isEmpty
                            ? AppColors.primary
                            : Colors.orange.shade800,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      if (item.quantity > 1) {
                        item.quantity--;
                      } else {
                        widget.cart.remove(item);
                        if (!widget.embedded && widget.cart.isEmpty) {
                          Navigator.pop(context);
                        }
                      }
                    });
                    _notifyCartChanged();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      item.quantity == 1
                          ? Icons.delete_outline_rounded
                          : Icons.remove_rounded,
                      size: 16,
                      color: item.quantity == 1
                          ? Colors.red.shade600
                          : Colors.black87,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '${item.quantity}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() => item.quantity++);
                    _notifyCartChanged();
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentControls() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackDropdowns = constraints.maxWidth < 310;

        final tipeDropdown = DropdownButtonFormField<String>(
          initialValue: _tipePesanan,
          isExpanded: true,
          decoration: _fieldDecoration('Tipe Pesanan'),
          items: ['Dine In', 'Take Away']
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(e, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _tipePesanan = val);
          },
        );

        final metodeDropdown = DropdownButtonFormField<String>(
          initialValue: _metodePembayaran,
          isExpanded: true,
          decoration: _fieldDecoration('Pembayaran'),
          items: ['Tunai', 'QRIS', 'Transfer']
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(e, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _metodePembayaran = val);
          },
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stackDropdowns) ...[
              tipeDropdown,
              const SizedBox(height: 10),
              metodeDropdown,
            ] else
              Row(
                children: [
                  Expanded(child: tipeDropdown),
                  const SizedBox(width: 10),
                  Expanded(child: metodeDropdown),
                ],
              ),
            if (_metodePembayaran == 'Tunai') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _bayarController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: _fieldDecoration(
                  'Uang Tunai Diterima (Rp)',
                  suffixIcon: TextButton(
                    onPressed: () {
                      _bayarController.text = _totalHarga.toString();
                      setState(() {});
                    },
                    child: const Text(
                      'Uang Pas',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _kembalian >= 0 ? 'Kembalian' : 'Kurang',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  Text(
                    formatRupiah(_kembalian.abs()),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _kembalian >= 0
                          ? Colors.green.shade700
                          : Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _isSaving ? null : _simpanTransaksi,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.3,
                        ),
                      )
                    : Text(
                        'Bayar ${formatRupiah(_totalHarga)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyCart() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.surfaceBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 30,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Keranjang masih kosong',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Klik menu di sebelah kiri untuk mulai membuat pesanan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPhoneModal =
        !widget.embedded && MediaQuery.sizeOf(context).width < Responsive.tabletMin;

    if (widget.embedded) {
      return Container(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pesanan Aktif',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  if (widget.cart.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$_totalItem item',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Kosongkan Keranjang',
                      onPressed: () {
                        setState(() {
                          widget.cart.clear();
                          _bayarController.clear();
                        });
                        _notifyCartChanged();
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.red.shade600,
                        size: 20,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: Colors.grey.shade200),
            Expanded(
              child: widget.cart.isEmpty
                  ? _buildEmptyCart()
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: widget.cart.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) =>
                          _buildCartItemRow(widget.cart[index]),
                    ),
            ),
            if (widget.cart.isNotEmpty) ...[
              Divider(height: 1, color: Colors.grey.shade200),
              Padding(
                padding: const EdgeInsets.all(16),
                child: _buildPaymentControls(),
              ),
            ],
          ],
        ),
      );
    }

    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom + (isPhoneModal ? media.padding.bottom : 0);
    final maxListHeight = media.size.height * (isPhoneModal ? 0.34 : 0.38);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Rincian Pesanan',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$_totalItem item',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (!isPhoneModal) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close_rounded,
                        color: Colors.grey.shade600,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: Colors.grey.shade200),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.cart.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) =>
                      _buildCartItemRow(widget.cart[index]),
                ),
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: Colors.grey.shade200),
              const SizedBox(height: 14),
              _buildPaymentControls(),
            ],
          ),
        ),
      ),
    );
  }
}
