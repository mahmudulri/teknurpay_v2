import 'package:flutter/material.dart';
import '../utils/colors.dart';

class RechargeDialogHeading extends StatelessWidget {
  const RechargeDialogHeading({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => title.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: Color(0xff172B4D),
            ),
          ),
        );
}

class RechargeDialogActions extends StatelessWidget {
  const RechargeDialogActions({
    super.key,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onConfirm,
    required this.onCancel,
    this.enabled = true,
  });
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final confirm = FilledButton(
      onPressed: enabled ? onConfirm : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryColor,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        elevation: 0,
        shape: shape,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Text(confirmLabel, textAlign: TextAlign.center),
    );
    final cancel = OutlinedButton(
      onPressed: enabled ? onCancel : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xff475569),
        side: const BorderSide(color: Color(0xffDCE3EB)),
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: shape,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Text(cancelLabel, textAlign: TextAlign.center),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Row(
        children: [
          Expanded(child: confirm),
          const SizedBox(width: 12),
          Expanded(child: cancel),
        ],
      ),
    );
  }
}
