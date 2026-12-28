import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import 'package:home_widget/home_widget.dart';

import '../global_controller/languages_controller.dart';
import '../global_controller/page_controller.dart';
import '../quick_recharge/qr_store.dart';
import '../quick_recharge/qr_strings.dart';
import '../quick_recharge/qr_themes.dart';
import '../utils/colors.dart';
import '../widgets/bottomsheet.dart';
import '../widgets/custom_text.dart';

/// Settings → Quick Recharge PIN and home-widget design.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LanguagesController languagesController =
      Get.find<LanguagesController>();
  final Mypagecontroller mypagecontroller = Get.find();

  bool _hasPin = false;
  bool _minEnforced = true;
  bool _requirePin = true;
  String _theme = 'light';
  bool _loading = true;

  /// App translation, else the built-in English text.
  String _t(String key) {
    final value = languagesController.tr(key);
    return value == key ? (QrStrings.english[key] ?? key) : value;
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );
    _load();
  }

  Future<void> _load() async {
    final hasPin = await QrStore.hasPin();
    final theme = await QrStore.theme();
    final minEnforced = await QrStore.minAmountEnforced();
    final requirePin = await QrStore.requirePin();
    // Keep the widget's texts in the current app language.
    await QrStore.saveLabels(
      QrStrings(languagesController.currentlanguage).widgetLabels(),
    );
    if (!mounted) return;
    setState(() {
      _hasPin = hasPin;
      _minEnforced = minEnforced;
      _requirePin = requirePin;
      _theme = theme;
      _loading = false;
    });
  }

  void _toast(String message) {
    Fluttertoast.showToast(
      msg: message,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: Colors.black,
      textColor: Colors.white,
    );
  }

  Future<void> _selectTheme(String id) async {
    setState(() => _theme = id);
    await QrStore.setTheme(id);
  }

  Future<void> _addWidget() async {
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (supported) {
        await HomeWidget.requestPinWidget(
          qualifiedAndroidName: QrStore.androidProvider,
        );
        return;
      }
    } catch (_) {}
    _toast(_t('QR_ADD_WIDGET_INFO'));
  }

  Future<void> _removePin() async {
    final ok = await _askPin(verifyOnly: true);
    if (ok != true) return;
    await QrStore.removePin();
    if (!mounted) return;
    setState(() => _hasPin = false);
    _toast(_t('QR_PIN_REMOVED'));
  }

  Future<void> _setPin() async {
    final ok = await _askPin(verifyOnly: false);
    if (ok != true) return;
    if (!mounted) return;
    setState(() => _hasPin = true);
    _toast(_t('QR_PIN_SAVED'));
  }

  /// Dialog to set/change the PIN, or (verifyOnly) to confirm the current one.
  Future<bool?> _askPin({required bool verifyOnly}) {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    String? error;
    bool busy = false;

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) {
          Future<void> save() async {
            if (busy) return;
            final needsCurrent = _hasPin;
            if (needsCurrent && current.text.length != 4 ||
                !verifyOnly &&
                    (next.text.length != 4 || confirm.text.length != 4)) {
              setDialog(() => error = _t('QR_PIN_4_DIGITS'));
              return;
            }
            if (!verifyOnly && next.text != confirm.text) {
              setDialog(() => error = _t('QR_PIN_MISMATCH'));
              return;
            }
            setDialog(() {
              busy = true;
              error = null;
            });
            if (needsCurrent && !await QrStore.verifyPin(current.text)) {
              setDialog(() {
                busy = false;
                error = _t('QR_WRONG_PIN');
              });
              current.clear();
              return;
            }
            if (!verifyOnly) await QrStore.setPin(next.text);
            if (dialogContext.mounted) Navigator.pop(dialogContext, true);
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
            title: KText(
              text: verifyOnly
                  ? _t('QR_REMOVE_PIN')
                  : _hasPin
                  ? _t('QR_CHANGE_PIN')
                  : _t('QR_SET_PIN'),
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: Colors.black,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_hasPin)
                    _pinField(current, _t('QR_CURRENT_PIN'), autofocus: true),
                  if (!verifyOnly) ...[
                    _pinField(next, _t('QR_NEW_PIN'), autofocus: !_hasPin),
                    _pinField(confirm, _t('QR_CONFIRM_NEW_PIN')),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        error!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(
                  _t('QR_CANCEL'),
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: verifyOnly
                      ? Colors.red
                      : AppColors.primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: busy ? null : save,
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(verifyOnly ? _t('QR_REMOVE_PIN') : _t('QR_SAVE')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pinField(
    TextEditingController controller,
    String label, {
    bool autofocus = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(letterSpacing: 8, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          counterText: '',
          labelText: label,
          labelStyle: TextStyle(color: Colors.grey.shade600, letterSpacing: 0),
          filled: true,
          fillColor: AppColors.secondaryColor.withValues(alpha: .35),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppColors.primaryColor,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ UI

  BoxDecoration get _card => BoxDecoration(
    color: Colors.white,
    boxShadow: [
      BoxShadow(
        color: Colors.grey.withValues(alpha: 0.2),
        spreadRadius: 2,
        blurRadius: 2,
      ),
    ],
    borderRadius: BorderRadius.circular(8),
  );

  Widget _sectionTitle(IconData icon, String title, Color color) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 21),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KText(
            text: title,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: Colors.black,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 15, right: 15, top: 40),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => mypagecontroller.goBack(),
                  child: Container(
                    height: 40,
                    width: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Image.asset("assets/icons/backicon.png", height: 40),
                  ),
                ),
                const Spacer(),
                Obx(() {
                  languagesController.currentlanguage.length; // rebuild
                  return KText(
                    text: _t('QR_SETTINGS'),
                    fontWeight: FontWeight.bold,
                    fontSize: screenWidth * 0.045,
                    color: Colors.black,
                  );
                }),
                const Spacer(),
                GestureDetector(
                  onTap: () => CustomFullScreenSheet.show(context),
                  child: Image.asset("assets/icons/drawericon.png", height: 40),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Obx(() {
                    languagesController.currentlanguage.length; // rebuild
                    return ListView(
                      // Extra bottom space so the last card scrolls clear
                      // of the app's bottom navigation bar.
                      padding: EdgeInsets.fromLTRB(
                        15,
                        4,
                        15,
                        130 + MediaQuery.of(context).padding.bottom,
                      ),
                      // Add widget first; the long design list last.
                      children: [
                        _addWidgetCard(),
                        const SizedBox(height: 14),
                        _pinCard(),
                        const SizedBox(height: 14),
                        _minAmountCard(),
                        const SizedBox(height: 14),
                        _designCard(),
                      ],
                    );
                  }),
          ),
        ],
      ),
    );
  }

  Widget _pinCard() {
    return Container(
      decoration: _card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionTitle(
                  Icons.lock_rounded,
                  _t('QR_QUICK_PIN'),
                  const Color(0xff6F76FF),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _hasPin
                      ? const Color(0xffE7F8EF)
                      : const Color(0xffFFF7E6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _hasPin ? _t('QR_PIN_SET') : _t('QR_PIN_NOT_SET'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _hasPin
                        ? const Color(0xff15803D)
                        : const Color(0xffB45309),
                  ),
                ),
              ),
            ],
          ),
          // Own Material so the tile's tap ripple draws above the white card.
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: _requirePin,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primaryColor,
              title: KText(
                text: _t('QR_REQUIRE_PIN'),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
              subtitle: KText(
                text: _t('QR_REQUIRE_PIN_INFO'),
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
              onChanged: (value) async {
                final required = value ?? true;
                setState(() => _requirePin = required);
                await QrStore.setRequirePin(required);
              },
            ),
          ),
          if (_requirePin) ...[
            const SizedBox(height: 4),
            KText(
              text: _t('QR_PIN_INFO'),
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _setPin,
                    icon: Icon(
                      _hasPin ? Icons.edit_rounded : Icons.add_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _hasPin ? _t('QR_CHANGE_PIN') : _t('QR_SET_PIN'),
                    ),
                  ),
                ),
              ),
              if (_hasPin) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: BorderSide(color: Colors.red.shade200),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _removePin,
                    child: Text(_t('QR_REMOVE_PIN')),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _minAmountCard() {
    return Container(
      decoration: _card,
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            Icons.payments_rounded,
            _t('QR_MIN_AMOUNT_TITLE'),
            const Color(0xffe67e22),
          ),
          const SizedBox(height: 4),
          // Own Material so the tile's tap ripple draws above the white card.
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: _minEnforced,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primaryColor,
              title: KText(
                text: _t('QR_MIN_AMOUNT_SWITCH'),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
              subtitle: KText(
                text: _t('QR_MIN_AMOUNT_INFO'),
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
              onChanged: (value) async {
                final enforced = value ?? true;
                setState(() => _minEnforced = enforced);
                await QrStore.setMinAmountEnforced(enforced);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _designCard() {
    return Container(
      decoration: _card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            Icons.widgets_rounded,
            _t('QR_WIDGET_DESIGN'),
            AppColors.primaryColor,
          ),
          const SizedBox(height: 8),
          KText(
            text: _t('QR_WIDGET_DESIGN_INFO'),
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: QrTheme.all.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.9,
            ),
            itemBuilder: (context, index) {
              final theme = QrTheme.all[index];
              final selected = theme.id == _theme;
              return GestureDetector(
                onTap: () => _selectTheme(theme.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.secondaryColor.withValues(alpha: .45)
                        : const Color(0xffF6F8FB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      width: selected ? 2 : 1,
                      color: selected
                          ? AppColors.primaryColor
                          : Colors.grey.shade200,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(child: QrWidgetPreview(theme: theme)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: selected
                                ? AppColors.primaryColor
                                : Colors.grey.shade400,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: KText(
                              text: _t(theme.nameKey),
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? AppColors.primaryColor
                                  : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _addWidgetCard() {
    return Container(
      decoration: _card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            Icons.add_to_home_screen_rounded,
            _t('QR_QUICK_RECHARGE'),
            const Color(0xff1abc9c),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primarycolor2,
                side: const BorderSide(color: AppColors.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _addWidget,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(_t('QR_ADD_WIDGET')),
            ),
          ),
          const SizedBox(height: 8),
          KText(
            text: _t('QR_ADD_WIDGET_INFO'),
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ],
      ),
    );
  }
}
