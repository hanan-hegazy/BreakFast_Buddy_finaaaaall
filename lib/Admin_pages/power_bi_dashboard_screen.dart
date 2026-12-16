import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PowerBIDashboardScreen extends StatefulWidget {
  const PowerBIDashboardScreen({super.key});

  @override
  State<PowerBIDashboardScreen> createState() => _PowerBIDashboardScreenState();
}

class _PowerBIDashboardScreenState extends State<PowerBIDashboardScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (error) {
            debugPrint(error.description);
          },
        ),
      )
      ..loadRequest(
        Uri.parse(
          'https://app.powerbi.com/reportEmbed?reportId=95823228-da90-430c-b21e-1a5d44d9b9e5&autoAuth=true&ctid=51cff78b-86e1-4c14-9095-553ffb790e14',
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business Analytics')),
      body: WebViewWidget(controller: controller),
    );
  }
}
