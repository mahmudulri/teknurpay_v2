import 'package:flutter/material.dart';
import '../utils/colors.dart';

class RechargeAmountSummary extends StatelessWidget {
  const RechargeAmountSummary({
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
  Widget build(BuildContext context) => SizedBox(
    width: 440,
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        border: Border.all(color: const Color(0xffE2E8F0)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.phone_android_rounded,
                    size: 23,
                    color: AppColors.primarycolor2,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        numberLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        number,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff172B4D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xffEFF6FF),
              border: Border(top: BorderSide(color: Color(0xffDBEAFE))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  amountLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primarycolor2,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          amount,
                          style: const TextStyle(
                            fontSize: 32,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: Color(0xff0F3D70),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'AFN',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primarycolor2,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
