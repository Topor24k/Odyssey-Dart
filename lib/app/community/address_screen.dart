import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../data/ph_places.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/ui.dart';

/// Where you live, step by step: country, region, province, city or
/// municipality, barangay, then street. Choosing one opens the next, with
/// only the places inside it. Null if you back out.
Future<Address?> pickAddress(BuildContext context, Address initial) =>
    Navigator.of(context).push<Address>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AddressScreen(initial: initial),
      ),
    );

const _countries = [
  'Philippines',
  'Australia',
  'Brunei',
  'Cambodia',
  'Canada',
  'China',
  'Hong Kong',
  'India',
  'Indonesia',
  'Japan',
  'Kuwait',
  'Laos',
  'Malaysia',
  'Myanmar',
  'New Zealand',
  'Qatar',
  'Saudi Arabia',
  'Singapore',
  'South Korea',
  'Taiwan',
  'Thailand',
  'United Arab Emirates',
  'United Kingdom',
  'United States',
  'Vietnam',
  'Another country',
];

class AddressScreen extends StatefulWidget {
  const AddressScreen({super.key, required this.initial});

  final Address initial;

  @override
  State<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends State<AddressScreen> {
  PhPlaces? _ph;
  late Address _a = widget.initial;
  String? _regionCode;

  /// '' means the city belongs to the region directly (no province).
  String? _provinceCode;
  String? _cityCode;
  late final _street = TextEditingController(text: widget.initial.street);
  late final _otherCountry = TextEditingController(
    text: _countries.contains(widget.initial.country)
        ? ''
        : widget.initial.country,
  );
  late final _otherProvince = TextEditingController(
    text: widget.initial.province,
  );
  late final _otherCity = TextEditingController(text: widget.initial.city);
  final _streetFocus = FocusNode();

  bool get _ph1 => _a.inPhilippines;

  @override
  void initState() {
    super.initState();
    PhPlaces.load().then((ph) {
      if (!mounted) return;
      setState(() {
        _ph = ph;
        _findCodes();
      });
    });
  }

  @override
  void dispose() {
    _street.dispose();
    _otherCountry.dispose();
    _otherProvince.dispose();
    _otherCity.dispose();
    _streetFocus.dispose();
    super.dispose();
  }

  /// Picks up where a saved address left off.
  void _findCodes() {
    final ph = _ph!;
    _regionCode = ph.regions
        .where((r) => r.name == _a.region)
        .firstOrNull
        ?.code;
    if (_regionCode == null) return;
    if (_a.province.isEmpty) {
      _provinceCode = _a.city.isEmpty ? null : '';
    } else {
      _provinceCode = ph
          .provincesIn(_regionCode!)
          .where((p) => p.name == _a.province)
          .firstOrNull
          ?.code;
    }
    if (_provinceCode == null) return;
    _cityCode = ph
        .citiesIn(
          regionCode: _regionCode!,
          provinceCode: _provinceCode!.isEmpty ? null : _provinceCode,
        )
        .where((c) => c.name == _a.city)
        .firstOrNull
        ?.code;
  }

  Future<void> _chooseCountry() async {
    final picked = await _choose('Country', [
      for (final c in _countries) PhPlace(c, c),
    ], hint: 'Search e.g. Philippines');
    if (picked == null) return;
    setState(() {
      _a = Address(
        country: picked.name == 'Another country'
            ? _otherCountry.text.trim()
            : picked.name,
        street: _street.text,
      );
      if (picked.name == 'Another country') _a = _a.copyWith(country: '');
      _regionCode = _provinceCode = _cityCode = null;
    });
    if (_ph1) await _chooseRegion();
  }

  Future<void> _chooseRegion() async {
    final ph = _ph;
    if (ph == null) return;
    final r = await _choose(
      'Region',
      ph.regions,
      hint: 'Search e.g. CALABARZON',
    );
    if (r == null) return;
    setState(() {
      _regionCode = r.code;
      _provinceCode = _cityCode = null;
      _a = _a.copyWith(region: r.name, province: '', city: '', barangay: '');
    });
    // NCR has no provinces: go straight to its cities.
    if (ph.provincesIn(r.code).isEmpty) {
      setState(() => _provinceCode = '');
      await _chooseCity();
    } else {
      await _chooseProvince();
    }
  }

  Future<void> _chooseProvince() async {
    final ph = _ph;
    if (ph == null || _regionCode == null) return;
    final options = [
      ...ph.provincesIn(_regionCode!),
      if (ph.regionHasDirectCities(_regionCode!))
        const PhPlace('', 'Independent city (no province)'),
    ];
    final p = await _choose('Province', options, hint: 'Search e.g. Batangas');
    if (p == null) return;
    setState(() {
      _provinceCode = p.code;
      _cityCode = null;
      _a = _a.copyWith(
        province: p.code.isEmpty ? '' : p.name,
        city: '',
        barangay: '',
      );
    });
    await _chooseCity();
  }

  Future<void> _chooseCity() async {
    final ph = _ph;
    if (ph == null || _regionCode == null || _provinceCode == null) return;
    final c = await _choose(
      'City or municipality',
      ph.citiesIn(
        regionCode: _regionCode!,
        provinceCode: _provinceCode!.isEmpty ? null : _provinceCode,
      ),
      hint: 'Search e.g. Lipa City',
    );
    if (c == null) return;
    setState(() {
      _cityCode = c.code;
      _a = _a.copyWith(city: c.name, barangay: '');
    });
    await _chooseBarangay();
  }

  Future<void> _chooseBarangay() async {
    final ph = _ph;
    if (ph == null || _cityCode == null) return;
    final b = await _choose('Barangay', [
      for (final n in ph.barangaysIn(_cityCode!)) PhPlace(n, n),
    ], hint: 'Search e.g. San Isidro');
    if (b == null) return;
    setState(() => _a = _a.copyWith(barangay: b.name));
    _streetFocus.requestFocus();
  }

  /// A searchable list in a tall sheet.
  Future<PhPlace?> _choose(
    String title,
    List<PhPlace> items, {
    required String hint,
  }) {
    return showModalBottomSheet<PhPlace>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => _ChoiceSheet(title: title, items: items, hint: hint),
    );
  }

