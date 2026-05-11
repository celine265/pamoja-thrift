class CartItem {
  final String productId;
  final String name;
  final double price;
  final double costPrice;
  final String imageUrl;
  final String selectedSize;
  final String? sellerId;
  int quantity;

  CartItem({
    required this.productId,
    required this.name,
    required this.price,
    this.costPrice = 0,
    required this.imageUrl,
    required this.selectedSize,
    this.sellerId,
    this.quantity = 1,
  });

  double get total => price * quantity;

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'name': name,
      'price': price,
      'costPrice': costPrice,
      'imageUrl': imageUrl,
      'selectedSize': selectedSize,
      'sellerId': sellerId,
      'quantity': quantity,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      productId: json['productId'],
      name: json['name'],
      price: (json['price'] ?? 0).toDouble(),
      costPrice: (json['costPrice'] ?? 0).toDouble(),
      imageUrl: json['imageUrl'] ?? '',
      selectedSize: json['selectedSize'],
      sellerId: json['sellerId'],
      quantity: json['quantity'] ?? 1,
    );
  }
}
