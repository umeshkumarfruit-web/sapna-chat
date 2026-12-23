import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/search_field.dart';
import '../data/countries.dart';

Future<Country?> showCountryPicker(BuildContext context, Country selected) =>
    showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CountryPicker(selected: selected),
    );

class _CountryPicker extends StatefulWidget {
  const _CountryPicker({required this.selected});

  final Country selected;

  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<_CountryPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = countries.where((c) => c.matches(_query)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: SearchField(
                hint: 'Search country or code',
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No country matches that search.'))
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (_, i) {
                        final country = matches[i];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 24,
                          ),
                          selected: country.iso == widget.selected.iso,
                          selectedTileColor: context.palette.tint,
                          leading: ExcludeSemantics(
                            child: Text(
                              country.flag,
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                          title: Text(country.name),
                          trailing: Text(
                            '+${country.dialCode}',
                            style: context.text.bodyMedium,
                          ),
                          onTap: () => Navigator.pop(context, country),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
