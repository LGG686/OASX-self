import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:oasx/api/api_client.dart';
import 'package:oasx/translation/i18n_content.dart';

class NotifyTest extends StatefulWidget {
  const NotifyTest({Key? key}) : super(key: key);

  @override
  NotifyTestState createState() => NotifyTestState();
}

class NotifyTestState extends State<NotifyTest> {
  String testConfig = 'provider:';
  String testTitle = 'Title';
  String testContent = 'Content';

  bool sending = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      TextFormField(
        initialValue: testConfig,
        decoration: InputDecoration(
          labelText: I18n.notifyTestConfig.tr,
          helperText: I18n.notifyTestHelp.tr,
          helperMaxLines: 4,
        ),
        minLines: 2,
        maxLines: 5,
        onChanged: (v) => testConfig = v,
      ),
      const SizedBox(height: 18),
      TextFormField(
        initialValue: testTitle,
        decoration: InputDecoration(labelText: I18n.notifyTestTitle.tr),
        onChanged: (v) => testTitle = v,
      ),
      const SizedBox(height: 18),
      TextFormField(
        initialValue: testContent,
        minLines: 3,
        maxLines: 8,
        decoration: InputDecoration(labelText: I18n.notifyTestContent.tr),
        onChanged: (v) => testContent = v,
      ),
      const SizedBox(height: 14),
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: sending
              ? null
              : () async {
                  setState(() => sending = true);
                  try {
                    await ApiClient().notifyTest(
                      testConfig,
                      testTitle,
                      testContent,
                    );
                  } finally {
                    if (mounted) setState(() => sending = false);
                  }
                },
          icon: const Icon(Icons.send_outlined, size: 16),
          label: Text(I18n.notifyTestSend.tr),
        ),
      ),
    ],
  );
}
