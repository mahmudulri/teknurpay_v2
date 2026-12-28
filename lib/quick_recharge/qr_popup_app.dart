import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/afghan_recharge_submission.dart';
import 'qr_api.dart';
import 'qr_store.dart';
import 'qr_strings.dart';
import 'qr_sync.dart';
import 'qr_themes.dart';

/// Entry of the transparent Quick Recharge popup (QuickRechargeActivity).
/// Runs in its own Flutter engine, which Android keeps warm between taps
/// (QuickRechargeEngine.kt). It does not start the app's controllers,
/// Firebase or navigation, and it never writes the app's GetStorage.
Future<void> runQuickRecharge() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Background check of the order history, asked for by the widget while
  // its last recharge is still pending (works without the popup on screen).
  _syncChannel.setMethodCallHandler((call) async {
    if (call.method == 'sync') await syncWidgetWithHistory();
    return null;
  });
  runApp(const QrPopupApp());
}

const _native = MethodChannel('teknurpay/quick_recharge');
const _syncChannel = MethodChannel('teknurpay/quick_recharge_sync');

/// Reads the newest Afghan order history and updates the widget's last
/// recharge status. Never throws.
Future<void> syncWidgetWithHistory() async {
  final api = QrApi();
  try {
    await api.reloadAppData();
    if (!api.signedIn) return;
    await QrSync.fromOrders(await api.fetchCustomOrders());
  } catch (_) {
  } finally {
    api.close();
  }
}

class QrPopupApp extends StatelessWidget {
  const QrPopupApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      color: Colors.transparent,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xff1890FF),
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.transparent,
      ),
      home: const QrPopupPage(),
    );
  }
}

enum _Phase { loading, signIn, needPin, form, pin, submitting, result }

class QrPopupPage extends StatefulWidget {
  const QrPopupPage({super.key});

  @override
  State<QrPopupPage> createState() => _QrPopupPageState();
}

class _QrPopupPageState extends State<QrPopupPage> {
  final QrApi _api = QrApi();
  QrStrings _s = QrStrings(const {});
  QrTheme _theme = QrTheme.all.first;
  String _iso = 'en';
  _Phase _phase = _Phase.loading;

  final _number = TextEditingController();
  final _custom = TextEditingController();
  final _pin = TextEditingController();
  final _numberFocus = FocusNode();
  final _customFocus = FocusNode();
  final _pinFocus = FocusNode();

  static const _chips = [50, 100, 200, 500];
  int? _chip; // no amount picked until the user taps one
  QrOperator? _operator;
  String? _afghanistanId;
  String? _error;
  String? _resultStatus;
  String? _resultMessage;
  /// Settings → "Require PIN". When off, the arrow recharges right away.
  bool _requirePin = true;
  Timer? _resetTimer;

  /// Returns the widget to idle after a result; keeps running after the
  /// popup closes (the engine stays alive).
  Timer? _idleTimer;
  bool _closing = false;
  int _opened = 0; // replays the open animation on every show
  final Map<String, QrStrings> _stringsCache = {};

  @override
  void initState() {
    super.initState();
    _number.addListener(_onNumber);
    // The engine is reused between taps: native says "show" on every open.
    _native.setMethodCallHandler((call) async {
      if (call.method == 'show') _onShow();
      // The popup window got focus: the keyboard can open now.
      if (call.method == 'focus') _focusNumber();
      return null;
    });
    _init();
  }

