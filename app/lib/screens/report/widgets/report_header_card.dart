import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/api_client.dart';
import '../../../providers/app_provider.dart';

class ReportHeaderCard extends StatelessWidget {
  const ReportHeaderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final outlet = context.watch<AppProvider>().outlet;
    final String outletName = outlet?.nama ?? "Piposmart Pro Laundry";
    final String outletAddress = outlet?.alamat ?? "Alamat belum diatur";
    final String? imageUrl = outlet?.gambar;

    return Column(
      children: [
        // Card Profil Outlet
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: AppDecorations.card(radius: 14, shadow: AppShadows.card),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Gambar Outlet Dinamis
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppPalette.primaryPale,
                  borderRadius: BorderRadius.circular(12),
                  image: imageUrl != null
                      ? DecorationImage(
                          image: CachedNetworkImageProvider(
                            ApiClient.resolveImageVariantUrl(
                              imageUrl,
                              width: 320,
                            ),
                          ),
                          fit: BoxFit.cover,
                        )
                      : const DecorationImage(
                          image: AssetImage(
                            'assets/asset_piposmartPro/logos/Refined_Piposmart_Pro_red_monogram.png',
                          ),
                          fit: BoxFit.contain,
                        ),
                ),
              ),
              const SizedBox(width: 12),

              // Nama & Greeting
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outletName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      "Semoga cucian hari ini lancar terus.",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w600,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Alamat outlet: ikon dan teks sejajar di tengah
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 13,
                          color: AppPalette.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            outletAddress,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
