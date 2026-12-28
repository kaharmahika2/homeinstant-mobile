import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/address.dart';
import '../../providers/address_provider.dart';

/// Add / edit a delivery address (Firestore `addresses`).
class AddressFormScreen extends StatefulWidget {
  final Address? existing;
  final Address? prefill;
  const AddressFormScreen({super.key, this.existing, this.prefill});

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _phone, _house, _street,
      _landmark, _city, _state, _pin;
  String _label = 'Home';
  bool _isDefault = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.existing ?? widget.prefill;
    _name = TextEditingController(text: a?.fullName ?? '');
    _phone = TextEditingController(text: a?.phone ?? '');
    _house = TextEditingController(text: a?.houseNumber ?? '');
    _street = TextEditingController(text: a?.street ?? '');
    _landmark = TextEditingController(text: a?.landmark ?? '');
    _city = TextEditingController(text: a?.city ?? '');
    _state = TextEditingController(text: a?.state ?? '');
    _pin = TextEditingController(text: a?.pincode ?? '');
    _label = a?.label ?? 'Home';
    _isDefault = a?.isDefault ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _house, _street, _landmark, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final address = Address(
      id: widget.existing?.id ?? '',
      label: _label,
      fullName: _name.text.trim(),
      phone: _phone.text.trim(),
      houseNumber: _house.text.trim(),
      street: _street.text.trim(),
      landmark: _landmark.text.trim(),
      city: _city.text.trim(),
      state: _state.text.trim(),
      pincode: _pin.text.trim(),
      isDefault: _isDefault,
    );
    try {
      await context.read<AddressProvider>().save(address);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.existing == null
              ? 'Add Address'
              : 'Edit Address')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(spacing: 8, children: [
              for (final l in ['Home', 'Work', 'Other'])
                ChoiceChip(
                  label: Text(l),
                  selected: _label == l,
                  onSelected: (_) => setState(() => _label = l),
                ),
            ]),
            const SizedBox(height: 14),
            _field(_name, 'Full name', Icons.person_outline,
                required: true),
            _field(_phone, 'Phone (10 digits)', Icons.phone_outlined,
                keyboard: TextInputType.phone,
                validator: (v) =>
                    (v == null || v.replaceAll(RegExp(r'\D'), '').length != 10)
                        ? 'Enter a valid 10-digit number'
                        : null),
            _field(_house, 'House / flat no.', Icons.home_outlined,
                required: true),
            _field(_street, 'Street / area', Icons.signpost_outlined,
                required: true),
            _field(_landmark, 'Landmark (optional)',
                Icons.place_outlined),
            Row(children: [
              Expanded(
                  child: _field(_city, 'City', Icons.location_city,
                      required: true)),
              const SizedBox(width: 10),
              Expanded(
                  child: _field(_state, 'State', Icons.map_outlined,
                      required: true)),
            ]),
            _field(_pin, 'PIN code', Icons.pin_drop_outlined,
                keyboard: TextInputType.number,
                validator: (v) =>
                    (v == null || v.length != 6)
                        ? 'Enter a 6-digit PIN'
                        : null),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Set as default address',
                  style: TextStyle(fontSize: 14)),
              value: _isDefault,
              onChanged: (v) => setState(() => _isDefault = v),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Save Address'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon,
      {bool required = false,
      TextInputType? keyboard,
      String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          isDense: true,
        ),
        validator: validator ??
            (required
                ? (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null
                : null),
      ),
    );
  }
}
