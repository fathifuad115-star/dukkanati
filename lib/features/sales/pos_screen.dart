import 'package:flutter/material.dart';

import '../../app.dart';
import '../../application/app_controller.dart';
import '../../core/format.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/models.dart';
import '../products/products_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final List<CartLine> _cart = [];
  String? _customerId;
  String _query = '';
  bool _submitting = false;

  Money get _total => _cart.fold(
    const Money.zero(),
    (a, l) => a + l.product.price.timesQuantity(l.quantity),
  );

  void _add(Product p) {
    final existing = _cart.where((l) => l.product.id == p.id).toList();
    final next = (existing.isEmpty ? 0 : existing.first.quantity) + 1;
    if (next > p.qty) {
      snack(
        context,
        'الكمية المتاحة من ${p.name}: ${formatQty(p.qty)}',
        error: true,
      );
      return;
    }
    setState(() {
      if (existing.isEmpty) {
        _cart.add(CartLine(p, 1));
      } else {
        existing.first.quantity = next;
      }
    });
  }

  Future<void> _pickCustomer() async {
    final s = AppScope.of(context).snapshot;
    final balances = allBalances(s);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        var q = '';
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final list = s.customers
                .where(
                  (c) =>
                      !c.archived &&
                      (q.isEmpty ||
                          c.name.toLowerCase().contains(q) ||
                          (c.phone ?? '').contains(q)),
                )
                .toList();
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.75,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Gap.m),
                    child: TextField(
                      autofocus: true,
                      decoration: fieldDecoration(ctx, 'ابحث عن زبون'),
                      onChanged: (v) =>
                          setSheet(() => q = v.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final c in list)
                          ListTile(
                            title: Text(c.name),
                            subtitle: Text(c.phone ?? ''),
                            trailing: MoneyText(
                              balances[c.id]!,
                              debtIsBad: true,
                            ),
                            onTap: () => Navigator.pop(ctx, c.id),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (chosen != null) setState(() => _customerId = chosen);
  }

  Future<void> _checkout() async {
    final c = AppScope.of(context);
    final customer = _customerId == null
        ? null
        : c.snapshot.customerById[_customerId!];
    if (customer == null) {
      snack(context, 'اختر الزبون أولًا.', error: true);
      return;
    }
    final form = GlobalKey<FormState>();
    final pay = TextEditingController();
    final note = TextEditingController();
    final submitted = await showAppSheet<bool>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void change(CartLine l, num q) {
            if (q <= 0) {
              _cart.remove(l);
            } else if (q > l.product.qty) {
              snack(
                ctx,
                'الكمية المتاحة: ${formatQty(l.product.qty)}',
                error: true,
              );
              return;
            } else {
              l.quantity = q;
            }
            setSheet(() {});
            setState(() {});
          }

          final liveTotal = _total;
          return Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تأكيد البيع إلى ${customer.name}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                for (final l in List<CartLine>.of(_cart))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.product.name),
                    subtitle: Text(
                      '${formatMoney(l.product.price)} × ${formatQty(l.quantity)} = ${formatMoney(l.product.price.timesQuantity(l.quantity))}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => change(l, l.quantity - 1),
                        ),
                        Text(formatQty(l.quantity)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => change(l, l.quantity + 1),
                        ),
                      ],
                    ),
                  ),
                if (_cart.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(Gap.m),
                    child: Text('السلة فارغة'),
                  ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الإجمالي'),
                    MoneyText(
                      liveTotal,
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ],
                ),
                const SizedBox(height: Gap.s),
                TextFormField(
                  controller: pay,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: fieldDecoration(
                    ctx,
                    'دفعة منفصلة بعد البيع (اختياري)',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final m = Money.tryParse(v);
                    if (m == null || m.isNegative) return 'أدخل رقمًا صحيحًا';
                    if (m > liveTotal) return 'أكبر من إجمالي البيع';
                    return null;
                  },
                ),
                const SizedBox(height: Gap.s),
                TextFormField(
                  controller: note,
                  decoration: fieldDecoration(ctx, 'ملاحظة (اختياري)'),
                ),
                const BlockedNote(
                  'تنبيه: البيع والدفعة عمليتان منفصلتان وليستا عملية ذرية واحدة. قد يُحفظ البيع وتفشل الدفعة (أو تتأخر عند انقطاع الاتصال). البديل الآمن: اترك خانة الدفعة فارغة، أكّد البيع، ثم سجّل الدفعة من صفحة الزبون. إن فشلت الدفعة فلا تُعد إدخال البيع؛ راجع مركز المزامنة. الخصومات والبيع النقدي وطرق الدفع غير مدعومة حاليًا.',
                ),
                const SizedBox(height: Gap.s),
                SubmitButton(
                  label: 'تأكيد البيع',
                  busy: _submitting,
                  onPressed: () async {
                    if (_cart.isEmpty || !form.currentState!.validate()) return;
                    setState(() => _submitting = true);
                    final payNow = pay.text.trim().isEmpty
                        ? null
                        : Money.tryParse(pay.text);
                    final ok = await runAction(
                      ctx,
                      () => c.sell(
                        customer,
                        _cart
                            .map((l) => CartLine(l.product, l.quantity))
                            .toList(),
                        note: note.text,
                        payNow: payNow,
                        when: DateTime.now(),
                      ),
                    );
                    if (mounted) setState(() => _submitting = false);
                    if (ctx.mounted) {
                      if (ok) Navigator.pop(ctx, true);
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
    pay.dispose();
    note.dispose();
    if (submitted == true && mounted) setState(_cart.clear);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    final q = _query.trim().toLowerCase();
    final products =
        s.products
            .where(
              (p) =>
                  p.active &&
                  p.qty > 0 &&
                  (q.isEmpty || p.name.toLowerCase().contains(q)),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    final customer = _customerId == null ? null : s.customerById[_customerId!];

    return Scaffold(
      appBar: AppBar(title: const Text('البيع')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.m),
            child: Column(
              children: [
                AppCard(
                  onTap: _pickCustomer,
                  child: Row(
                    children: [
                      const Icon(Icons.person_outline),
                      const SizedBox(width: Gap.s),
                      Expanded(
                        child: Text(customer?.name ?? 'اختر الزبون (مطلوب)'),
                      ),
                      const Icon(Icons.expand_more),
                    ],
                  ),
                ),
                TextField(
                  decoration: fieldDecoration(
                    context,
                    'ابحث عن منتج',
                  ).copyWith(prefixIcon: const Icon(Icons.search)),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'مسح الباركود غير متاح: لا يوجد حقل باركود في قاعدة البيانات الحالية.',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: products.isEmpty
                ? const EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'لا توجد منتجات متاحة للبيع',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(Gap.m),
                    itemCount: products.length,
                    itemBuilder: (_, i) {
                      final p = products[i];
                      final inCart = _cart
                          .where((l) => l.product.id == p.id)
                          .fold<num>(0, (a, l) => a + l.quantity);
                      return AppCard(
                        onTap: () => _add(p),
                        child: Row(
                          children: [
                            productImage(p, 44),
                            const SizedBox(width: Gap.m),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name),
                                  Text(
                                    'متوفر ${formatQty(p.qty)} ${p.unit}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            MoneyText(p.price),
                            if (inCart > 0)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: Gap.s,
                                ),
                                child: CircleAvatar(
                                  radius: 12,
                                  child: Text(
                                    formatQty(inCart),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (_cart.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(Gap.m),
                child: FilledButton.icon(
                  onPressed: _checkout,
                  icon: const Icon(Icons.shopping_cart_checkout),
                  label: Text(
                    'السلة (${_cart.length}) — ${formatMoney(_total)}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
