import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/models.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _query = '';
  String? _category;
  bool _grid = false;
  bool _archived = false;
  Timer? _searchTimer;
  Snapshot? _listSnapshot;
  List<String> _categories = const [];
  String? _listQuery;
  String? _listCategory;
  bool? _listArchived;
  List<Product> _filteredProducts = const [];

  void _search(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    if (!identical(_listSnapshot, s)) {
      _listSnapshot = s;
      _categories = {for (final p in s.products) p.category}.toList()..sort();
      _listQuery = null;
    }
    final categories = _categories;
    final q = _query.trim().toLowerCase();
    if (!identical(_listSnapshot, s) ||
        _listQuery != q ||
        _listCategory != _category ||
        _listArchived != _archived) {
      _listQuery = q;
      _listCategory = _category;
      _listArchived = _archived;
      _filteredProducts = s.products.where((p) {
        if (p.active == _archived) return false;
        if (_category != null && p.category != _category) return false;
        return q.isEmpty || p.name.toLowerCase().contains(q);
      }).toList()..sort((a, b) => a.name.compareTo(b.name));
    }
    final list = _filteredProducts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المنتجات'),
        actions: [
          IconButton(
            onPressed: () => setState(() => _grid = !_grid),
            icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
            tooltip: 'تبديل العرض',
          ),
          IconButton(
            onPressed: () => setState(() => _archived = !_archived),
            icon: Icon(_archived ? Icons.inventory_2 : Icons.archive_outlined),
            tooltip: _archived ? 'عرض النشطة' : 'عرض المؤرشفة',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showProductForm(context),
        icon: const Icon(Icons.add),
        label: const Text('منتج جديد'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
            child: TextField(
              decoration: fieldDecoration(
                context,
                'بحث بالاسم',
              ).copyWith(prefixIcon: const Icon(Icons.search)),
              onChanged: _search,
            ),
          ),
          if (categories.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.m),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: Gap.s),
                    child: ChoiceChip(
                      label: const Text('الكل'),
                      selected: _category == null,
                      onSelected: (_) => setState(() => _category = null),
                    ),
                  ),
                  for (final cat in categories)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: Gap.s),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: _category == cat,
                        onSelected: (_) => setState(() => _category = cat),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: c.sync,
              child: list.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(
                          height: 300,
                          child: EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'لا توجد منتجات',
                          ),
                        ),
                      ],
                    )
                  : _grid
                  ? GridView.builder(
                      padding: const EdgeInsets.all(Gap.m),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.85,
                            crossAxisSpacing: Gap.s,
                            mainAxisSpacing: Gap.s,
                          ),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _ProductGridCard(p: list[i]),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(Gap.m),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _ProductRow(p: list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget productImage(Product p, double size) {
  final placeholder = Container(
    width: size,
    height: size,
    color: Colors.black12,
    child: const Icon(Icons.inventory_2_outlined),
  );
  if (p.imageUrl == null)
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: placeholder,
    );
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Image.network(
      p.imageUrl!,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    ),
  );
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.p});
  final Product p;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => showProductDetails(context, p.id),
    child: Row(
      children: [
        productImage(p, 52),
        const SizedBox(width: Gap.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name, style: Theme.of(context).textTheme.titleMedium),
              Text(
                '${p.category} • ${formatQty(p.qty)} ${p.unit}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            MoneyText(p.price),
            if (p.lowStock)
              Text(
                'منخفض',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _ProductGridCard extends StatelessWidget {
  const _ProductGridCard({required this.p});
  final Product p;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => showProductDetails(context, p.id),
    padding: const EdgeInsets.all(Gap.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: productImage(p, 120),
            ),
          ),
        ),
        const SizedBox(height: Gap.xs),
        Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            MoneyText(p.price),
            Text(
              '${formatQty(p.qty)}',
              style: TextStyle(
                color: p.lowStock ? Theme.of(context).colorScheme.error : null,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> showProductDetails(BuildContext context, String productId) {
  final c = AppScope.of(context);
  return showAppSheet<void>(context, (ctx) {
    final p = c.snapshot.productById[productId];
    if (p == null)
      return const SizedBox(
        height: 120,
        child: Center(child: Text('المنتج غير موجود')),
      );
    final moves =
        c.snapshot.movements.where((m) => m.productId == productId).toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final margin = p.margin;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            productImage(p, 64),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: Theme.of(ctx).textTheme.titleLarge),
                  Text(p.category),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.s),
        Wrap(
          spacing: Gap.m,
          runSpacing: Gap.xs,
          children: [
            Text('السعر: ${formatMoney(p.price)}'),
            Text('التكلفة: ${formatMoney(p.cost)}'),
            Text(
              'الهامش: ${margin == null ? '—' : '${(margin * 100).toStringAsFixed(1)}%'}',
            ),
            Text('الكمية: ${formatQty(p.qty)} ${p.unit}'),
            Text('حد التنبيه: ${formatQty(p.reorderLevel)}'),
            Text('قيمة المخزون: ${formatMoney(p.stockValue)}'),
          ],
        ),
        const SizedBox(height: Gap.s),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  showPurchaseSheet(context, p);
                },
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('شراء/إضافة مخزون'),
              ),
            ),
            const SizedBox(width: Gap.s),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                showProductForm(context, existing: p);
              },
              child: const Text('تعديل'),
            ),
          ],
        ),
        TextButton(
          onPressed: () async {
            final ok = await confirm(
              ctx,
              p.active ? 'أرشفة المنتج؟' : 'استعادة المنتج؟',
              p.active
                  ? 'تبقى سجلات المبيعات والمخزون محفوظة.'
                  : 'سيعود المنتج للقوائم.',
            );
            if (!ok || !ctx.mounted) return;
            Navigator.pop(ctx);
            if (context.mounted)
              await runAction(context, () => c.setProductActive(p, !p.active));
          },
          child: Text(p.active ? 'أرشفة' : 'استعادة'),
        ),
        const Divider(),
        Text('سجل المخزون', style: Theme.of(ctx).textTheme.titleMedium),
        if (moves.isEmpty)
          const Padding(
            padding: EdgeInsets.all(Gap.m),
            child: Text('لا توجد حركات'),
          ),
        for (final m in moves.take(30))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(movementLabel(m)),
            subtitle: Text(
              '${formatDateTime(m.occurredAt)}${m.note == null ? '' : ' • ${m.note}'}',
            ),
            trailing: Text(
              '${m.type == 'sale' ? '−' : '+'}${formatQty(m.quantity)}',
              textDirection: TextDirection.ltr,
            ),
          ),
      ],
    );
  });
}

