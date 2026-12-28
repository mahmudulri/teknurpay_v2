import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../global_controller/font_controller.dart';

class Authtextfield extends StatefulWidget {
  Authtextfield({
    required this.hinttext,
    this.controller,
    this.isPassword = false,
    super.key,
  });

  String hinttext;
  TextEditingController? controller;

  /// Hides the text and shows an eye button to reveal it.
  final bool isPassword;

  @override
  State<Authtextfield> createState() => _AuthtextfieldState();
}

class _AuthtextfieldState extends State<Authtextfield> {
  final box = GetStorage();
  bool _isVisible = false;

  @override
  Widget build(BuildContext context) {
    var screenHeight = MediaQuery.of(context).size.height;
    var screenWidth = MediaQuery.of(context).size.width;
    return Container(
      height: 53,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(width: 1, color: Colors.grey.shade300),
        color: Color(0xffF9FAFB),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 15),
        child: Center(
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  // textAlignVertical: TextAlignVertical.center,
                  // style: TextStyle(height: 0.8),
                  style: TextStyle(
                    // fontFamily: box.read("language").toString() == "Fa"
                    //     ? Get.find<FontController>().currentFont
                    //     : null,
                  ),
                  keyboardType: widget.isPassword
                      ? TextInputType.visiblePassword
                      : widget.hinttext.toString() == "Enter amount"
                      ? TextInputType.phone
                      : TextInputType.name,
                  controller: widget.controller,
                  obscureText: widget.isPassword && !_isVisible,
                  autocorrect: !widget.isPassword,
                  enableSuggestions: !widget.isPassword,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: widget.hinttext,
                    hintStyle: TextStyle(
                      color: Colors.grey,
                      fontSize: screenHeight * 0.020,
                      fontFamily: box.read("language").toString() == "Fa"
                          ? Get.find<FontController>().currentFont
                          : null,
                    ),
                  ),
                ),
              ),
              if (widget.isPassword)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _isVisible = !_isVisible),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 10,
                      top: 12,
                      bottom: 12,
                    ),
                    child: Icon(
                      _isVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.grey,
                      size: 22,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
