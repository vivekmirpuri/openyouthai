import 'package:app/ui/components/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../data/contact_repository.dart';
import '../../env/flavor.dart';
import '../../models/contact_model.dart';
import '../components/custom_button.dart';
import 'create_user_screen_controller.dart';

class ContactInsidePage extends ConsumerStatefulWidget {
  const ContactInsidePage({Key? key}) : super(key: key);

  @override
  ConsumerState<ContactInsidePage> createState() => _ContactInsideState();
}

class _ContactInsideState extends ConsumerState<ContactInsidePage> {
  final double verticalSeparation = 24.0;
  final double verticalSeparationMiddle = 12.0;

  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  final _titleController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  String? _validateNotEmpty(String? value) {
    return (value == null || value.trim().isEmpty) ? Strings.emptyFormfieldError : null;
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.grayLight),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: const BorderSide(color: AppColors.grayLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: const BorderSide(color: AppColors.orange, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      // ref.read, no watch: esto es un callback, no el build.
      final userStream = ref.read(createUserScreenControllerProvider.notifier).watchUser();
      final user = await userStream.firstWhere((u) => u != null);

      final contact = ContactModel(
        email: user!.email,
        name: user.name,
        surname: user.surnames,
        message: "${_titleController.text.trim()}\n\n${_messageController.text.trim()}",
      );

      await ref.read(contactRepositoryProvider).submitContact(contact);

      if (!mounted) return;
      _formKey.currentState!.reset();
      _messageController.clear();
      Future.delayed(const Duration(milliseconds: 500), () {
        context.go('/finishContactInside');
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(Strings.formSentError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(color: Colors.white),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  16,
                  80,
                  16,
                  16 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                        child: CustomTextTitle(text: Strings.contactInsideTitle, color: AppColors.black),
                      ),
                      const SizedBox(height: 10),
                      const Center(child: CustomTextSubTitle(text: Strings.contactInsideSubTitle)),
                      const SizedBox(height: 20),
                      Center(
                        child: SizedBox(
                          height: 60,
                          width: 60,
                          child: Image.asset('assets/icon_contact_inside.png', height: 60),
                        ),
                      ),
                      SizedBox(height: verticalSeparation),
                      const CustomTextSubTitle(text: Strings.contactInsideTitleForm, fontSize: 14),
                      SizedBox(height: verticalSeparationMiddle),
                      TextFormField(
                        controller: _titleController,
                        // Título + mensaje van en uno: el tope de contacts es 5000.
                        inputFormatters: [LengthLimitingTextInputFormatter(200)],
                        decoration: _inputDecoration(Strings.contactInsideTitleFormHint),
                        cursorColor: Colors.black,
                        textInputAction: TextInputAction.next,
                        validator: _validateNotEmpty,
                      ),
                      SizedBox(height: verticalSeparation),
                      const CustomTextSubTitle(text: Strings.contactInsideMessageForm, fontSize: 14),
                      SizedBox(height: verticalSeparationMiddle),
                      TextFormField(
                        controller: _messageController,
                        maxLines: 4,
                        inputFormatters: [LengthLimitingTextInputFormatter(4700)],
                        cursorColor: Colors.black,
                        textInputAction: TextInputAction.done,
                        decoration: _inputDecoration(Strings.contactInsideMessageFormHint).copyWith(
                          contentPadding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                        ),
                        validator: _validateNotEmpty,
                        onFieldSubmitted: (_) => _submitForm(),
                      ),
                      SizedBox(height: verticalSeparation),
                      Align(
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: 200,
                          child: CustomButton(
                            margin: const EdgeInsets.symmetric(vertical: 0, horizontal: 0),
                            text: Strings.contactInsideTextButton,
                            color: Colors.white,
                            onTap: () {
                              if (_formKey.currentState!.validate()) {
                                _submitForm();
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: InkWell(
              onTap: () => context.go('/profile'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      height: 40,                        width: 100,
                      child: getFlavor().name == 'dev'
                          ? Image.asset('assets/dev/logo_youthai_header.png', height: 40)
                          : Image.asset('assets/prod/logo_youthai_header.png', height: 40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
