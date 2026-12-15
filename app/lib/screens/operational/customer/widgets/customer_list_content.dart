part of '../customer_list_screen.dart';

extension _CustomerListContent on _CustomerListScreenState {
  Widget _buildList(
    List<Customer> filteredCustomers,
    CustomerProvider provider,
  ) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 184),
      itemCount: filteredCustomers.length + (provider.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= filteredCustomers.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final customer = filteredCustomers[index];
        final selected = _selectedCustomerIds.contains(customer.id);
        final birthdayDays = _daysUntilBirthday(customer);
        final canSendGreeting =
            birthdayDays != null && birthdayDays >= 0 && birthdayDays <= 3;

        return Container(
          margin: const EdgeInsets.only(bottom: 18),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1EC) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppPalette.primary : const Color(0xFFEEF0F4),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _selectionMode
                  ? _toggleCustomerSelection(customer.id)
                  : _showCustomerPreview(customer, provider),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ClipOval(
                          child: Image.asset(
                            customerAvatarAsset(customer.gender),
                            width: 58,
                            height: 58,
                            fit: BoxFit.cover,
                            cacheWidth: 92,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (customer.kode.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppPalette.primarySoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '#${customer.kode}',
                                    style: const TextStyle(
                                      color: AppPalette.primary,
                                      fontSize: 11,
                                      fontWeight: AppFont.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                customer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: AppPalette.ink,
                                  fontWeight: AppFont.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                customer.phone.trim().isEmpty
                                    ? 'No. WA belum diisi'
                                    : formatPhoneNumber(customer.phone),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppPalette.muted,
                                  fontSize: 13,
                                ),
                              ),
                              if (!_selectionMode &&
                                  (_hasBirthdayFilter || canSendGreeting)) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Text(
                                      '🎂',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        birthdayDays == 0
                                            ? 'Ulang tahun hari ini'
                                            : birthdayDays == 1
                                            ? 'Ulang tahun besok'
                                            : birthdayDays != null &&
                                                  birthdayDays <= 7
                                            ? 'Ulang tahun $birthdayDays hari lagi'
                                            : customer.birthDate == null
                                            ? '-'
                                            : DateFormat(
                                                'd MMMM',
                                                'id_ID',
                                              ).format(customer.birthDate!),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFFE87924),
                                          fontSize: 11,
                                          fontWeight: AppFont.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (canSendGreeting) ...[
                                  const SizedBox(height: 6),
                                  GestureDetector(
                                    onTap: () =>
                                        _sendBirthdayGreeting(customer),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F7EF),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: const Text(
                                        'Kirim ucapan',
                                        style: TextStyle(
                                          color: Color(0xFF159447),
                                          fontSize: 11,
                                          fontWeight: AppFont.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_selectionMode)
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: selected
                                ? AppPalette.primary
                                : const Color(0xFFD7DEE5),
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                customer.hasDeposit
                                    ? customer.depositSummary
                                    : 'Rp 0',
                                style: const TextStyle(
                                  color: AppPalette.ink,
                                  fontSize: 15,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Saldo deposit',
                                style: TextStyle(
                                  color: AppPalette.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _outlineAction(
                            label: 'Lihat Deposit',
                            icon: Icons.account_balance_wallet_outlined,
                            onTap: () =>
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CustomerDepositScreen(
                                      customer: customer,
                                    ),
                                  ),
                                ).then((_) {
                                  if (context.mounted) {
                                    context
                                        .read<CustomerProvider>()
                                        .fetchCustomers();
                                  }
                                }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _outlineAction(
                            label: 'Lihat Detail',
                            icon: Icons.person_outline_rounded,
                            onTap: () =>
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CustomerDetailScreen(
                                      customer: customer,
                                    ),
                                  ),
                                ).then((_) {
                                  if (context.mounted) {
                                    context
                                        .read<CustomerProvider>()
                                        .fetchCustomers();
                                  }
                                }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget _outlineAction({
  required String label,
  required IconData icon,
  required VoidCallback onTap,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.primary, width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: AppPalette.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppPalette.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}
