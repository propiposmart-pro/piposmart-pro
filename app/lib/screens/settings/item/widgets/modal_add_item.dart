// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import '../../../../../data/models/item_model.dart';
import '../../../../../providers/item_provider.dart';
import '../../../../../shared/widgets/custom_toast.dart';

class ModalAddItem extends StatefulWidget {
  final ItemLaundry? existing;
  const ModalAddItem({super.key, this.existing});

  @override
  State<ModalAddItem> createState() => _ModalAddItemState();
}

class _ModalAddItemState extends State<ModalAddItem> {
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

    final res = await context.read<ItemProvider>().saveItem(
      nama: _namaController.text.trim().toUpperCase(),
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
      title: isEdit ? 'Edit Item' : 'Tambah Item',
      children: [
        Form(
          key: _formKey,
          child: ManagementTextField(
            controller: _namaController,
            label: 'Nama item',
            hint: 'Contoh: BAJU / CELANA / SPREI',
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
