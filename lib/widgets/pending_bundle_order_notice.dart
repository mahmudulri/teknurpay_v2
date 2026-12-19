import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/confirm_pin_controller.dart';

class PendingBundleOrderNotice extends StatelessWidget {
  const PendingBundleOrderNotice({super.key, required this.controller});
  final ConfirmPinController controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    if (!controller.hasPendingOrder.value) return const SizedBox.shrink();
    final languages = controller.languagesController;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            languages.tr('AFGHAN_PENDING_NOTICE'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.blueGrey),
          ),
          if (controller.isCheckingStatus.value)
            const LinearProgressIndicator(),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: controller.isCheckingStatus.value
                    ? null
                    : controller.checkPendingOrder,
                child: Text(languages.tr('AFGHAN_CHECK_STATUS')),
              ),
              TextButton(
                onPressed: () => controller.confirmOrder(context),
                child: Text(languages.tr('DETAILS')),
              ),
            ],
          ),
        ],
      ),
    );
  });
}
