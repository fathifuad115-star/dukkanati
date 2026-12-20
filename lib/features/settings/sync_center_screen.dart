import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/ports.dart';

class SyncCenterScreen extends StatelessWidget {
  const SyncCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مركز المزامنة'),
        actions: [
          IconButton(
            onPressed: c.loading ? null : c.sync,
            icon: const Icon(Icons.sync),
            tooltip: 'مزامنة الآن',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.offline ? 'بلا اتصال' : 'متصل',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  c.snapshot.syncedAt == null
                      ? 'لم تتم مزامنة بعد'
                      : 'آخر مزامنة ناجحة: ${formatDateTime(c.snapshot.syncedAt!)}',
                ),
                const Text(
                  'الأرصدة والمخزون في التطبيق = آخر قيم مؤكدة من الخادم فقط. العمليات المعلّقة أدناه محفوظة على الجهاز ولم تُحتسب فيها بعد؛ لا تُعد إدخالها.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const Text(
                  'الحالات: محفوظة محليًا وبانتظار المزامنة ← تمت المزامنة (تختفي من القائمة) ← أو فشلت.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          if (c.outbox.isEmpty)
            const SizedBox(
              height: 200,
              child: EmptyState(
                icon: Icons.cloud_done_outlined,
                title: 'كل العمليات متزامنة',
              ),
            ),
          for (final e in c.outbox)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        e.status == OutboxStatus.pending
                            ? Icons.schedule
                            : Icons.error_outline,
                        color: e.status == OutboxStatus.pending
                            ? scheme.tertiary
                            : scheme.error,
                        size: 20,
                      ),
                      const SizedBox(width: Gap.s),
                      Expanded(child: Text(e.label)),
                      Text(switch (e.status) {
                        OutboxStatus.pending => 'بانتظار المزامنة',
                        OutboxStatus.failed => 'فشلت',
                        OutboxStatus.blocked => 'موقوفة',
                      }),
                    ],
                  ),
                  if (e.lastError != null)
                    Text(
                      e.lastError!,
                      style: TextStyle(color: scheme.error, fontSize: 12),
                    ),
                  if (e.status != OutboxStatus.pending)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => c.retryOutbox(e.id),
                          child: const Text('إعادة المحاولة'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              'حذف العمليات المتبقية من هذه المجموعة؟',
                              'سيُحذف ما تبقّى في قائمة المزامنة فقط. هذا لا يلغي أي جزء سبق أن وصل إلى الخادم؛ فقد يكون البيع محفوظًا بينما الدفعة لم تُرسل. افحص حساب الزبون قبل الحذف.',
                              ok: 'حذف المتبقي',
                            );
                            if (ok) await c.discardOutboxGroup(e.groupId);
                          },
                          child: Text(
                            'حذف',
                            style: TextStyle(color: scheme.error),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
