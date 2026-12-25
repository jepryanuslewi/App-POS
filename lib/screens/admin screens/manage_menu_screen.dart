import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/models/product_model.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:geprekbrotherid/service/app_cache_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ManageMenuScreenAdmin extends StatefulWidget {
  const ManageMenuScreenAdmin({super.key});

  @override
  State<ManageMenuScreenAdmin> createState() => _ManageMenuScreenAdminState();
}

class _ManageMenuScreenAdminState extends State<ManageMenuScreenAdmin> {
  static const Color _primary = AppColors.primary;
  static const Color _surfaceBg = AppColors.surfaceBg;
  static const Color _border = AppColors.border;

  final TextEditingController _searchCtrl = TextEditingController();

  List<Product> _products = [];
  List<Map<String, dynamic>> _categories = [];

  bool _isLoading = true;
  String _searchQuery = '';
  int? _selectedCategoryFilter;
  final Set<int> _busyProductIds = {};

  @override
  void initState() {
    super.initState();
    _muatData();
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

  String _namaKategori(int? categoryId) {
    if (categoryId == null) return 'Umum';
    for (final c in _categories) {
      if (c['id'] == categoryId) {
        return (c['nama_kategori'] ?? 'Umum').toString();
      }
    }
    return 'Umum';
  }

  Future<void> _muatData({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final forceRefresh = !showLoading;
      final results = await Future.wait([
        AppCacheService.getProducts(
          forceRefresh: forceRefresh,
          onCached: (cached) {
            if (!mounted) return;
            setState(() {
              _products = cached;
              _isLoading = false;
            });
          },
        ),
        AppCacheService.getCategories(
          forceRefresh: forceRefresh,
          onCached: (cached) {
            if (!mounted) return;
            setState(() {
              _categories = cached;
            });
          },
        ),
      ]);

      final products = results[0] as List<Product>;
      final categories = results[1] as List<Map<String, dynamic>>;

      if (!mounted) return;

      setState(() {
        _products = products;
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _tampilkanPesan('Gagal memuat data: $e', isError: true);
    }
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(pesan),
          backgroundColor: isError ? Colors.red.shade600 : Colors.black87,
        ),
      );
  }

  Future<String> _uploadGambar(Uint8List bytes, String fileNameSource) async {
    final dotIndex = fileNameSource.lastIndexOf('.');
    final extension = dotIndex != -1
        ? fileNameSource.substring(dotIndex + 1).toLowerCase()
        : 'jpg';
    final fileName = 'menu_${DateTime.now().microsecondsSinceEpoch}.$extension';

    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };

    await supabase.storage
        .from('menu-images')
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: FileOptions(
            upsert: false,
            cacheControl: '3600',
            contentType: contentType,
          ),
        );

