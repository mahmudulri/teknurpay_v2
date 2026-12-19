import 'package:flutter/material.dart';

class RechargeStatusPanel extends StatelessWidget {
  const RechargeStatusPanel({
    super.key,
    required this.title,
    required this.message,
    this.processing = false,
    this.receipt,
  });
  final String title;
  final String message;
  final bool processing;
  final Widget? receipt;

  @override
  Widget build(BuildContext context) {
    final color = processing
        ? const Color(0xff1677E8)
        : const Color(0xff15956B);
    return SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.05),
            ),
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.09),
                    ),
                  ),
                  if (processing)
                    SizedBox(
                      width: 80,
                      height: 80,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: color,
                        backgroundColor: const Color(0xffDBEAFE),
                      ),
                    ),
                  Icon(
                    processing
                        ? Icons.phone_android_rounded
                        : Icons.check_rounded,
                    size: processing ? 34 : 46,
                    color: color,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xff172B4D),
              fontSize: 21,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xff64748B),
              fontSize: 14,
              height: 1.55,
            ),
          ),
          if (receipt != null) ...[const SizedBox(height: 20), receipt!],
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class RechargeSuccessReceipt extends StatelessWidget {
  const RechargeSuccessReceipt({
    super.key,
    required this.number,
    required this.amount,
    required this.numberLabel,
    required this.amountLabel,
  });
  final String number;
  final String amount;
  final String numberLabel;
  final String amountLabel;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xffF3FAF7),
      border: Border.all(color: const Color(0xffDCF0E6)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _row(numberLabel, number),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, color: Color(0xffDCF0E6)),
        ),
        _row(amountLabel, '$amount AFN'),
      ],
    ),
  );

  Widget _row(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            height: 1.5,
            color: Color(0xff64748B),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.end,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            fontWeight: FontWeight.w600,
            color: Color(0xff17694C),
          ),
        ),
      ),
    ],
  );
}