  /// Focuses the number field and makes sure the phone keyboard is up, so
  /// the user can type the number the moment the popup appears.
  ///
  /// The field opens its own keyboard (phone pad). If it already has focus
  /// from before the window was focused, focus it again so it reconnects
  /// with its phone keyboard instead of a generic text keyboard.
  void _focusNumber() {
    if (_phase != _Phase.form) return;
    if (_numberFocus.hasFocus) _numberFocus.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != _Phase.form) return;
      _numberFocus.requestFocus();
    });
  }

  /// A new open of the popup: start from a clean form.
  void _onShow() {
    _resetTimer?.cancel();
    _closing = false;
    _number.clear();
    _custom.clear();
    _pin.clear();
    setState(() {
      _opened++;
      _chip = null;
      _operator = null;
      _error = null;
      _resultStatus = null;
      _resultMessage = null;
      if (_phase == _Phase.result || _phase == _Phase.pin) _phase = _Phase.form;
    });
    // Focus (and the phone keyboard) follows when the window gets focus.
    _init();
  }

  Future<void> _init() async {
    await _api.reloadAppData();
    _iso = _api.languageIso;
    final results = await Future.wait<Object?>([
      _stringsCache[_iso] != null
          ? Future.value(_stringsCache[_iso])
          : QrStrings.load(_iso),
      QrStore.theme(),
      QrStore.balance(),
      QrStore.hasPin(),
      QrStore.minAmountEnforced(),
      QrStore.requirePin(),
    ]);
    final strings = results[0] as QrStrings;
    _stringsCache[_iso] = strings;
    final hasPin = results[3] as bool;
    _minEnforced = results[4] as bool;
    _requirePin = results[5] as bool;
    final _Phase phase = !_api.signedIn
        ? _Phase.signIn
        : _requirePin && !hasPin
        ? _Phase.needPin
        : _Phase.form;
    // Older versions blocked new recharges here; that lock is gone.
    unawaited(QrStore.clearLegacyLock());
    if (!mounted) return;
    setState(() {
      _s = strings;
      _theme = QrTheme.byId(results[1] as String);
      _phase = phase;
    });
    // Keep the widget's texts in the current app language.
    unawaited(QrStore.saveLabels(strings.widgetLabels()));
    if (!_api.signedIn) return;
    if (phase == _Phase.form) _focusNumber();
    unawaited(
      _api.afghanistanId().then((id) {
        _afghanistanId = id;
        _onNumber();
      }),
    );
    unawaited(_api.loadCompanies().then((_) => _onNumber()));
    unawaited(_syncHistory());
    unawaited(
      _api.fetchBalance(),
    );
  }

  /// Order history → widget status (Pending → Success / Rejected).
  Future<void> _syncHistory() async {
    await QrSync.fromOrders(await _api.fetchCustomOrders());
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _number.dispose();
    _custom.dispose();
    _pin.dispose();
    _numberFocus.dispose();
    _customFocus.dispose();
    _pinFocus.dispose();
    _api.close();
    super.dispose();
  }

  // ------------------------------------------------------------ helpers

  String get _digits => _number.text.replaceAll(RegExp(r'\D'), '');
  bool get _numberValid => _digits.length == 10 && _digits.startsWith('0');
  String get _amount => _chip?.toString() ?? _custom.text.trim();
  /// Settings → "Minimum 30 AFN". When off, any amount from 1 is allowed.
  bool _minEnforced = true;
  bool get _amountValid {
    final value = double.tryParse(_amount);
    return value != null && value.isFinite && value >= (_minEnforced ? 30 : 1);
  }
  bool get _canContinue => _numberValid && _amountValid;

  String _pretty(String digits) {
    if (digits.length != 10) return digits;
    return '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
  }

  void _onNumber() {
    final match = _api.matchOperator(_digits, _afghanistanId);
    if (mounted && match?.name != _operator?.name) {
      setState(() => _operator = match);
    } else if (mounted) {
      setState(() {});
    }
  }

  /// [keepResult]: leave the result on the widget for a few seconds
  /// (after a successful recharge).
  Future<void> _close({bool keepResult = false}) async {
    if (_closing || _phase == _Phase.submitting) return;
    _closing = true;
    _resetTimer?.cancel();
    if (_phase == _Phase.result && !keepResult) {
      _idleTimer?.cancel();
      await QrStore.showIdle();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await _native.invokeMethod('close');
    } catch (_) {
      await SystemNavigator.pop();
    }
    // The engine stays alive: leave a clean form for the next open.
    if (mounted && _phase != _Phase.signIn && _phase != _Phase.needPin) {
      _number.clear();
      _custom.clear();
      _pin.clear();
      setState(() {
        _chip = null;
        _operator = null;
        _error = null;
        _phase = _Phase.form;
      });
    }
  }

  Future<void> _openApp() async {
    _resetTimer?.cancel();
    if (_phase == _Phase.result) await QrStore.showIdle();
    try {
      await _native.invokeMethod('openApp');
    } catch (_) {
      await SystemNavigator.pop();
    }
  }

  void _resetForm() {
    _resetTimer?.cancel();
    _number.clear();
    _custom.clear();
    _pin.clear();
    setState(() {
      _chip = null;
      _operator = null;
      _error = null;
      _resultStatus = null;
      _resultMessage = null;
      _phase = _Phase.form;
    });
    unawaited(QrStore.showIdle());
    _focusNumber();
  }

  // -------------------------------------------------------------- steps

  Future<void> _toPin() async {
    if (!_canContinue) {
      setState(
        () => _error = !_numberValid
            ? _s.t('QR_ENTER_NUMBER')
            : _amount.isEmpty || !_minEnforced
            ? _s.t('QR_ENTER_AMOUNT')
            : _s.t('QR_MIN_AMOUNT'),
      );
      return;
    }
    _pin.clear();
    // PIN turned off in Settings: recharge straight away.
    if (!_requirePin) {
      await _submit();
      return;
    }
    final locked = await QrStore.pinLockSeconds();
    if (!mounted) return;
    setState(() {
      _error = locked > 0
          ? _s.t('QR_PIN_LOCKED', args: {'s': '$locked'})
          : null;
      _phase = _Phase.pin;
    });
    _pinFocus.requestFocus();
  }

  Future<void> _confirmPin() async {
    if (_pin.text.length != 4 || _phase != _Phase.pin) return;
    final locked = await QrStore.pinLockSeconds();
    if (locked > 0) {
      setState(() => _error = _s.t('QR_PIN_LOCKED', args: {'s': '$locked'}));
      _pin.clear();
      return;
    }
    if (!await QrStore.verifyPin(_pin.text)) {
      await QrStore.recordPinFailure();
      final nowLocked = await QrStore.pinLockSeconds();
      HapticFeedback.heavyImpact();
      setState(
        () => _error = nowLocked > 0
            ? _s.t('QR_PIN_LOCKED', args: {'s': '$nowLocked'})
            : _s.t('QR_WRONG_PIN'),
      );
      _pin.clear();
      _pinFocus.requestFocus();
      return;
    }
    await QrStore.clearPinFailures();
    await _submit();
  }

  Future<void> _submit() async {
    final number = _digits;
    final amount = _amount;
    final operatorName = _operator?.name ?? '';
    setState(() {
      _error = null;
      _phase = _Phase.submitting;
    });
    FocusScope.of(context).unfocus();

    final countryId = _afghanistanId ?? await _api.afghanistanId();
    if (countryId == null) {
      setState(() {
        _phase = _requirePin ? _Phase.pin : _Phase.form;
        _error = _s.t('QR_NETWORK_ERROR');
      });
      return;
    }

    final reply = await _api.submit(
      countryId: countryId,
      number: number,
      amount: amount,
    );

    final String status;
    switch (reply.result) {
      case RechargeSubmissionResult.accepted:
        status = QrStore.statusSuccess;
        unawaited(
          _api.fetchBalance(),
        );
        break;
      case RechargeSubmissionResult.rejected:
        status = QrStore.statusFailed;
        break;
      case RechargeSubmissionResult.unknown:
        // No clear reply: shown as pending, the history sync settles it.
        status = QrStore.statusPending;
        break;
    }
    await QrStore.saveLabels(_s.widgetLabels());
    await QrStore.saveResult(
      number: number,
      amount: amount,
      operatorName: operatorName,
      status: status,
      orderId: reply.orderId,
    );
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _resultStatus = status;
      _resultMessage = reply.result == RechargeSubmissionResult.rejected
          ? reply.message
          : null;
      _phase = _Phase.result;
    });

    // The widget shows the result for 3 seconds, then its idle look.
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(seconds: 3), () {
      unawaited(QrStore.showIdle());
    });
    // Every result closes the popup by itself; only the home widget stays.
    _resetTimer = Timer(_autoCloseDelay, () {
      if (mounted) _close(keepResult: true);
    });
  }

  /// A failure with a server message stays a little longer so it can be read.
  Duration get _autoCloseDelay =>
      _resultStatus == QrStore.statusFailed &&
          (_resultMessage ?? '').trim().isNotEmpty
      ? const Duration(milliseconds: 3000)
      : const Duration(milliseconds: 1500);

  // ----------------------------------------------------------------- UI

  QrTheme get t => _theme;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The engine is pre-warmed before any window exists (size 0); draw
    // nothing until the popup is actually on screen.
    if (media.size.width < 100) return const SizedBox.shrink();
    final width = media.size.width - 24;
    final font = QrStrings.isRtl(_iso) ? 'Iranfont' : null;
    return Directionality(
      textDirection: QrStrings.isRtl(_iso)
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: font),
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: _close,
                    child: const ColoredBox(color: Color(0x47000000)),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: media.padding.top + 56),
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(_opened),
                      tween: Tween(begin: 0.94, end: 1),
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutBack,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: _card(width > 480 ? 480 : width),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(double width) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: width,
        decoration: t
            .decoration(radius: BorderRadius.circular(26), popup: true)
            .copyWith(
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55030C28),
                  blurRadius: 32,
                  offset: Offset(0, 14),
                ),
              ],
            ),
        child: Stack(
          children: [
            if (t.glossy) const QrGloss(radius: 26, height: .32),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: _cardContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardContent() {
    return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: KeyedSubtree(
                  key: ValueKey(_phase),
                  child: _body(),
                ),
              ),
            ),
          ],
        );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.loading:
        return const SizedBox(
          height: 90,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
        );
      case _Phase.signIn:
        return _notice(Icons.login_rounded, _s.t('QR_LOGIN_REQUIRED'));
      case _Phase.needPin:
        return _notice(Icons.lock_outline_rounded, _s.t('QR_SET_PIN_FIRST'));
      case _Phase.form:
        return _form();
      case _Phase.pin:
        return _pinStep();
      case _Phase.submitting:
        return _submitting();
      case _Phase.result:
        return _result();
    }
  }

  Widget _notice(IconData icon, String message) {
    return Column(
      children: [
        Row(
          children: [
            _badge(icon, const [Color(0xff3AA2FF), Color(0xff005EB4)]),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: t.text, fontSize: 14, height: 1.35),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _pillButton(_s.t('QR_OPEN_APP'), _openApp, filled: true),
            const SizedBox(width: 6),
            _closeButton(),
          ],
        ),
      ],
    );
  }

  Widget _form() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _numberField()),
            const SizedBox(width: 10),
            _roundButton(
              icon: Icons.arrow_forward_rounded,
              enabled: _canContinue,
              onTap: _toPin,
            ),
            const SizedBox(width: 6),
            _closeButton(),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final value in _chips) ...[
              _chipButton(value),
              const SizedBox(width: 5),
            ],
            const SizedBox(width: 2),
            Expanded(child: _customField()),
          ],
        ),
        if (_error != null) _errorText(),
      ],
    );
  }

  Widget _numberField() {
    final focused = _numberFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 46,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 5),
      decoration: BoxDecoration(
        color: t.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: focused ? const Color(0xff1890FF) : t.fieldBorder,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Focus(
              onFocusChange: (_) => setState(() {}),
              child: TextField(
                controller: _number,
                focusNode: _numberFocus,
                autofocus: true,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                cursorColor: const Color(0xff1890FF),
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _toPin(),
                style: TextStyle(
                  color: t.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .8,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  isDense: true,
                  hintText: _s.t('QR_HINT'),
                  hintStyle: TextStyle(
                    color: t.muted,
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    letterSpacing: .3,
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) =>
                ScaleTransition(scale: a, child: child),
            child: _operator == null
                ? const SizedBox.shrink()
                : _operatorBadge(_operator!),
          ),
        ],
      ),
    );
  }

  /// Operator logo only (no name).
  Widget _operatorBadge(QrOperator op) {
    return Container(
      key: ValueKey(op.name),
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: t.fieldBorder),
      ),
      child: ClipOval(
        child: op.logo.isEmpty
            ? const Icon(Icons.sim_card_rounded, size: 18)
            : Image.network(
                op.logo,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.sim_card_rounded, size: 18),
              ),
      ),
    );
  }

  Widget _chipButton(int value) {
    final on = _chip == value;
    return GestureDetector(
      onTap: () {
        _custom.clear();
        _customFocus.unfocus();
        setState(() {
          _chip = value;
          _error = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: on ? t.button : null,
          color: on ? null : t.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: on ? Colors.transparent : t.fieldBorder,
            width: 1.2,
          ),
        ),
        child: Text(
          '$value',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 11.5,
            color: on ? t.buttonText : t.text,
          ),
        ),
      ),
    );
  }

  Widget _customField() {
    final on = _chip == null && _custom.text.isNotEmpty;
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: t.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: on || _customFocus.hasFocus
              ? const Color(0xff1890FF)
              : t.fieldBorder,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Focus(
              onFocusChange: (_) => setState(() {}),
              child: TextField(
                controller: _custom,
                focusNode: _customFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                textAlign: TextAlign.center,
                cursorColor: const Color(0xff1890FF),
                onTap: () => setState(() => _chip = null),
                onChanged: (_) => setState(() {
                  _chip = null;
                  _error = null;
                }),
                onSubmitted: (_) => _toPin(),
                style: TextStyle(
                  color: t.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: _s.t('QR_CUSTOM'),
                  hintStyle: TextStyle(
                    color: t.muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
          Text(
            _api.currency,
            style: TextStyle(fontSize: 9.5, color: t.muted),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    final op = _operator;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (op != null && op.logo.isNotEmpty) ...[
              ClipOval(
                child: Container(
                  width: 18,
                  height: 18,
                  color: Colors.white,
                  child: Image.network(
                    op.logo,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              '$_amount ${_api.currency}',
              style: TextStyle(
                color: t.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Text(
          _pretty(_digits),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: t.text,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: .5,
          ),
        ),
      ],
    );
  }

  Widget _pinStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _squareButton(
              Icons.arrow_back_rounded,
              () => setState(() {
                _error = null;
                _phase = _Phase.form;
              }),
            ),
            const SizedBox(width: 10),
            Expanded(child: _summary()),
            Icon(Icons.lock_rounded, size: 16, color: t.muted),
            const SizedBox(width: 4),
            Text(
              _s.t('QR_ENTER_PIN'),
              style: TextStyle(
                color: t.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _pinBoxes()),
            const SizedBox(width: 10),
            _roundButton(
              icon: Icons.check_rounded,
              enabled: _pin.text.length == 4,
              onTap: _confirmPin,
            ),
            const SizedBox(width: 6),
            _closeButton(),
          ],
        ),
        if (_error != null) _errorText(),
      ],
    );
  }

  Widget _pinBoxes() {
    return GestureDetector(
      onTap: () => _pinFocus.requestFocus(),
      child: Stack(
        children: [
          // Invisible field that owns the keyboard; the boxes mirror it.
          Opacity(
            opacity: 0,
            child: SizedBox(
              height: 46,
              child: TextField(
                controller: _pin,
                focusNode: _pinFocus,
                autofocus: true,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _confirmPin(),
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(4, (i) {
              final filled = i < _pin.text.length;
              final current = i == _pin.text.length;
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: 46,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: filled || current
                        ? (t.dark ? const Color(0x33FFFFFF) : Colors.white)
                        : t.field,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      width: 1.5,
                      color: filled || current
                          ? const Color(0xff1890FF)
                          : t.fieldBorder,
                    ),
                    boxShadow: current
                        ? const [
                            BoxShadow(
                              color: Color(0x261890FF),
                              blurRadius: 0,
                              spreadRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                  child: filled
                      ? Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: t.dark
                                ? Colors.white
                                : const Color(0xff005EB4),
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _submitting() {
    return SizedBox(
      height: 70,
      child: Row(
        children: [
          const SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(width: 14),
          Expanded(child: _summary()),
          Text(
            _s.t('QR_PROCESSING'),
            style: TextStyle(color: t.muted, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _result() {
    final status = _resultStatus;
    final colors = status == QrStore.statusSuccess
        ? const [Color(0xff22C55E), Color(0xff15803D)]
        : status == QrStore.statusPending
        ? const [Color(0xffFBBF24), Color(0xffB45309)]
        : const [Color(0xffF87171), Color(0xffB91C1C)];
    final icon = status == QrStore.statusSuccess
        ? Icons.check_rounded
        : status == QrStore.statusPending
        ? Icons.schedule_rounded
        : Icons.close_rounded;
    final title = status == QrStore.statusSuccess
        ? _s.t('QR_RECHARGE_SUCCESS')
        : status == QrStore.statusPending
        ? _s.t('QR_RECHARGE_PENDING')
        : _s.t('QR_RECHARGE_FAILED');
    final detail = '${_pretty(_digits)} · $_amount ${_api.currency}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _badge(icon, colors),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: t.dark ? Colors.white : colors.last,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: t.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (status == QrStore.statusSuccess)
              _pillButton('+ ${_s.t('QR_NEW_RECHARGE')}', _resetForm)
            else if (status == QrStore.statusFailed)
              _pillButton(
                _s.t('QR_TRY_AGAIN'),
                () => setState(() {
                  _resetTimer?.cancel();
                  unawaited(QrStore.showIdle());
                  _pin.clear();
                  _phase = _Phase.form;
                }),
              )
            else
              _pillButton('+ ${_s.t('QR_NEW_RECHARGE')}', _resetForm),
            const SizedBox(width: 6),
            _closeButton(),
          ],
        ),
        if (status == QrStore.statusFailed &&
            (_resultMessage ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _resultMessage!,
            style: const TextStyle(color: Color(0xffDC2626), fontSize: 12.5),
          ),
        ],
        // Countdown until the popup closes by itself.
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(_opened),
            tween: Tween(begin: 1, end: 0),
            duration: _autoCloseDelay,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 4,
              color: colors.first,
              backgroundColor: t.field,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- pieces

  Widget _errorText() => Padding(
    padding: const EdgeInsets.only(top: 8, left: 4, right: 4),
    child: Text(
      _error!,
      style: TextStyle(
        color: t.dark ? const Color(0xffFCA5A5) : const Color(0xffDC2626),
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _badge(IconData icon, List<Color> colors) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      boxShadow: [
        BoxShadow(
          color: colors.last.withValues(alpha: .3),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Icon(icon, color: Colors.white, size: 26),
  );

  Widget _roundButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: enabled ? t.button : null,
          color: enabled
              ? null
              : (t.dark ? const Color(0x26FFFFFF) : const Color(0xffE2E8F0)),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x591890FF),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          color: enabled ? t.buttonText : t.muted,
          size: 24,
        ),
      ),
    );
  }

  /// Small ✕ that closes the popup (tapping outside also closes it).
  Widget _closeButton() => InkWell(
    onTap: _close,
    customBorder: const CircleBorder(),
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: t.field,
        shape: BoxShape.circle,
        border: Border.all(color: t.fieldBorder),
      ),
      child: Icon(Icons.close_rounded, size: 18, color: t.muted),
    ),
  );

  Widget _squareButton(IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: t.field,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: t.title),
    ),
  );

  Widget _pillButton(String label, VoidCallback onTap, {bool filled = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: filled ? t.button : null,
          color: filled ? null : t.pill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: filled ? t.buttonText : t.title,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
