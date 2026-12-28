/// One support desk of the public `support-contacts` API.
class SupportContact {
  const SupportContact({
    this.title = "",
    this.description = "",
    required this.phone,
    this.isWhatsapp = false,
    this.isPhone = false,
  });

  final String title;
  final String description;
  final String phone;
  final bool isWhatsapp;
  final bool isPhone;

  /// The active contacts that can be reached.
  static List<SupportContact> listFrom(dynamic json) => [
    if (json is List)
      for (final item in json)
        if (item is Map && _usable(item))
          SupportContact(
            title: _text(item["title"]),
            description: _text(item["description"]),
            phone: _text(item["phone"]),
            isWhatsapp: _yes(item["is_whatsapp"]),
            isPhone: _yes(item["is_phone"]),
          ),
  ];

  static bool _usable(Map item) =>
      _text(item["phone"]).isNotEmpty &&
      (item["status"] ?? "active").toString().toLowerCase() == "active" &&
      (_yes(item["is_whatsapp"]) || _yes(item["is_phone"]));

  static String _text(dynamic value) => value?.toString().trim() ?? "";

  static bool _yes(dynamic value) =>
      value == true || value == 1 || value == "1" || value == "true";

  /// Digits for wa.me with the country code, or null when it is unknown.
  /// Afghan mobile numbers (07xxxxxxxx) may be written without it.
  String? get whatsappDigits {
    String digits = phone.replaceAll(RegExp(r"[^0-9]"), "");
    if (digits.startsWith("00")) {
      digits = digits.substring(2);
    } else if (!phone.startsWith("+")) {
      if (RegExp(r"^07\d{8}$").hasMatch(digits)) {
        digits = "93${digits.substring(1)}";
      } else if (RegExp(r"^7\d{8}$").hasMatch(digits)) {
        digits = "93$digits";
      } else if (digits.startsWith("0")) {
        return null;
      }
    }
    return digits.length < 8 || digits.length > 15 ? null : digits;
  }
}
