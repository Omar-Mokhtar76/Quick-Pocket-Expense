import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ui.dart';
import '../data/entry_tools.dart';

class Tracking extends StatefulWidget {
  const Tracking(this.uid, {super.key});
  final String uid;
  @override
  State<Tracking> createState() => _TrackingState();
}

class _TrackingState extends State<Tracking> {
  final input = TextEditingController();
  String get keyName => 'tracking.${widget.uid}';
  bool get active => prefs.getBool(keyName) ?? false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Automatic Tracking', 'التتبع التلقائي'))),
    body: SafeArea(
      child: content([
        SwitchListTile(
          title: Text(t('Enable local imports', 'تفعيل الاستيراد المحلي')),
          value: active,
          onChanged: (v) async {
            await prefs.setBool(keyName, v);
            if (mounted) {
              setState(() {
                if (!v) input.clear();
              });
            }
          },
        ),
        Text(
          t(
            'Only paste the merchant, EGP amount and date you choose. Parsing stays on this device. Never paste messages, codes or banking details. Nothing is saved until you confirm the expense.',
            'الصق فقط اسم التاجر والمبلغ بالجنيه والتاريخ. تتم المعالجة على جهازك. لا تلصق رسائل أو رموزاً أو بيانات مصرفية. لن يتم الحفظ قبل تأكيد المصروف.',
          ),
        ),
        if (active) ...[
          TextField(
            controller: input,
            enableSuggestions: false,
            autocorrect: false,
            maxLength: 140,
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
            ],
            decoration: InputDecoration(
              labelText: t(
                'Merchant | EGP | YYYY-MM-DD',
                'التاجر | جنيه | YYYY-MM-DD',
              ),
              hintText: 'Uber | 75 | 2026-01-01',
            ),
          ),
          for (final merchant in ['Uber', 'Netflix', 'قهوة'])
            TextButton(
              onPressed: () => input.text =
                  '$merchant | 100 | ${DateTime.now().toIso8601String().split("T").first}',
              child: Text('${t("Example", "مثال")} · $merchant'),
            ),
          action(t('Review import', 'مراجعة الاستيراد'), () {
            final draft = transactionDraft(input.text, DateTime.now());
            if (draft == null) {
              tell(
                context,
                t(
                  'Use the example format and a valid date and amount.',
                  'استخدم تنسيق المثال وتاريخاً ومبلغاً صحيحين.',
                ),
              );
              return;
            }
            Navigator.pop(context, draft);
          }),
        ],
      ]),
    ),
  );
}