String movementLabel(Movement m) => switch (m.type) {
  'purchase' => 'شراء',
  'sale' => 'بيع',
  _ => 'تسوية/إرجاع',
};

Future<void> showProductForm(BuildContext context, {Product? existing}) {
  final c = AppScope.of(context);
  final form = GlobalKey<FormState>();
  final name = TextEditingController(text: existing?.name);
  final category = TextEditingController(text: existing?.category ?? 'General');
  final unit = TextEditingController(text: existing?.unit ?? 'pcs');
  final reorder = TextEditingController(
    text: existing == null ? '0' : formatQty(existing.reorderLevel),
  );
  final cost = TextEditingController(
    text: existing == null ? '0' : existing.cost.decimal.toString(),
  );
  final price = TextEditingController(
    text: existing == null ? '' : existing.price.decimal.toString(),
  );
  var busy = false;
  String? newImageUrl;
  return showAppSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        return Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'منتج جديد' : 'تعديل المنتج',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: Gap.m),
              TextFormField(
                controller: name,
                decoration: fieldDecoration(ctx, 'اسم المنتج'),
                validator: requiredValidator,
              ),
              const SizedBox(height: Gap.s),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: category,
                      decoration: fieldDecoration(ctx, 'الفئة'),
                    ),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: TextFormField(
                      controller: unit,
                      decoration: fieldDecoration(ctx, 'الوحدة'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: cost,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(ctx, 'سعر الشراء'),
                      validator: nonNegativeMoneyValidator,
                    ),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: TextFormField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(ctx, 'سعر البيع'),
                      validator: nonNegativeMoneyValidator,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: reorder,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: fieldDecoration(ctx, 'حد التنبيه للمخزون المنخفض'),
                validator: (v) {
                  final n = parseNumber(v ?? '');
                  return (n == null || n < 0) ? 'أدخل رقمًا صحيحًا' : null;
                },
              ),
              if (existing != null)
                TextButton.icon(
                  onPressed: () async {
                    try {
                      final x = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 1024,
                        imageQuality: 80,
                      );
                      if (x == null) return;
                      final url = await c.uploadProductImage(
                        File(x.path),
                        existing.id,
                      );
                      setSheet(() => newImageUrl = url);
                    } catch (_) {
                      if (ctx.mounted)
                        snack(
                          ctx,
                          'تعذّر رفع الصورة (تحتاج اتصالًا بالإنترنت).',
                          error: true,
                        );
                    }
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    newImageUrl == null
                        ? 'تغيير الصورة (يتطلب إنترنت)'
                        : 'تم رفع الصورة',
                  ),
                )
              else
                const Text(
                  'يمكن إضافة الصورة بعد حفظ المنتج.',
                  style: TextStyle(fontSize: 12),
                ),
              const Text(
                'الكمية تُضاف فقط عبر «شراء/إضافة مخزون» لتبقى الحركات متتبَّعة.',
                style: TextStyle(fontSize: 12),
              ),
              const BlockedNote(
                'حقلا SKU والباركود غير موجودين في قاعدة البيانات الحالية (ومعه مسح الباركود).',
              ),
              const SizedBox(height: Gap.s),
              SubmitButton(
                label: 'حفظ',
                busy: busy,
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  setSheet(() => busy = true);
                  final ok = await runAction(
                    ctx,
                    () => c.saveProduct(
                      existing: existing,
                      name: name.text,
                      category: category.text,
                      unit: unit.text,
                      reorderLevel: parseNumber(reorder.text)!,
                      cost: Money.tryParse(cost.text)!,
                      price: Money.tryParse(price.text)!,
                      imageUrl: newImageUrl,
                    ),
                  );
                  if (ctx.mounted) {
                    if (ok) {
                      Navigator.pop(ctx);
                    } else {
                      setSheet(() => busy = false);
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> showPurchaseSheet(BuildContext context, Product p) {
  final c = AppScope.of(context);
  final form = GlobalKey<FormState>();
  final qty = TextEditingController();
  final cost = TextEditingController(text: p.cost.decimal.toString());
  final note = TextEditingController();
  var busy = false;
  return showAppSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        return Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'شراء مخزون: ${p.name}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              Text(
                'الكمية الحالية ${formatQty(p.qty)} ${p.unit} • متوسط التكلفة ${formatMoney(p.cost)}',
              ),
              const SizedBox(height: Gap.m),
              TextFormField(
                controller: qty,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: fieldDecoration(ctx, 'الكمية المشتراة'),
                validator: positiveNumberValidator,
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: cost,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: fieldDecoration(ctx, 'تكلفة الوحدة'),
                validator: nonNegativeMoneyValidator,
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: note,
                decoration: fieldDecoration(ctx, 'ملاحظة / المورد (اختياري)'),
              ),
              const BlockedNote(
                'فواتير الموردين وأرصدتهم والمبلغ المدفوع/المتبقي غير مدعومة في قاعدة البيانات الحالية.',
              ),
              const SizedBox(height: Gap.s),
              SubmitButton(
                label: 'حفظ الشراء',
                busy: busy,
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  setSheet(() => busy = true);
                  final ok = await runAction(
                    ctx,
                    () => c.purchaseStock(
                      p,
                      parseNumber(qty.text)!,
                      Money.tryParse(cost.text)!,
                      note.text,
                      DateTime.now(),
                    ),
                  );
                  if (ctx.mounted) {
                    if (ok) {
                      Navigator.pop(ctx);
                    } else {
                      setSheet(() => busy = false);
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}