    return supabase.storage.from('menu-images').getPublicUrl(fileName);
  }

  Future<void> _toggleTersedia(Product produk, bool nilaiBaru) async {
    if (_busyProductIds.contains(produk.id)) return;

    setState(() => _busyProductIds.add(produk.id));

    try {
      await supabase
          .from('products')
          .update({'is_tersedia': nilaiBaru})
          .eq('id', produk.id);

      AppCacheService.invalidateProducts();
      await _muatData(showLoading: false);
      if (!mounted) return;

      _tampilkanPesan(
        nilaiBaru ? 'Menu ditandai tersedia' : 'Menu ditandai habis',
      );
    } catch (e) {
      if (!mounted) return;
      _tampilkanPesan('Gagal mengubah status: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyProductIds.remove(produk.id));
      }
    }
  }

  Future<void> _hapusMenu(Product produk) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Hapus Menu',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Hapus "${produk.namaProduk}" dari daftar menu?',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.grey.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Hapus',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (konfirmasi != true || !mounted) return;
    if (_busyProductIds.contains(produk.id)) return;

    setState(() => _busyProductIds.add(produk.id));

    try {
      await supabase.from('products').delete().eq('id', produk.id);

      AppCacheService.invalidateProducts();
      if (!mounted) return;
      setState(() => _products.removeWhere((item) => item.id == produk.id));
      await _muatData(showLoading: false);
      if (!mounted) return;
      _tampilkanPesan('Menu berhasil dihapus');
    } catch (e) {
      if (!mounted) return;
      _tampilkanPesan('Gagal menghapus menu: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyProductIds.remove(produk.id));
      }
    }
  }

  Future<void> _tampilkanFormMenu({Product? produk}) async {
    final namaCtrl = TextEditingController(text: produk?.namaProduk ?? '');
    final hargaCtrl = TextEditingController(
      text: produk == null ? '' : '${produk.harga}',
    );

    int? selectedCategoryId =
        produk?.categoryId ??
        (_categories.isNotEmpty ? _categories.first['id'] as int? : null);

    Uint8List? selectedImageBytes;
    String? selectedImageName;
    bool isSaving = false;
    String? formError;

    InputDecoration fieldDecoration(String label) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
        filled: true,
        fillColor: _surfaceBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      );
    }

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> pilihGambar() async {
              try {
                final pickedFile = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1200,
                  imageQuality: 80,
                );

                if (pickedFile == null) return;
                final bytes = await pickedFile.readAsBytes();
                setDialogState(() {
                  selectedImageBytes = bytes;
                  selectedImageName = pickedFile.name;
                  formError = null;
                });
              } catch (e) {
                setDialogState(() => formError = 'Gagal memilih gambar: $e');
              }
            }

            Future<void> simpanMenu() async {
              final nama = namaCtrl.text.trim();
              final harga = int.tryParse(hargaCtrl.text.trim());

              if (nama.isEmpty) {
                setDialogState(() => formError = 'Nama menu wajib diisi.');
                return;
              }
              if (harga == null || harga <= 0) {
                setDialogState(() => formError = 'Harga harus lebih dari 0.');
                return;
              }

              setDialogState(() {
                isSaving = true;
                formError = null;
              });

              try {
                String? finalImageUrl = produk?.gambarUrl;
                if (selectedImageBytes != null) {
                  finalImageUrl = await _uploadGambar(
                    selectedImageBytes!,
                    selectedImageName ?? 'menu.jpg',
                  );
                }

                final dataMenu = <String, dynamic>{
                  'nama_produk': nama,
                  'category_id': selectedCategoryId,
                  'harga': harga,
                  'gambar_url': finalImageUrl,
                };

                if (produk == null) {
                  dataMenu['is_tersedia'] = true;
                  await supabase.from('products').insert(dataMenu);
                } else {
                  await supabase
                      .from('products')
                      .update(dataMenu)
                      .eq('id', produk.id);
                }

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);

                AppCacheService.invalidateProducts();
                await _muatData(showLoading: false);
                if (!mounted) return;

                _tampilkanPesan(
                  produk == null
                      ? 'Menu berhasil ditambahkan'
                      : 'Menu berhasil diperbarui',
                );
              } catch (e) {
                if (!dialogContext.mounted) return;
                setDialogState(() {
                  isSaving = false;
                  formError = 'Gagal menyimpan menu: $e';
                });
              }
            }

            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            produk == null ? 'Menu Baru' : 'Edit Menu',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => Navigator.pop(dialogContext),
                            icon: Icon(
                              Icons.close_rounded,
                              color: Colors.grey.shade500,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: isSaving ? null : pilihGambar,
                        child: Container(
                          height: 164,
                          decoration: BoxDecoration(
                            color: _surfaceBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildPreviewGambar(
                                selectedImageBytes: selectedImageBytes,
                                existingImageUrl: produk?.gambarUrl,
                              ),
                              Positioned(
                                right: 10,
                                bottom: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.photo_camera_outlined,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Ganti Foto',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: namaCtrl,
                        enabled: !isSaving,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) {
                          if (formError != null) {
                            setDialogState(() => formError = null);
                          }
                        },
                        decoration: fieldDecoration('Nama Menu'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: selectedCategoryId,
                        isExpanded: true,
                        decoration: fieldDecoration('Kategori'),
                        items: _categories.map((category) {
                          return DropdownMenuItem<int>(
                            value: category['id'] as int,
                            child: Text(category['nama_kategori'].toString()),
                          );
                        }).toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedCategoryId = value;
                                  formError = null;
                                });
                              },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: hargaCtrl,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) {
                          if (formError != null) {
                            setDialogState(() => formError = null);
                          }
                        },
                        decoration: fieldDecoration('Harga (Rp)'),
                      ),
                      if (formError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            formError!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.red.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: isSaving ? null : simpanMenu,
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                produk == null
                                    ? 'Tambah Menu'
                                    : 'Simpan Perubahan',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      namaCtrl.dispose();
      hargaCtrl.dispose();
    }
  }

  Widget _buildPreviewGambar({
    required Uint8List? selectedImageBytes,
    required String? existingImageUrl,
  }) {
    if (selectedImageBytes != null) {
      return Image.memory(
        selectedImageBytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholderGambar(),
      );
    }
    if (existingImageUrl != null && existingImageUrl.isNotEmpty) {
      return Image.network(
        existingImageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholderGambar(),
      );
    }
    return _placeholderGambar();
  }

  Widget _placeholderGambar() {
    return Center(
      child: Icon(
        Icons.restaurant_menu_rounded,
        size: 36,
        color: _primary.withValues(alpha: 0.45),
      ),
    );
  }

  Widget _gambarProduk(Product produk) {
    final imageUrl = produk.gambarUrl;
    if (imageUrl == null || imageUrl.isEmpty) {
      return _placeholderProduk();
    }
    return Image.network(
      imageUrl,
      width: 58,
      height: 58,
      cacheWidth: 160,
      cacheHeight: 160,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _placeholderProduk(),
    );
  }

  Widget _placeholderProduk() {
    return Container(
      width: 58,
      height: 58,
      color: _surfaceBg,
      alignment: Alignment.center,
      child: Icon(
        Icons.fastfood_outlined,
        color: _primary.withValues(alpha: 0.7),
        size: 22,
      ),
    );
  }

  List<Product> get _filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    return _products.where((p) {
      if (_selectedCategoryFilter != null &&
          p.categoryId != _selectedCategoryFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.namaProduk.toLowerCase().contains(q) ||
          _namaKategori(p.categoryId).toLowerCase().contains(q);
    }).toList();
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (val) => setState(() => _searchQuery = val),
      decoration: InputDecoration(
        hintText: 'Cari menu...',
        hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: Colors.grey.shade500,
          size: 20,
        ),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
              ),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildCategoryPills() {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        children: [
          _CategoryPill(
            label: 'Semua',
            selected: _selectedCategoryFilter == null,
            onTap: () => setState(() => _selectedCategoryFilter = null),
          ),
          ..._categories.map((cat) {
            final id = cat['id'] as int;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _CategoryPill(
                label: cat['nama_kategori'].toString(),
                selected: _selectedCategoryFilter == id,
                onTap: () => setState(() => _selectedCategoryFilter = id),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredProducts;
    final availableCount = _products.where((p) => p.isTersedia).length;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = Responsive.horizontalPadding(screenWidth);
    final isWideHeader = screenWidth >= 720;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: const Text(
          'Kelola Menu',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
        backgroundColor: _surfaceBg,
        foregroundColor: AppColors.foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              onPressed: () => _muatData(showLoading: false),
              icon: const Icon(Icons.refresh_rounded, size: 22),
              tooltip: 'Muat ulang',
            ),
          ),
        ],
      ),
      floatingActionButton: screenWidth >= Responsive.tabletMin
          ? FloatingActionButton.extended(
              onPressed: _categories.isEmpty ? null : () => _tampilkanFormMenu(),
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text(
                'Tambah Menu',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : FloatingActionButton(
              onPressed: _categories.isEmpty ? null : () => _tampilkanFormMenu(),
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              tooltip: 'Tambah Menu',
              child: const Icon(Icons.add_rounded, size: 26),
            ),
      body: SafeArea(
        top: false,
        child: ResponsiveContent(
          maxWidth: 1280,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  4,
                  horizontalPad,
                  12,
                ),
                child: isWideHeader && _categories.isNotEmpty
                    ? Row(
                        children: [
                          SizedBox(width: 300, child: _buildSearchField()),
                          const SizedBox(width: 14),
                          Expanded(child: _buildCategoryPills()),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSearchField(),
                          if (_categories.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _buildCategoryPills(),
                          ],
                        ],
                      ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: _primary),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final columns = width >= 1120
                              ? 3
                              : (width >= 660 ? 2 : 1);
                          final bottomPad =
                              96.0 + MediaQuery.paddingOf(context).bottom;

                          return RefreshIndicator(
                            color: _primary,
                            onRefresh: () => _muatData(showLoading: false),
                            child: columns == 1
                                ? ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPad,
                                      2,
                                      horizontalPad,
                                      bottomPad,
                                    ),
                                    itemCount:
                                        items.isEmpty ? 2 : items.length + 1,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (context, index) {
                                      if (index == 0) {
                                        return _CompactStatsBar(
                                          total: _products.length,
                                          available: availableCount,
                                        );
                                      }
                                      if (items.isEmpty) {
                                        return _buildEmptyState();
                                      }
                                      final produk = items[index - 1];
                                      return _CleanMenuTile(
                                        produk: produk,
                                        categoryName: _namaKategori(
                                          produk.categoryId,
                                        ),
                                        formattedPrice: _formatRupiah(
                                          produk.harga,
                                        ),
                                        isBusy: _busyProductIds.contains(
                                          produk.id,
                                        ),
                                        thumbnail: _gambarProduk(produk),
                                        onToggle: (v) =>
                                            _toggleTersedia(produk, v),
                                        onEdit: () =>
                                            _tampilkanFormMenu(produk: produk),
                                        onDelete: () => _hapusMenu(produk),
                                      );
                                    },
                                  )
                                : CustomScrollView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    slivers: [
                                      SliverPadding(
                                        padding: EdgeInsets.fromLTRB(
                                          horizontalPad,
                                          2,
                                          horizontalPad,
                                          10,
                                        ),
                                        sliver: SliverToBoxAdapter(
                                          child: _CompactStatsBar(
                                            total: _products.length,
                                            available: availableCount,
                                          ),
                                        ),
                                      ),
                                      if (items.isEmpty)
                                        SliverToBoxAdapter(
                                          child: _buildEmptyState(),
                                        )
                                      else
                                        SliverPadding(
                                          padding: EdgeInsets.fromLTRB(
                                            horizontalPad,
                                            0,
                                            horizontalPad,
                                            bottomPad,
                                          ),
                                          sliver: SliverGrid(
                                            gridDelegate:
                                                SliverGridDelegateWithFixedCrossAxisCount(
                                                  crossAxisCount: columns,
                                                  mainAxisExtent:
                                                      86.0 +
                                                      (MediaQuery.textScalerOf(
                                                                context,
                                                              )
                                                              .scale(1.0)
                                                              .clamp(1.0, 1.5) -
                                                          1.0) *
                                                          36.0,
                                                  crossAxisSpacing: 12,
                                                  mainAxisSpacing: 12,
                                                ),
                                            delegate:
                                                SliverChildBuilderDelegate(
                                                  (context, index) {
                                                    final produk = items[index];
                                                    return _CleanMenuTile(
                                                      produk: produk,
                                                      categoryName:
                                                          _namaKategori(
                                                            produk.categoryId,
                                                          ),
                                                      formattedPrice:
                                                          _formatRupiah(
                                                            produk.harga,
                                                          ),
                                                      isBusy: _busyProductIds
                                                          .contains(produk.id),
                                                      thumbnail: _gambarProduk(
                                                        produk,
                                                      ),
                                                      onToggle: (v) =>
                                                          _toggleTersedia(
                                                            produk,
                                                            v,
                                                          ),
                                                      onEdit: () =>
                                                          _tampilkanFormMenu(
                                                            produk: produk,
                                                          ),
                                                      onDelete: () =>
                                                          _hapusMenu(produk),
                                                    );
                                                  },
                                                  childCount: items.length,
                                                ),
                                          ),
                                        ),
                                    ],
                                  ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 72),
      child: Column(
        children: [
          Icon(
            Icons.restaurant_menu_outlined,
            size: 44,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 10),
          Text(
            _searchQuery.isEmpty
                ? 'Belum ada menu.'
                : 'Tidak ada hasil untuk "$_searchQuery".',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _ManageMenuScreenAdminState._primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? _ManageMenuScreenAdminState._primary
                : _ManageMenuScreenAdminState._border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }
}

class _CompactStatsBar extends StatelessWidget {
  const _CompactStatsBar({required this.total, required this.available});

  final int total;
  final int available;

  @override
  Widget build(BuildContext context) {
    final habis = (total - available).clamp(0, total);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          _StatText(label: 'Total', value: '$total'),
          const SizedBox(width: 18),
          _StatText(
            label: 'Tersedia',
            value: '$available',
            valueColor: Colors.green.shade700,
          ),
          const SizedBox(width: 18),
          _StatText(
            label: 'Habis',
            value: '$habis',
            valueColor: habis > 0 ? Colors.grey.shade700 : Colors.grey.shade400,
          ),
        ],
      ),
    );
  }
}

class _StatText extends StatelessWidget {
  const _StatText({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: valueColor ?? Colors.black87,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _CleanMenuTile extends StatelessWidget {
  const _CleanMenuTile({
    required this.produk,
    required this.categoryName,
    required this.formattedPrice,
    required this.isBusy,
    required this.thumbnail,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final Product produk;
  final String categoryName;
  final String formattedPrice;
  final bool isBusy;
  final Widget thumbnail;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: isBusy ? null : onEdit,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _ManageMenuScreenAdminState._border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Opacity(
                  opacity: produk.isTersedia ? 1 : 0.5,
                  child: thumbnail,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: produk.isTersedia
                                ? Colors.green.shade600
                                : Colors.grey.shade400,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            produk.namaProduk,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: produk.isTersedia
                                  ? Colors.black87
                                  : Colors.grey.shade500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$formattedPrice · $categoryName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else ...[
                Transform.scale(
                  scale: 0.86,
                  child: Switch(
                    value: produk.isTersedia,
                    activeTrackColor: _ManageMenuScreenAdminState._primary,
                    onChanged: onToggle,
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: Colors.grey.shade500,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Hapus',
                        style: TextStyle(color: Colors.red.shade600),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
