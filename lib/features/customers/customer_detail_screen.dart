import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/launch.dart';
import '../../core/money.dart';
import '../../core/pdf_actions.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/message_templates.dart';
import '../../domain/models.dart';
import '../../domain/statement.dart';
import '../../pdf/pdf_builder.dart';
import 'customers_screen.dart';

class CustomerDetailScreen extends StatelessWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    final customer = s.customerById[customerId];
    if (customer == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.person_off_outlined,
          title: 'الزبون غير موجود',
        ),
      );
    }
    final txs = (s.txByCustomer[customerId] ?? const <LedgerTx>[]).toList()
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final balance = customerBalance(customer, txs);
    var debts = const Money.zero();
    var pays = const Money.zero();
    for (final t in txs.where((t) => !t.voided)) {
      if (t.isPayment) {
        pays += t.amount;
      } else {
        debts += t.amount;
      }
    }
    final link = customer.shareToken == null
        ? null
        : statementUrl(customer.shareToken!);

    return Scaffold(
      appBar: AppBar(
        title: Text(customer.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit')
                await showCustomerForm(context, existing: customer);
              if (v == 'archive') {
                final ok = await confirm(
                  context,
                  customer.archived ? 'استعادة الزبون؟' : 'أرشفة الزبون؟',
                  customer.archived
                      ? 'سيظهر الزبون في القوائم من جديد.'
                      : 'تبقى كل حركاته محفوظة، لكن لن يظهر في القوائم ولا يمكن البيع له.',
                );
                if (ok && context.mounted)
                  await runAction(
                    context,
                    () => c.setCustomerArchived(customer, !customer.archived),
                  );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل')),
              PopupMenuItem(
                value: 'archive',
                child: Text(customer.archived ? 'استعادة' : 'أرشفة'),
              ),
            ],
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(Gap.m),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الرصيد المستحق',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      MoneyText(
                        balance,
                        debtIsBad: true,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _Mini('مجموع المشتريات/الديون', formatMoney(debts)),
                          _Mini('مجموع الدفعات', formatMoney(pays)),
                          _Mini(
                            'افتتاحي',
                            formatMoney(customer.openingBalance),
                          ),
                        ],
                      ),
                      if (customer.phone != null)
                        Padding(
                          padding: const EdgeInsets.only(top: Gap.s),
                          child: Text(
                            'الهاتف: ${customer.phone}',
                            textDirection: TextDirection.ltr,
                          ),
                        ),
                      if (customer.archived)
                        const Padding(
                          padding: EdgeInsets.only(top: Gap.s),
                          child: Text('مؤرشف'),
                        ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: Gap.s,
                  runSpacing: Gap.xs,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          _paymentSheet(context, customer, balance),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('تسجيل دفعة'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _debtSheet(context, customer),
                      icon: const Icon(Icons.add_card),
                      label: const Text('تسجيل دين'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _statementPeriod(context, customer, txs),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('كشف حساب PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _linkSheet(context, customer),
                      icon: const Icon(Icons.link),
                      label: const Text('رابط الكشف'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _message(
                        context,
                        customer,
                        balance,
                        link,
                        whatsapp: true,
                      ),
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('واتساب'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _message(
                        context,
                        customer,
                        balance,
                        link,
                        whatsapp: false,
                      ),
                      icon: const Icon(Icons.sms_outlined),
                      label: const Text('SMS'),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.m),
                Text(
                  'سجل الحركات',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ]),
            ),
          ),
          if (txs.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: Gap.m),
              sliver: SliverToBoxAdapter(
                child: SizedBox(
                  height: 120,
                  child: EmptyState(
                    icon: Icons.receipt_outlined,
                    title: 'لا توجد حركات',
                  ),
                ),
              ),
            ),
          if (txs.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) =>
                      _TxTile(tx: txs[index], customer: customer),
                  childCount: txs.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _paymentSheet(
    BuildContext context,
    Customer customer,
    Money balance,
  ) {
    final c = AppScope.of(context);
    final form = GlobalKey<FormState>();
    final amount = TextEditingController();
    final note = TextEditingController();
    var busy = false;
    var when = DateTime.now();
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
                  'دفعة من ${customer.name}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                Text('الرصيد الحالي: ${formatMoney(balance)}'),
                const SizedBox(height: Gap.m),
                TextFormField(
                  controller: amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: fieldDecoration(ctx, 'المبلغ'),
                  validator: positiveMoneyValidator,
                ),
                const SizedBox(height: Gap.s),
                TextFormField(
                  controller: note,
                  decoration: fieldDecoration(ctx, 'ملاحظة (اختياري)'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final d = await pickDate(ctx, when);
                    if (d != null) setSheet(() => when = d);
                  },
                  icon: const Icon(Icons.event),
                  label: Text('التاريخ: ${formatDate(when)}'),
                ),
                const SizedBox(height: Gap.s),
                SubmitButton(
                  label: 'حفظ الدفعة',
                  busy: busy,
                  onPressed: () async {
                    if (!form.currentState!.validate()) return;
                    setSheet(() => busy = true);
                    final ok = await runAction(
                      ctx,
                      () => c.recordPayment(
                        customer,
                        Money.tryParse(amount.text)!,
                        note.text,
                        when,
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

  Future<void> _debtSheet(BuildContext context, Customer customer) {
    final c = AppScope.of(context);
    final form = GlobalKey<FormState>();
    final amount = TextEditingController();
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
                  'دين على ${customer.name}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const Text(
                  'للبيع بالأصناف استخدم تبويب «البيع» ليُخصم المخزون.',
                ),
                const SizedBox(height: Gap.m),
                TextFormField(
                  controller: amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: fieldDecoration(ctx, 'المبلغ'),
                  validator: positiveMoneyValidator,
                ),
                const SizedBox(height: Gap.s),
                TextFormField(
                  controller: note,
                  decoration: fieldDecoration(ctx, 'البيان'),
                ),
                const SizedBox(height: Gap.m),
                SubmitButton(
                  label: 'حفظ الدين',
                  busy: busy,
                  onPressed: () async {
                    if (!form.currentState!.validate()) return;
                    setSheet(() => busy = true);
                    final ok = await runAction(
                      ctx,
                      () => c.recordDebt(
                        customer,
                        Money.tryParse(amount.text)!,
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

  Future<void> _statementPeriod(
    BuildContext context,
    Customer customer,
    List<LedgerTx> txs,
  ) async {
    final c = AppScope.of(context);
    Future<void> build(Period p) => offerPdf(
      context,
      () => statementPdf(
        buildStatement(customer, txs, p, c.snapshot),
        c.snapshot.storeName,
      ),
      'statement',
    );
    await showAppSheet<void>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('كل الفترات'),
            onTap: () {
              Navigator.pop(ctx);
              build(Period.all());
            },
          ),
          ListTile(
            title: const Text('هذا الشهر'),
            onTap: () {
              Navigator.pop(ctx);
              build(Period.thisMonth(DateTime.now()));
            },
          ),
          ListTile(
            title: const Text('فترة مخصصة'),
            onTap: () async {
              Navigator.pop(ctx);
              final r = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (r != null) await build(Period.custom(r.start, r.end));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _linkSheet(BuildContext context, Customer customer) async {
    final c = AppScope.of(context);
    await showAppSheet<void>(context, (ctx) {
      final link = customer.shareToken == null
          ? null
          : statementUrl(customer.shareToken!);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('رابط كشف الحساب', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: Gap.s),
          if (link == null)
            const Text('لا يوجد رابط. أنشئ رابطًا خاصًا بهذا الزبون فقط.')
          else
            SelectableText(link, textDirection: TextDirection.ltr),
          const SizedBox(height: Gap.s),
          const BlockedNote(
            'انتهاء صلاحية الرابط تلقائيًا غير مدعوم حاليًا؛ الإلغاء والتجديد يدويان.',
          ),
          const Text(
            'يصبح الرابط صالحًا فقط بعد حفظه على الخادم. صفحة العرض هي صفحة النظام القديم (تحتاج اختبارًا في متصفح بلا تسجيل دخول).',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: Gap.s),
          if (link == null)
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final r = await c.createShareLink(customer);
                if (!context.mounted) return;
                snack(context, r.outcome.userMessage, error: !r.outcome.ok);
              },
              child: const Text('إنشاء رابط'),
            )
          else ...[
            FilledButton.icon(
              onPressed: () async {
                await copyText(link);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  snack(context, 'تم نسخ الرابط');
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('نسخ الرابط'),
            ),
            OutlinedButton(
              onPressed: () async {
                final ok = await confirm(
                  ctx,
                  'تجديد الرابط؟',
                  'سيتوقف الرابط القديم عن العمل فورًا.',
                );
                if (!ok || !ctx.mounted) return;
                Navigator.pop(ctx);
                final r = await c.createShareLink(customer, renew: true);
                if (context.mounted)
                  snack(context, r.outcome.userMessage, error: !r.outcome.ok);
              },
              child: const Text('تجديد (إبطال القديم)'),
            ),
            TextButton(
              onPressed: () async {
                final ok = await confirm(
                  ctx,
                  'إلغاء الرابط؟',
                  'لن يتمكن أحد من فتح الكشف بهذا الرابط بعد الآن.',
                );
                if (!ok || !ctx.mounted) return;
                Navigator.pop(ctx);
                if (context.mounted)
                  await runAction(context, () => c.revokeShareLink(customer));
              },
              child: Text(
                'إلغاء الرابط',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ],
      );
    });
  }

  Future<void> _message(
    BuildContext context,
    Customer customer,
    Money balance,
    String? link, {
    required bool whatsapp,
  }) async {
    final c = AppScope.of(context);
    final store = c.snapshot.storeName;
    final canSms = normalizedSmsRecipient(customer.phone) != null;
    final controller = TextEditingController(
      text: debtReminderMessage(
        customerName: customer.name,
        balance: balance,
        storeName: store,
        statementLink: link,
      ),
    );
    await showAppSheet<void>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'رسالة إلى ${customer.name}',
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const Text(
            'تُفتح الرسالة جاهزة في التطبيق، ولا تُرسل تلقائيًا. راجعها قبل الإرسال.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            children: [
              ActionChip(
                label: const Text('تذكير بدين'),
                onPressed: () => controller.text = debtReminderMessage(
                  customerName: customer.name,
                  balance: balance,
                  storeName: store,
                  statementLink: link,
                ),
              ),
              ActionChip(
                label: const Text('تأكيد دفعة'),
                onPressed: () => controller.text = paymentConfirmationMessage(
                  customerName: customer.name,
                  paid: const Money.zero(),
                  balance: balance,
                  storeName: store,
                  statementLink: link,
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          TextField(
            controller: controller,
            maxLines: 7,
            decoration: fieldDecoration(ctx, 'نص الرسالة'),
          ),
          const SizedBox(height: Gap.s),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: !whatsapp && !canSms
                      ? null
                      : () async {
                          final ok = whatsapp
                              ? await openWhatsApp(
                                  customer.phone,
                                  controller.text,
                                )
                              : await openSms(customer.phone, controller.text);
                          if (!ctx.mounted) return;
                          if (!ok) snack(ctx, 'تعذّر فتح التطبيق', error: true);
                        },
                  icon: Icon(whatsapp ? Icons.chat : Icons.sms),
                  label: Text(
                    whatsapp
                        ? 'فتح واتساب'
                        : canSms
                        ? 'فتح الرسائل'
                        : 'رقم هاتف غير صالح',
                  ),
                ),
              ),
              const SizedBox(width: Gap.s),
              IconButton.outlined(
                tooltip: 'نسخ',
                onPressed: () async {
                  await copyText(controller.text);
                  if (ctx.mounted) snack(ctx, 'تم النسخ');
                },
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
          if (customer.phone == null)
            const Text('لا يوجد رقم هاتف محفوظ لهذا الزبون.'),
          if (whatsapp)
            Text(
              'يُحوَّل الرقم المحلي إلى صيغة دولية بالرمز +${Config.defaultCountryCode} (افتراض قابل للضبط).',
              style: const TextStyle(fontSize: 11),
            ),
        ],
      ),
    );
    controller.dispose();
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      Text(
        value,
        textDirection: TextDirection.ltr,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _TxTile extends StatelessWidget {
  const _TxTile({required this.tx, required this.customer});
  final LedgerTx tx;
  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final items = c.snapshot.itemsByTx[tx.id] ?? const <SaleItem>[];
    final scheme = Theme.of(context).colorScheme;
    final color = tx.voided
        ? scheme.outline
        : (tx.isPayment ? scheme.secondary : scheme.error);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                tx.isPayment ? Icons.south_west : Icons.north_east,
                color: color,
                size: 20,
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  tx.description ?? (tx.isPayment ? 'دفعة' : 'دين'),
                  style: tx.voided
                      ? const TextStyle(decoration: TextDecoration.lineThrough)
                      : null,
                ),
              ),
              Text(
                '${tx.isPayment ? '−' : '+'}${formatMoney(tx.amount)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  decoration: tx.voided ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
          Text(
            formatDateTime(tx.occurredAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          for (final i in items)
            Text(
              '• ${i.productName} × ${formatQty(i.quantity)} — ${formatMoney(i.unitPrice)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (tx.voided)
            Text(
              'ملغاة: ${tx.voidReason ?? ''}',
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
          if (!tx.voided)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (items.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => offerPdf(
                      context,
                      () => invoicePdf(
                        store: c.snapshot.storeName,
                        customer: customer,
                        tx: tx,
                        items: items,
                      ),
                      'invoice',
                    ),
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: const Text('فاتورة'),
                  ),
                TextButton(
                  onPressed: () async {
                    final reason = await askReason(
                      context,
                      tx.isPayment
                          ? 'إلغاء الدفعة'
                          : 'إلغاء الحركة (يُعاد المخزون إن وُجد)',
                    );
                    if (reason != null && context.mounted)
                      await runAction(
                        context,
                        () => c.voidTransaction(tx, reason),
                      );
                  },
                  child: Text('إلغاء', style: TextStyle(color: scheme.error)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
