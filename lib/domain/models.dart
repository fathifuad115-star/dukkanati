import '../core/money.dart';

num _num(Object? v) => v is num ? v : (v == null ? 0 : num.parse(v.toString()));
String? _str(Object? v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime _date(Object? v) => v == null
    ? DateTime.fromMillisecondsSinceEpoch(0)
    : DateTime.parse(v.toString()).toLocal();

final class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone,
    required this.openingBalance,
    this.tokenHash,
    this.shareToken,
    required this.archived,
    required this.createdAt,
  });

  factory Customer.fromRow(Map<String, dynamic> r) => Customer(
        id: r['id'] as String,
        name: (r['name'] ?? '') as String,
        phone: _str(r['phone']),
        openingBalance: Money.fromDecimal(_num(r['opening_balance'])),
        tokenHash: _str(r['token_hash']),
        shareToken: _str(r['share_token']),
        archived: r['deleted'] == true,
        createdAt: _date(r['created_at']),
      );

  final String id;
  final String name;
  final String? phone;
  final Money openingBalance;
  final String? tokenHash;
  final String? shareToken;
  final bool archived;
  final DateTime createdAt;
}

final class LedgerTx {
  LedgerTx({
    required this.id,
    required this.customerId,
    required this.isPayment,
    required this.amount,
    this.description,
    required this.occurredAt,
    required this.voided,
    this.voidReason,
  });

  factory LedgerTx.fromRow(Map<String, dynamic> r) => LedgerTx(
        id: r['id'] as String,
        customerId: r['customer_id'] as String,
        isPayment: r['type'] == 'payment',
        amount: Money.fromDecimal(_num(r['amount'])),
        description: _str(r['description']),
        occurredAt: _date(r['occurred_at']),
        voided: r['voided'] == true,
        voidReason: _str(r['void_reason']),
      );

  final String id;
  final String customerId;
  final bool isPayment;
  final Money amount;
  final String? description;
  final DateTime occurredAt;
  final bool voided;
  final String? voidReason;
}

final class Product {
  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    this.imageUrl,
    required this.qty,
    required this.reorderLevel,
    required this.cost,
    required this.price,
    required this.active,
  });

  factory Product.fromRow(Map<String, dynamic> r) => Product(
        id: r['id'] as String,
        name: (r['name'] ?? '') as String,
        category: (r['category'] ?? 'General') as String,
        unit: (r['unit'] ?? 'pcs') as String,
        imageUrl: _str(r['image_url']),
        qty: _num(r['qty_on_hand']),
        reorderLevel: _num(r['reorder_level']),
        cost: Money.fromDecimal(_num(r['cost_price'])),
        price: Money.fromDecimal(_num(r['sale_price'])),
        active: r['active'] != false,
      );

  final String id;
  final String name;
  final String category;
  final String unit;
  final String? imageUrl;
  final num qty;
  final num reorderLevel;
  final Money cost;
  final Money price;
  final bool active;

  /// Profit margin on price (0..1), or null when the price is zero.
  double? get margin => price.cents == 0 ? null : (price - cost).cents / price.cents;
  bool get lowStock => active && qty <= reorderLevel;
  Money get stockValue => cost.timesQuantity(qty);
}

final class Movement {
  Movement({
    required this.id,
    required this.productId,
    required this.type,
    required this.quantity,
    required this.unitCost,
    this.note,
    this.sourceTxId,
    required this.occurredAt,
  });

  factory Movement.fromRow(Map<String, dynamic> r) => Movement(
        id: r['id'] as String,
        productId: r['product_id'] as String,
        type: (r['movement_type'] ?? '') as String,
        quantity: _num(r['quantity']),
        unitCost: Money.fromDecimal(_num(r['unit_cost'])),
        note: _str(r['note']),
        sourceTxId: _str(r['source_transaction_id']),
        occurredAt: _date(r['occurred_at']),
      );

  final String id;
  final String productId;
  final String type; // purchase | sale | adjustment
  final num quantity;
  final Money unitCost;
  final String? note;
  final String? sourceTxId;
  final DateTime occurredAt;
}

final class SaleItem {
  SaleItem({
    required this.id,
    required this.transactionId,
    this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
  });

  factory SaleItem.fromRow(Map<String, dynamic> r) => SaleItem(
        id: (r['id'] ?? '') as String,
        transactionId: r['transaction_id'] as String,
        productId: _str(r['product_id']),
        productName: (r['product_name'] ?? '') as String,
        quantity: _num(r['quantity']),
        unitPrice: Money.fromDecimal(_num(r['unit_price'])),
        unitCost: Money.fromDecimal(_num(r['unit_cost'])),
      );

