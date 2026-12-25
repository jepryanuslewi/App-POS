class Product {
  final int id;
  final int? categoryId;
  final String namaProduk;
  final int harga;
  final String? gambarUrl;
  final bool isTersedia;

  Product({
    required this.id,
    this.categoryId,
    required this.namaProduk,
    required this.harga,
    this.gambarUrl,
    this.isTersedia = true,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: (json['id'] as num).toInt(),
      categoryId: (json['category_id'] as num?)?.toInt(),
      namaProduk: (json['nama_produk'] as String?) ?? '',
      harga: (json['harga'] as num).toInt(),
      gambarUrl: json['gambar_url'] as String?,
      isTersedia: (json['is_tersedia'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category_id': categoryId,
      'nama_produk': namaProduk,
      'harga': harga,
      'gambar_url': gambarUrl,
      'is_tersedia': isTersedia,
    };
  }
}

class CartItem {
  final Product product;
  int quantity;
  String catatan;

  CartItem({
    required this.product,
    this.quantity = 1,
    this.catatan = '',
  });

  int get subtotal => product.harga * quantity;

  Map<String, dynamic> toRpcItem() {
    final trimmed = catatan.trim();
    return {
      'product_id': product.id,
      'jumlah': quantity,
      'catatan': trimmed.isEmpty ? null : trimmed,
    };
  }
}