  void _save() {
    HapticFeedback.mediumImpact();
    final street = _street.text.trim();
    final result = _ph1
        ? _a.copyWith(street: street)
        : Address(
            country: _a.country.isEmpty
                ? _otherCountry.text.trim()
                : _a.country,
            province: _otherProvince.text.trim(),
            city: _otherCity.text.trim(),
            street: street,
          );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ph != null;
    final other = !_ph1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Your location',
          style: OdysseyType.display(20, weight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          AppSpace.s,
          AppSpace.screen,
          AppSpace.section,
        ),
        children: [
          Text(
            'Only your city and province appear on your profile. Your '
            'barangay and street stay private.',
            style: OdysseyType.sans(14, color: AppColors.muted, height: 1.45),
          ),
          const SizedBox(height: AppSpace.l),
          _PickRow(
            label: 'Country',
            value: _a.country.isEmpty ? 'Another country' : _a.country,
            onTap: _chooseCountry,
          ),
          if (other) ...[
            if (_a.country.isEmpty) ...[
              SoftField(
                controller: _otherCountry,
                label: 'Country name',
                hint: 'e.g. Canada',
              ),
              const SizedBox(height: AppSpace.m),
            ],
            SoftField(
              controller: _otherProvince,
              label: 'State / Province',
              hint: 'e.g. Ontario',
            ),
            const SizedBox(height: AppSpace.m),
            SoftField(
              controller: _otherCity,
              label: 'City',
              hint: 'e.g. Toronto',
            ),
            const SizedBox(height: AppSpace.m),
          ] else ...[
            _PickRow(
              label: 'Region',
              value: _a.region,
              placeholder: ready ? 'Choose a region' : 'Loading places…',
              enabled: ready,
              onTap: _chooseRegion,
            ),
            _PickRow(
              label: 'Province',
              value: _provinceCode == ''
                  ? 'Independent city (no province)'
                  : _a.province,
              placeholder: 'Choose a province',
              enabled:
                  ready &&
                  _regionCode != null &&
                  (_ph?.provincesIn(_regionCode!).isNotEmpty ?? false),
              onTap: _chooseProvince,
            ),
            _PickRow(
              label: 'City / Municipality',
              value: _a.city,
              placeholder: 'Choose a city or municipality',
              enabled: ready && _provinceCode != null,
              onTap: _chooseCity,
            ),
            _PickRow(
              label: 'Barangay',
              value: _a.barangay,
              placeholder: 'Choose a barangay',
              enabled: ready && _cityCode != null,
              onTap: _chooseBarangay,
            ),
          ],
          TextField(
            controller: _street,
            focusNode: _streetFocus,
            textCapitalization: TextCapitalization.words,
            style: OdysseyType.sans(15),
            decoration: InputDecoration(
              labelText: 'Street / Purok / Subdivision / Lot & Block',
              hintText: 'e.g. Purok 3, Lot 12 Block 5, Villa Verde Subd.',
              hintStyle: OdysseyType.sans(15, color: AppColors.muted),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: BorderSide(color: AppColors.input),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: BorderSide(color: AppColors.input),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.l),
          if (!_a.isEmpty || _street.text.isNotEmpty)
            Text(
              'On your profile: ${_ph1 ? _a.publicLabel : [_otherCity.text, _otherProvince.text, _a.country].where((p) => p.trim().isNotEmpty).join(', ')}',
              style: OdysseyType.sans(14, color: AppColors.body),
            ),
        ],
      ),
      bottomNavigationBar: BottomAction(
        child: AppButton(label: 'Use this location', onPressed: _save),
      ),
    );
  }
}

/// A field that opens a list: label above, choice (or placeholder) inside.
class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.placeholder = '',
    this.enabled = true,
  });

  final String label;
  final String value;
  final String placeholder;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = value.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                label,
                style: OdysseyType.sans(
                  13,
                  color: AppColors.muted,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                side: BorderSide(color: AppColors.input),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.input),
                onTap: enabled ? onTap : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          empty ? placeholder : value,
                          style: OdysseyType.sans(
                            15,
                            color: empty
                                ? AppColors.muted
                                : AppColors.foreground,
                          ),
                        ),
                      ),
                      Icon(Icons.expand_more_rounded, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceSheet extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.items,
    required this.hint,
  });

  final String title;
  final List<PhPlace> items;
  final String hint;

  @override
  State<_ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<_ChoiceSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final shown = q.isEmpty
        ? widget.items
        : widget.items.where((i) => i.name.toLowerCase().contains(q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                0,
                AppSpace.screen,
                AppSpace.s,
              ),
              child: Text(
                widget.title,
                style: OdysseyType.display(24, weight: FontWeight.w700),
              ),
            ),
            if (widget.items.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  0,
                  AppSpace.screen,
                  AppSpace.s,
                ),
                child: SoftField(
                  controller: _search,
                  hint: widget.hint,
                  icon: Icons.search_rounded,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        'No matches',
                        style: OdysseyType.sans(15, color: AppColors.muted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) => ListTile(
                        title: Text(shown[i].name, style: OdysseyType.sans(15)),
                        onTap: () => Navigator.of(context).pop(shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
