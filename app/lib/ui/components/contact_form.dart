import 'dart:ui' show ImageFilter;

import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/contact_repository.dart';
import 'package:app/models/contact_model.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import 'custom_rounded_container.dart';

// Los topes de contacts en firestore.rules: más largo, la regla rechaza el envío.
final _hasta200 = [LengthLimitingTextInputFormatter(200)];
final _hasta5000 = [LengthLimitingTextInputFormatter(5000)];

class ContactForm extends ConsumerStatefulWidget {
  // Modo soporte técnico (E001): mismos card/validación/estilos, pero con
  // selector de categoría, sin apellidos y registrando la página de origen.
  const ContactForm({super.key, this.support = false, this.originPage});

  final bool support;
  final String? originPage;

  @override
  ConsumerState<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends ConsumerState<ContactForm> {
  final double verticalSeparation = 24.0;

  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _messageController = TextEditingController();
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    if (widget.support) {
      _prefillFromUser();
    }
  }

  // Autocompleta nombre y email del usuario logueado; los campos siguen editables
  void _prefillFromUser() {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) return;
    _emailController.text = authUser.email ?? '';
    _nameController.text = authUser.displayName ?? '';
    // El nombre real vive en Firestore (displayName suele venir vacio en cuentas email)
    ref.read(createUserScreenControllerProvider.notifier).watchUser().first.then((user) {
      if (!mounted || user == null) return;
      if (_nameController.text.isEmpty) _nameController.text = user.name;
      if (_emailController.text.isEmpty) _emailController.text = user.email;
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    _surnameController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        return isMobile? _buildMobileLayout(): _buildDesktopLayout();
      }
    );
  }

  Widget _buildMobileLayout() {
    if (widget.support) {
      return _supportCard(
        padding: const EdgeInsets.all(24.0),
        child: _buildMobileContent(),
      );
    }
    return _buildMobileContent();
  }

  // Tarjeta del soporte técnico con los círculos decorativos de fondo del
  // diseño de figma (naranja arriba-derecha, azul abajo-izquierda, al 10%).
  Widget _supportCard({required EdgeInsets padding, required Widget child}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.backgroundChat,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.orange),
      ),
      child: Stack(
        children: [
          Positioned(top: -39, right: -39, child: _decorCircle(160, const Color(0xFFFF9F5A))),
          Positioned(bottom: -40, left: -39, child: _decorCircle(240, AppColors.blueForte)),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }

  Widget _decorCircle(double size, Color color) {
    return Opacity(
      opacity: 0.10,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }

  Widget _buildMobileContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.center,
          child: SvgPicture.asset(
            "assets/image_home.svg",
            width: 100,
          ),
        ),
        SizedBox(height: verticalSeparation),
        CustomTextTitle(
          text: widget.support ? Strings.supportFormTitle : Strings.contactFormTitle,
          textAlign: TextAlign.left,
        ),
        SizedBox(height: verticalSeparation / 2),
        CustomTextSubTitle(
          text: widget.support ? Strings.supportFormDescription : Strings.contactFormDescription,
          fontSize: 16,
          textAlign: TextAlign.left,
          height: 1.6,
          maxLines: 20,
        ),
        SizedBox(height: verticalSeparation),
        Form(
          key: _formKey,
          child: _buildFormFields(isMobile: true),
        )
      ],
    );
  }

  Widget _buildDesktopLayout() {
    final content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Izquierda
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 32.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SvgPicture.asset(
                      "assets/image_home.svg",
                      width: 100,
                    ),
                    SizedBox(height: verticalSeparation),
                    CustomTextTitle(
                      text: widget.support ? Strings.supportFormTitle : Strings.contactFormTitle,
                      textAlign: TextAlign.left,
                    ),
                    SizedBox(height: verticalSeparation / 2),
                    CustomTextSubTitle(
                      text: widget.support ? Strings.supportFormDescription : Strings.contactFormDescription,
                      fontSize: 16,
                      textAlign: TextAlign.left,
                      height: 1.6,
                      maxLines: 20,
                    ),
                  ],
                ),
              ),
            ),

            // Derecha (formulario)
            Expanded(
              flex: 3,
              child: Form(
                key: _formKey,
                child: _buildFormFields(isMobile: false),
              ),
            ),
          ],
        );

    if (widget.support) {
      return _supportCard(
        padding: const EdgeInsets.all(32.0),
        child: content,
      );
    }

    return CustomRoundedContainer(
      borderRadius: BorderRadius.circular(8),
      borderColor: AppColors.orange,
      padding: const EdgeInsets.all(32.0),
      backgroundColor: AppColors.backgroundChat,
      child: content,
    );
  }

  Widget _buildFormFields({required bool isMobile}) {
    if (widget.support) {
      return _buildSupportFields(isMobile: isMobile);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _emailController,
          decoration: _inputDecoration(Strings.email),
          cursorColor: Colors.black,
          validator: _validateEmail,
        ),
        SizedBox(height: verticalSeparation),
        isMobile
            ? Column(
          children: [
            TextFormField(
              controller: _nameController,
              inputFormatters: _hasta200,
              decoration: _inputDecoration(Strings.name),
              cursorColor: Colors.black,
              validator: _validateNotEmpty,
            ),
            SizedBox(height: verticalSeparation),
            TextFormField(
              controller: _surnameController,
              inputFormatters: _hasta200,
              decoration: _inputDecoration(Strings.surnames),
              cursorColor: Colors.black,
              validator: _validateNotEmpty,
            ),
          ],
        )
            : Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _nameController,
                inputFormatters: _hasta200,
                decoration: _inputDecoration(Strings.name),
                cursorColor: Colors.black,
                validator: _validateNotEmpty,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _surnameController,
                inputFormatters: _hasta200,
                decoration: _inputDecoration(Strings.surnames),
                cursorColor: Colors.black,
                validator: _validateNotEmpty,
              ),
            ),
          ],
        ),
        SizedBox(height: verticalSeparation),
        TextFormField(
          controller: _messageController,
          inputFormatters: _hasta5000,
          maxLines: isMobile ? 2 : 4,
          cursorColor: Colors.black,
          decoration: _inputDecoration(Strings.inputMessageHint).copyWith(
            contentPadding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          ),
          validator: _validateNotEmpty,
        ),
        SizedBox(height: verticalSeparation),
        _submitButton(alignment: isMobile ? Alignment.center : Alignment.topLeft),
      ],
    );
  }

  Widget _submitButton({required Alignment alignment}) {
    return Align(
      alignment: alignment,
      child: SizedBox(
        width: 200,
        child: CustomButton(
          margin: EdgeInsets.zero,
          text: Strings.send,
          color: Colors.white,
          onTap: () {
            if (_formKey.currentState!.validate()) {
              _submitForm();
            }
          },
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 16.0, bottom: 8.0),
      child: CustomTextSubTitle(
        text: text,
        fontSize: 14,
        textAlign: TextAlign.left,
        color: Colors.black,
      ),
    );
  }

  Widget _buildSupportFields({required bool isMobile}) {
    final nameField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(Strings.name),
        TextFormField(
          controller: _nameController,
          inputFormatters: _hasta200,
          decoration: _inputDecoration(Strings.supportNameHint),
          cursorColor: Colors.black,
          validator: _validateNotEmpty,
        ),
      ],
    );
    final emailField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(Strings.email),
        TextFormField(
          controller: _emailController,
          decoration: _inputDecoration(Strings.supportEmailHint),
          cursorColor: Colors.black,
          validator: _validateEmail,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        isMobile
            ? Column(children: [nameField, SizedBox(height: verticalSeparation), emailField])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameField),
                  const SizedBox(width: 12),
                  Expanded(child: emailField),
                ],
              ),
        SizedBox(height: verticalSeparation),
        _label(Strings.supportCategoryLabel),
        DropdownButtonFormField<String>(
          value: _selectedCategory,
          icon: Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: SvgPicture.asset('assets/icon_chevron_down.svg', width: 11, height: 7),
          ),
          decoration: _inputDecoration(Strings.supportCategoryHint),
          items: Strings.supportCategories
              .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (value) => setState(() => _selectedCategory = value),
          validator: (value) => value == null ? Strings.emptyFormfieldError : null,
        ),
        SizedBox(height: verticalSeparation),
        _label(Strings.supportMessageLabel),
        TextFormField(
          controller: _messageController,
          inputFormatters: _hasta5000,
          maxLines: isMobile ? 3 : 5,
          cursorColor: Colors.black,
          decoration: _inputDecoration(Strings.supportMessageHint).copyWith(
            contentPadding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          ),
          validator: _validateNotEmpty,
        ),
        SizedBox(height: verticalSeparation),
        _submitButton(alignment: Alignment.center),
      ],
    );
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      final contact = ContactModel(
        email: _emailController.text.trim(),
        name: _nameController.text.trim(),
        surname: _surnameController.text.trim(),
        message: _messageController.text.trim(),
        category: widget.support ? _selectedCategory : null,
        originPage: widget.support ? widget.originPage : null,
      );

      ref.read(contactRepositoryProvider).submitContact(contact).then((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(Strings.formSentSuccess)),
        );
        _formKey.currentState!.reset();
        _emailController.clear();
        _nameController.clear();
        _surnameController.clear();
        _messageController.clear();
        setState(() => _selectedCategory = null);
      }).catchError((e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(Strings.formSentError)),
        );
      });
    }
  }

  InputDecoration _inputDecoration(String hint) {
    // Soporte técnico: bordes más oscuros como en figma (#7A8089)
    final borderColor = widget.support ? AppColors.grayForte : AppColors.grayLight;
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.grayLight),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: BorderSide(color: borderColor),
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

  String? _validateNotEmpty(String? value) {
    return (value == null || value.trim().isEmpty) ? Strings.emptyFormfieldError : null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return Strings.emptyFormfieldError;
    }
    final emailRegex = RegExp(r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$");
    if (!emailRegex.hasMatch(value.trim())) {
      return Strings.errorInvalidEmail;
    }
    return null;
  }
}
