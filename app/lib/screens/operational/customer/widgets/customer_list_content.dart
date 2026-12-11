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
          margin: const EdgeInsets.only(bottom: 14),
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
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Row(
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
                          Text(
                            customer.kode.isEmpty
                                ? customer.name
                                : '#${customer.kode} | ${customer.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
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
                                onTap: () => _sendBirthdayGreeting(customer),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F7EF),
                                    borderRadius: BorderRadius.circular(999),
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
                            'Rp ${NumberFormat.decimalPattern('id_ID').format(customer.depositRupiah)}',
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
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      CustomerDepositScreen(customer: customer),
                                ),
                              );
                              if (context.mounted) {
                                context
                                    .read<CustomerProvider>()
                                    .fetchCustomers();
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                gradient: _redGradient,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Kelola',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: AppFont.w700,
                                ),
                              ),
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

const LinearGradient _redGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: AppPalette.heroGradient,
);
