import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.account_circle_outlined),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: Text(
                    c.user?.email ?? '',
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: const Text('اسم المتجر'),
            subtitle: Text(c.snapshot.storeName),
            onTap: () async {
              final controller = TextEditingController(
                text: c.snapshot.storeName,
              );
              final name = await showDialog<String>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('اسم المتجر'),
                  content: TextField(
                    controller: controller,
                    decoration: fieldDecoration(ctx, 'الاسم'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, controller.text),
                      child: const Text('حفظ'),
                    ),
                  ],
                ),
              );
              controller.dispose();
              if (name != null && name.trim().isNotEmpty && context.mounted)
                await runAction(context, () => c.saveStoreName(name));
            },
          ),
          const Padding(
            padding: EdgeInsets.only(top: Gap.s),
            child: Text('المظهر'),
          ),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('النظام')),
              ButtonSegment(value: ThemeMode.light, label: Text('فاتح')),
              ButtonSegment(value: ThemeMode.dark, label: Text('داكن')),
            ],
            selected: {c.themeMode},
            onSelectionChanged: (v) => c.setThemeMode(v.first),
          ),
          const SizedBox(height: Gap.m),
          const BlockedNote(
            'الأدوار (مالك/مدير/كاشير/أمين مخزن/محاسب): البنية جاهزة للتوسع لكن لا يوجد جدول أدوار ولا سياسات RLS لها.',
          ),
          const SizedBox(height: Gap.m),
          FilledButton.tonalIcon(
            onPressed: () async {
              final pending = c.pendingCount;
              final ok = await confirm(
                context,
                'تسجيل الخروج؟',
                pending > 0
                    ? 'لديك $pending عملية لم تُزامَن بعد. تبقى محفوظة على الجهاز وتُرسل عند تسجيل الدخول بنفس الحساب.'
                    : 'سيُطلب منك تسجيل الدخول من جديد.',
                ok: 'خروج',
              );
              if (ok) await c.signOut();
            },
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
  }
}
