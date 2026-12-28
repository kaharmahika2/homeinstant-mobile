/// Saved delivery address — Firestore `addresses` collection.
class Address {
  final String id;
  final String label; // Home / Work / Other
  final String fullName;
  final String phone;
  final String houseNumber;
  final String street;
  final String landmark;
  final String city;
  final String state;
  final String pincode;
  final bool isDefault;

  const Address({
    this.id = '',
    this.label = 'Home',
    this.fullName = '',
    this.phone = '',
    this.houseNumber = '',
    this.street = '',
    this.landmark = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.isDefault = false,
  });

  factory Address.fromJson(Map<String, dynamic> j, [String? docId]) => Address(
        id: docId ?? (j['id']?.toString() ?? ''),
        label: j['label']?.toString() ?? 'Home',
        fullName: j['fullName']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        houseNumber: j['houseNumber']?.toString() ?? '',
        street: j['street']?.toString() ?? '',
        landmark: j['landmark']?.toString() ?? '',
        city: j['city']?.toString() ?? '',
        state: j['state']?.toString() ?? '',
        pincode: j['pincode']?.toString() ?? '',
        isDefault: j['isDefault'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'fullName': fullName,
        'phone': phone,
        'houseNumber': houseNumber,
        'street': street,
        'landmark': landmark,
        'city': city,
        'state': state,
        'pincode': pincode,
        'isDefault': isDefault,
      };

  String get oneLine =>
      '$houseNumber $street${landmark.isNotEmpty ? ', $landmark' : ''}, '
      '$city ${pincode.isNotEmpty ? pincode : ''}'.trim();

  bool get isComplete =>
      fullName.isNotEmpty && phone.isNotEmpty && street.isNotEmpty &&
      pincode.length == 6;
}
