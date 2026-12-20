import 'package:flutter/material.dart';

/// Safe signed-in startup state shown until local or remote data is trusted.
class InitialDataScreen extends StatelessWidget {
  const InitialDataScreen({
    super.key,
    required this.loading,
    required this.offline,
    required this.error,
    required this.onRetry,
  });

  final bool loading;
  final bool offline;
  final String? error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error ??
        (offline
            ? 'تعذّر تحميل بيانات المتجر. تحقق من الاتصال ثم أعد المحاولة.'
            : 'جارٍ تحميل بيانات المتجر…');
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading && error == null)
                  const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (!loading || error != null) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: loading ? null : onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
