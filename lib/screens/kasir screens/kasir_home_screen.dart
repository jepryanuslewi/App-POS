import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/models/product_model.dart';
import 'package:geprekbrotherid/screens/checkout_sheet.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:geprekbrotherid/service/app_cache_service.dart';

class KasirHomeScreen extends StatefulWidget {
  const KasirHomeScreen({super.key, this.initialRole, this.initialNama});

  final String? initialRole;
  final String? initialNama;

  @override
  State<KasirHomeScreen> createState() => _KasirHomeScreenState();
}

class _KasirHomeScreenState extends State<KasirHomeScreen> {
  static const Color _primary = AppColors.primary;
  static const Color _surfaceBg = AppColors.surfaceBg;

  final TextEditingController _searchCtrl = TextEditingController();

  List<Product> _products = [];
  final List<CartItem> _cart = [];
  bool _isLoading = true;
  String _role = 'kasir';
  String? _namaUser;
  String _query = '';

  bool get _isAdmin => _role == 'admin';

  List<Product> get _filteredProducts {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products
        .where((p) => p.namaProduk.toLowerCase().contains(q))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _role = (widget.initialRole ?? 'kasir').toLowerCase().trim();
    _namaUser = widget.initialNama?.trim();
    _ambilProfilUser();
    _ambilDataMenu();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _ambilProfilUser() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final profile = await AppCacheService.getProfile(
        user.id,
        onCached: (cached) {
          if (!mounted) return;
          final fetchedRole = (cached['role'] as String?)?.toLowerCase().trim();
          final fetchedNama = (cached['nama'] as String?)?.trim();
          setState(() {
            if (fetchedRole != null && fetchedRole.isNotEmpty) {
              _role = fetchedRole;
            }
            if (fetchedNama != null && fetchedNama.isNotEmpty) {
              _namaUser = fetchedNama;
            }
          });
        },
      );

      if (!mounted) return;
      final fetchedRole = (profile?['role'] as String?)?.toLowerCase().trim();
      final fetchedNama = (profile?['nama'] as String?)?.trim();

      setState(() {
        if (fetchedRole != null && fetchedRole.isNotEmpty) {
          _role = fetchedRole;
        }
        if (fetchedNama != null && fetchedNama.isNotEmpty) {
          _namaUser = fetchedNama;
        }
      });
    } catch (_) {
      // Tetap gunakan role & nama awal jika query profil gagal.
    }
  }

  Future<void> _ambilDataMenu({bool showLoading = true}) async {
    if (showLoading) {
      setState(() => _isLoading = true);
    }
    try {
      final allProducts = await AppCacheService.getProducts(
        forceRefresh: !showLoading,
        onCached: (cached) {
          if (!mounted) return;
          setState(() {
            _products = cached.where((p) => p.isTersedia).toList();
            _isLoading = false;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _products = allProducts.where((p) => p.isTersedia).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text('Gagal memuat menu: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  }

  void _tambahKeKeranjang(Product product) {
    setState(() {
      final index = _cart.indexWhere((item) => item.product.id == product.id);
      if (index != -1) {
        _cart[index].quantity++;
      } else {
        _cart.add(CartItem(product: product));
      }
    });
  }

  void _kurangiDariKeranjang(Product product) {
    setState(() {
      final index = _cart.indexWhere((item) => item.product.id == product.id);
      if (index != -1) {
        if (_cart[index].quantity > 1) {
          _cart[index].quantity--;
        } else {
          _cart.removeAt(index);
        }
      }
    });
  }

  int _jumlahDiKeranjang(int productId) {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    return index != -1 ? _cart[index].quantity : 0;
  }

  int get _totalHarga => _cart.fold(0, (sum, item) => sum + item.subtotal);
  int get _totalItem => _cart.fold(0, (sum, item) => sum + item.quantity);

  void _bukaCheckout() {
    showResponsiveModal(
      context: context,
      dialogMaxWidth: 500,
      builder: (_) => CheckoutSheet(
        cart: _cart,
        onCheckoutSuccess: () {
          setState(() => _cart.clear());
          _ambilDataMenu(showLoading: false);
        },
        onCartChanged: () {
          if (mounted) setState(() {});
        },
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _buildRoleBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _isAdmin
            ? Colors.amber.shade50
            : _primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _isAdmin
              ? Colors.amber.shade300
              : _primary.withValues(alpha: 0.2),
        ),
      ),
      child: Text(
        _isAdmin ? 'ADMIN' : 'KASIR',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: _isAdmin ? Colors.amber.shade900 : _primary,
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (val) => setState(() => _query = val),
      decoration: InputDecoration(
        hintText: 'Cari menu...',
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

  Widget _buildHeader(double availableWidth) {
    final isWideHeader = availableWidth >= 620;
    final horizontalPad = Responsive.horizontalPadding(availableWidth);

    final userRow = Row(
      mainAxisSize: isWideHeader ? MainAxisSize.min : MainAxisSize.max,
      children: [
        _buildRoleBadge(),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            _namaUser != null && _namaUser!.isNotEmpty
                ? _namaUser!
                : 'Mode ${_isAdmin ? 'Admin' : 'Kasir'}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(horizontalPad, 12, horizontalPad, 14),
      child: isWideHeader
          ? Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: userRow,
                ),
                const SizedBox(width: 16),
                Expanded(child: _buildSearchField()),
              ],
            )
          : Column(
              children: [
                userRow,
                const SizedBox(height: 10),
                _buildSearchField(),
              ],
            ),
    );
  }

  Widget _buildProductCard(Product produk, {required bool isCompact}) {
    final qty = _jumlahDiKeranjang(produk.id);
    final selected = qty > 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? _primary : Colors.grey.shade200,
          width: selected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _tambahKeKeranjang(produk),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 8 : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          produk.gambarUrl != null &&
                              produk.gambarUrl!.isNotEmpty
                          ? Image.network(
                              produk.gambarUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.fastfood_rounded,
                                size: 38,
                                color: _primary,
                              ),
                            )
                          : const Icon(
                              Icons.fastfood_rounded,
                              size: 38,
                              color: _primary,
                            ),
                    ),
                    if (selected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${qty}x',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                produk.namaProduk,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: isCompact ? 12.5 : 13.5,
                  height: 1.2,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                formatRupiah(produk.harga),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w700,
                  fontSize: isCompact ? 12.5 : 13,
                ),
              ),
              const SizedBox(height: 6),
              if (selected)
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: _surfaceBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _kurangiDariKeranjang(produk),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Icon(
                            qty == 1 ? Icons.delete_outline : Icons.remove,
                            size: 16,
                            color: Colors.red.shade600,
                          ),
                        ),
                      ),
                      Text(
                        '$qty',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _tambahKeKeranjang(produk),
                        child: const Padding(
                          padding: EdgeInsets.all(5),
                          child: Icon(Icons.add, size: 16, color: _primary),
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 32,
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _tambahKeKeranjang(produk),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _primary,
                      backgroundColor: _primary.withValues(alpha: 0.05),
                      side: BorderSide(color: _primary.withValues(alpha: 0.2)),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      '+ Tambah',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogPane(
    List<Product> items, {
    required bool showBottomCartSpacing,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompact = width < Responsive.compactPhoneMax;
        final horizontalPad = Responsive.horizontalPadding(width);
        final columns = width >= 1100
            ? 5
            : width >= 840
            ? 4
            : width >= 600
            ? 3
            : 2;
        final spacing = isCompact ? 10.0 : 12.0;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
        final baseExtent = isCompact ? 236.0 : (width >= 600 ? 256.0 : 246.0);
        final cardExtent = baseExtent + (textScale - 1.0) * 64.0;

        return Column(
          children: [
            _buildHeader(width),
            Divider(height: 1, color: Colors.grey.shade200),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: _primary),
                    )
                  : RefreshIndicator(
                      color: _primary,
                      onRefresh: () => _ambilDataMenu(showLoading: false),
                      child: items.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height:
                                      (constraints.maxHeight * 0.25).clamp(
                                        64.0,
                                        160.0,
                                      ),
                                ),
                                Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 44,
                                  color: Colors.grey.shade400,
                                ),
                                const SizedBox(height: 10),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: Text(
                                    _query.isEmpty
                                        ? 'Belum ada menu tersedia.\nTarik ke bawah atau tekan muat ulang.'
                                        : 'Menu "$_query" tidak ditemukan.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : GridView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(
                                horizontalPad,
                                16,
                                horizontalPad,
                                showBottomCartSpacing && _cart.isNotEmpty
                                    ? 112 + MediaQuery.paddingOf(context).bottom
                                    : 24 + MediaQuery.paddingOf(context).bottom,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: cardExtent,
                                    crossAxisSpacing: spacing,
                                    mainAxisSpacing: spacing,
                                  ),
                              itemCount: items.length,
                              itemBuilder: (_, index) => _buildProductCard(
                                items[index],
                                isCompact: isCompact,
                              ),
                            ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFloatingCartBar() {
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _cart.clear()),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.red.shade50,
                    foregroundColor: Colors.red.shade600,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  tooltip: 'Kosongkan Keranjang',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_totalItem item dipilih',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        formatRupiah(_totalHarga),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _bukaCheckout,
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(
                    Icons.shopping_cart_checkout_rounded,
                    size: 18,
                  ),
                  label: const Text(
                    'Bayar',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredProducts;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= Responsive.desktopMin;
    final sidePanelWidth = screenWidth >= Responsive.wideDesktopMin
        ? 400.0
        : 360.0;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: Center(
          child: const Text(
            'Geprek Brother',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: Colors.grey.shade200),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton.filledTonal(
              onPressed: () => Navigator.pushNamed(context, '/profile'),
              style: IconButton.styleFrom(
                backgroundColor: _primary.withValues(alpha: 0.08),
                foregroundColor: _primary,
              ),
              icon: const Icon(Icons.person_outline_rounded),
              tooltip: 'Profil',
            ),
          ),
        ],
      ),
      body: isDesktop
          ? Row(
              children: [
                Expanded(
                  child: _buildCatalogPane(
                    items,
                    showBottomCartSpacing: false,
                  ),
                ),
                VerticalDivider(width: 1, color: Colors.grey.shade200),
                SizedBox(
                  width: sidePanelWidth,
                  child: CheckoutSheet(
                    cart: _cart,
                    embedded: true,
                    onCheckoutSuccess: () {
                      setState(() => _cart.clear());
                      _ambilDataMenu(showLoading: false);
                    },
                    onCartChanged: () {
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ],
            )
          : Stack(
              children: [
                _buildCatalogPane(items, showBottomCartSpacing: true),
                if (_cart.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _buildFloatingCartBar(),
                  ),
              ],
            ),
    );
  }
}
