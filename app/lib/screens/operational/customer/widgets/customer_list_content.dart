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
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFF0F2F5)),
            boxShadow: AppShadows.cardSoft,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                InkWell(
                  onTap: () => _selectionMode
                      ? _toggleCustomerSelection(customer.id)
                      : _showCustomerPreview(customer, provider),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 12, 13),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFE5DD),
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Image.asset(
                              customerAvatarAsset(customer.gender),
                              fit: BoxFit.contain,
                              cacheWidth: 96,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                customer.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: AppPalette.ink,
                                  fontWeight: AppFont.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'ID #${customerDisplayId(customer)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                  fontWeight: AppFont.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                customer.phone.trim().isEmpty
                                    ? 'No. WA belum diisi'
                                    : formatPhoneNumber(customer.phone),
                                style: const TextStyle(
                                  color: AppPalette.muted,
                                  fontSize: 12,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (_selectionMode)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppPalette.primary
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? AppPalette.primary
                                    : const Color(0xFFD7DEE5),
                              ),
                            ),
                            child: Icon(
                              Icons.check_rounded,
                              color: selected
                                  ? Colors.white
                                  : Colors.transparent,
                              size: 18,
                            ),
                          )
                        else
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF5F7F9),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppPalette.muted,
                              size: 22,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!_selectionMode) ...[
                  if (_hasBirthdayFilter || canSendGreeting)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF6ED),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFFFFE0C2)),
                        ),
                        child: Row(
                          children: [
                            const Text('🎂', style: TextStyle(fontSize: 16)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                birthdayDays == 0
                                    ? 'Ulang tahun hari ini'
                                    : birthdayDays == 1
                                    ? 'Ulang tahun besok'
                                    : birthdayDays != null && birthdayDays <= 7
                                    ? 'Ulang tahun $birthdayDays hari lagi'
                                    : customer.birthDate == null
                                    ? '-'
                                    : DateFormat(
                                        'd MMMM',
                                        'id_ID',
                                      ).format(customer.birthDate!),
                                style: const TextStyle(
                                  color: Color(0xFFE87924),
                                  fontSize: 11.5,
                                  fontWeight: AppFont.w700,
                                ),
                              ),
                            ),
                            if (canSendGreeting)
                              TextButton.icon(
                                onPressed: () =>
                                    _sendBirthdayGreeting(customer),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF159447),
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Kirim Ucapan',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: AppFont.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: CustomerDepositBalancePanel(customer: customer),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  CustomerDepositScreen(customer: customer),
                            ),
                          );
                          if (context.mounted) {
                            context.read<CustomerProvider>().fetchCustomers();
                          }
                        },
                        icon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 18,
                        ),
                        label: const Text('Kelola Deposit'),
                        style: FilledButton.styleFrom(
                          foregroundColor: AppPalette.primary,
                          backgroundColor: const Color(0xFFFFF0EB),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