  final String id;
  final String transactionId;
  final String? productId;
  final String productName;
  final num quantity;
  final Money unitPrice;
  final Money unitCost;

  Money get lineTotal => unitPrice.timesQuantity(quantity);
  Money get lineCost => unitCost.timesQuantity(quantity);
}

final class Expense {
  Expense({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.incurredAt,
  });

  factory Expense.fromRow(Map<String, dynamic> r) => Expense(
        id: r['id'] as String,
        title: (r['title'] ?? '') as String,
        category: (r['category'] ?? 'General') as String,
        amount: Money.fromDecimal(_num(r['amount'])),
        incurredAt: _date(r['incurred_at']),
      );

  final String id;
  final String title;
  final String category;
  final Money amount;
  final DateTime incurredAt;
}

final class IncomingTransfer {
  IncomingTransfer({
    required this.id,
    required this.senderName,
    this.senderPhone,
    required this.amount,
    this.note,
    required this.occurredAt,
    required this.voided,
    this.voidReason,
  });

  factory IncomingTransfer.fromRow(Map<String, dynamic> r) => IncomingTransfer(
        id: r['id'] as String,
        senderName: (r['sender_name'] ?? '') as String,
        senderPhone: _str(r['sender_phone']),
        amount: Money.fromDecimal(_num(r['amount'])),
        note: _str(r['note']),
        occurredAt: _date(r['occurred_at']),
        voided: r['voided'] == true,
        voidReason: _str(r['void_reason']),
      );

  final String id;
  final String senderName;
  final String? senderPhone;
  final Money amount;
  final String? note;
  final DateTime occurredAt;
  final bool voided;
  final String? voidReason;
}

typedef RawTables = Map<String, List<Map<String, dynamic>>>;

const kTables = <String>[
  'customers',
  'transactions',
  'products',
  'inventory_movements',
  'sale_items',
  'expenses',
  'transfers',
  'store_settings',
];

/// Immutable view of everything pulled from Supabase (or the offline cache).
final class Snapshot {
  Snapshot({
    required this.customers,
    required this.transactions,
    required this.products,
    required this.movements,
    required this.saleItems,
    required this.expenses,
    required this.transfers,
    required this.storeName,
    this.syncedAt,
  });

  factory Snapshot.fromRaw(RawTables raw, {DateTime? syncedAt}) {
    List<Map<String, dynamic>> rows(String t) => raw[t] ?? const [];
    final settings = rows('store_settings');
    return Snapshot(
      customers: rows('customers').map(Customer.fromRow).toList(),
      transactions: rows('transactions').map(LedgerTx.fromRow).toList(),
      products: rows('products').map(Product.fromRow).toList(),
      movements: rows('inventory_movements').map(Movement.fromRow).toList(),
      saleItems: rows('sale_items').map(SaleItem.fromRow).toList(),
      expenses: rows('expenses').map(Expense.fromRow).toList(),
      transfers: rows('transfers').map(IncomingTransfer.fromRow).toList(),
      storeName: settings.isEmpty
          ? 'دُكّانتي'
          : ((settings.first['store_name'] ?? 'دُكّانتي') as String),
      syncedAt: syncedAt,
    );
  }

  static Snapshot empty() => Snapshot.fromRaw({});

  final List<Customer> customers;
  final List<LedgerTx> transactions;
  final List<Product> products;
  final List<Movement> movements;
  final List<SaleItem> saleItems;
  final List<Expense> expenses;
  final List<IncomingTransfer> transfers;
  final String storeName;
  final DateTime? syncedAt;

  late final Map<String, List<LedgerTx>> txByCustomer = () {
    final map = <String, List<LedgerTx>>{};
    for (final t in transactions) {
      (map[t.customerId] ??= []).add(t);
    }
    return map;
  }();

  late final Map<String, List<SaleItem>> itemsByTx = () {
    final map = <String, List<SaleItem>>{};
    for (final i in saleItems) {
      (map[i.transactionId] ??= []).add(i);
    }
    return map;
  }();

  late final Map<String, LedgerTx> txById = {for (final t in transactions) t.id: t};
  late final Map<String, Product> productById = {for (final p in products) p.id: p};
  late final Map<String, Customer> customerById = {for (final c in customers) c.id: c};
}
