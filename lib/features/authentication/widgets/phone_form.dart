import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/form_message.dart';
import '../data/countries.dart';
import '../providers/auth_provider.dart';
import 'country_picker.dart';
import 'submit_state.dart';

/// Country code, mobile number and the button that sends a code. Login and
/// registration share it.
class PhoneForm extends ConsumerStatefulWidget {
  const PhoneForm({
    required this.isNewAccount,
    required this.buttonLabel,
    this.canSubmit,
    super.key,
  });

  final bool isNewAccount;
  final String buttonLabel;

  /// Return false to stop, for example until the terms are accepted.
  final bool Function()? canSubmit;

  @override
  ConsumerState<PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends ConsumerState<PhoneForm> with SubmitState {
  final _phone = TextEditingController();
  Country _country = countries.first;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickCountry() async {
    final country = await showCountryPicker(context, _country);
    if (country == null || !mounted) return;
    setState(() => _country = country);
    if (hasTried) formKey.currentState?.validate();
  }

  Future<void> _send() async {
    if (!(widget.canSubmit?.call() ?? true)) {
      formKey.currentState?.validate();
      return;
    }
    final sent = await submit(
      () => ref
          .read(codeRequestProvider.notifier)
          .send(
            _country.international(_phone.text),
            isNewAccount: widget.isNewAccount,
          ),
    );
    if (!sent || !mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await context.push(AppRoutes.otp);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  onTap: isSubmitting ? null : _pickCountry,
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
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_country.max + 1),
                ],
                validator: (value) => Validators.phone(
                  _country.national(value ?? ''),
                  minLength: _country.min,
                  maxLength: _country.max,
                ),
                onChanged: (_) => clearError(),
                onFieldSubmitted: (_) => _send(),
                decoration: const InputDecoration(labelText: 'Mobile number'),
              ),
            ),
          ],
        ),
      ),
      FormMessage(submitError?.message),
      const SizedBox(height: AppSpace.lg),
      AppButton(
        label: widget.buttonLabel,
        isLoading: isSubmitting,
        onPressed: _send,
      ),
    ],
  );
}
