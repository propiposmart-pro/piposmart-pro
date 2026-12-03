import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import '../../../../../data/models/parfum_model.dart';
import '../../../../../providers/parfum_provider.dart';
import '../../../../../shared/widgets/custom_toast.dart';

class ModalAddParfum extends StatefulWidget {
  final Parfum? existing;
  const ModalAddParfum({super.key, this.existing});

  @override
  State<ModalAddParfum> createState() => _ModalAddParfumState();
}

class _ModalAddParfumState extends State<ModalAddParfum> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  bool _isLoading = false;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _namaController.text = widget.existing!.nama;
      _isActive = widget.existing!.status == 1;
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final res = await context.read<ParfumProvider>().saveParfum(
      nama: _namaController.text.trim(),
      id: widget.existing?.id,
      status: _isActive ? 1 : 0,
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (res['success']) {
        CustomToast.show(context, message: res['message']);
        Navigator.pop(context);
      } else {
        CustomToast.show(context, message: res['message'], isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.existing != null;
    return ManagementDialog(
      title: isEdit ? 'Edit Parfum' : 'Tambah Parfum',
      children: [
        Form(
          key: _formKey,
          child: ManagementTextField(
            controller: _namaController,
            label: 'Nama parfum',
            hint: 'Contoh: SAKURA / OCEAN FRESH',
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [UpperCaseTextFormatter()],
          ),
        ),
        if (isEdit) ...[
          const SizedBox(height: 14),
          ManagementSwitchRow(
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
          ),
        ],
        const SizedBox(height: 22),
        ManagementButton(
          label: 'Simpan',
          loading: _isLoading,
          onPressed: _handleSave,
        ),
      ],
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
