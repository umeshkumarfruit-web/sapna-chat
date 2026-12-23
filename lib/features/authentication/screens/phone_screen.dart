import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/preview_note.dart';
import '../data/countries.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/country_picker.dart';
import '../widgets/submit_state.dart';

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> with SubmitState {
  final _phone = TextEditingController();
  Country _country = countries.first;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickCountry() async {
    final country = await showCountryPicker(context, _country);
    if (country != null && mounted) setState(() => _country = country);
  }

  void _continue() => submit(
    () => context.push(
      AppRoutes.otp,
      extra: '+${_country.dialCode} ${_phone.text.trim()}',
    ),
  );

  @override
  Widget build(BuildContext context) => AuthScaffold(
    canGoBack: true,
    title: 'Your mobile number',
    message: 'Friends use it to find you. We confirm it with a one-time code.',
    children: [
      Form(
        key: formKey,
        autovalidateMode: validateMode,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Semantics(
              button: true,
              label: 'Country code, ${_country.name} +${_country.dialCode}',
              excludeSemantics: true,
              child: Material(
                color: context.palette.field,
                borderRadius: BorderRadius.circular(AppRadius.md),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _pickCountry,
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    child: Row(
                      spacing: 7,
                      children: [
                        Text(
                          _country.flag,
                          style: const TextStyle(fontSize: 21),
                        ),
                        Text(
                          '+${_country.dialCode}',
                          style: context.text.titleMedium,
                        ),
                        const Icon(Icons.expand_more_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: TextFormField(
                controller: _phone,
                autofocus: true,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_country.max),
                ],
                validator: (v) => Validators.phone(
                  v,
                  minLength: _country.min,
                  maxLength: _country.max,
                ),
                onFieldSubmitted: (_) => _continue(),
                decoration: const InputDecoration(labelText: 'Mobile number'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.lg),
      const PreviewNote(
        'Preview: no SMS is sent and your number is not stored anywhere.',
      ),
      const SizedBox(height: AppSpace.xl),
      AppButton(
        label: 'Continue',
        isLoading: isSubmitting,
        onPressed: _continue,
      ),
    ],
  );
}
