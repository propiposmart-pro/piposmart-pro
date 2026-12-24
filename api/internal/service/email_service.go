package service

import (
	"fmt"
	"html"
	"piposmart/internal/thirdparty/resend"
	"strings"
	"time"
)

type EmailService struct{}

func NewEmailService() *EmailService {
	return &EmailService{}
}

func (s *EmailService) SendForgotPasswordOTP(email string, otp string) (*resend.SendEmailResult, error) {
	trimmedEmail := strings.TrimSpace(email)
	if trimmedEmail == "" {
		return nil, fmt.Errorf("email tujuan wajib diisi")
	}

	subject := "Kode OTP Reset Password Piposmart Pro"
	htmlBody := fmt.Sprintf(`
<div style="font-family:Arial,sans-serif;background:#f8fafc;padding:24px;color:#0f172a">
  <div style="max-width:520px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:18px;padding:28px">
    <p style="margin:0 0 8px;font-size:12px;letter-spacing:.12em;color:#94a3b8">PIPOSMART PRO</p>
    <h1 style="margin:0 0 12px;font-size:24px;line-height:1.3">Reset Password</h1>
    <p style="margin:0 0 16px;font-size:14px;line-height:1.7;color:#475569">
      Gunakan kode OTP berikut untuk melanjutkan reset password akun Piposmart Pro Anda.
    </p>
    <div style="margin:0 0 18px;padding:18px 20px;border-radius:14px;background:#FFF7F8;border:1px solid #FFD7E0;text-align:center">
      <div style="font-size:28px;font-weight:700;letter-spacing:.28em;color:#C91C39">%s</div>
    </div>
    <p style="margin:0 0 8px;font-size:13px;line-height:1.7;color:#64748b">
      Kode berlaku selama 5 menit. Jangan bagikan kode ini kepada siapa pun.
    </p>
    <p style="margin:0;font-size:13px;line-height:1.7;color:#64748b">
      Jika Anda tidak merasa meminta reset password, abaikan email ini.
    </p>
  </div>
</div>`, html.EscapeString(otp))

	textBody := fmt.Sprintf(
		"Kode OTP reset password Piposmart Pro Anda adalah %s. Berlaku selama 5 menit. Jangan bagikan kode ini kepada siapa pun.",
		otp,
	)

	return resend.SendEmail(resend.SendEmailRequest{
		To:      trimmedEmail,
		Subject: subject,
		HTML:    htmlBody,
		Text:    textBody,
	})
}

func (s *EmailService) SendWelcomeEmail(email, ownerName, outletName string, trialDays int) (*resend.SendEmailResult, error) {
	trimmedEmail := strings.TrimSpace(email)
	if trimmedEmail == "" {
		return nil, fmt.Errorf("email tujuan wajib diisi")
	}

	safeOwner := html.EscapeString(strings.TrimSpace(ownerName))
	safeOutlet := html.EscapeString(strings.TrimSpace(outletName))
	subject := "Selamat Datang di Piposmart Pro"

	htmlBody := fmt.Sprintf(`
<div style="font-family:Arial,sans-serif;background:#f8fafc;padding:24px;color:#0f172a">
  <div style="max-width:560px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:18px;padding:28px">
    <p style="margin:0 0 8px;font-size:12px;letter-spacing:.12em;color:#94a3b8">PIPOSMART PRO</p>
    <h1 style="margin:0 0 12px;font-size:24px;line-height:1.3">Akun Anda Sudah Aktif</h1>
    <p style="margin:0 0 14px;font-size:14px;line-height:1.7;color:#475569">
      Halo %s, selamat datang di Piposmart Pro.
    </p>
    <div style="margin:0 0 18px;padding:18px 20px;border-radius:14px;background:#FFF7F8;border:1px solid #FFD7E0">
      <div style="font-size:15px;font-weight:700;color:#C91C39">%s</div>
      <div style="margin-top:6px;font-size:13px;line-height:1.6;color:#90142E">Trial %d hari dengan akses paket Pro sudah aktif untuk outlet Anda.</div>
    </div>
    <p style="margin:0;font-size:13px;line-height:1.7;color:#64748b">
      Anda sudah bisa mulai mengatur layanan, pelanggan, transaksi, dan operasional laundry langsung dari aplikasi Piposmart Pro.
    </p>
  </div>
</div>`, safeOwner, safeOutlet, trialDays)

	textBody := fmt.Sprintf(
		"Halo %s, selamat datang di Piposmart Pro. Outlet %s sudah aktif dengan trial %d hari (akses Pro).",
		strings.TrimSpace(ownerName),
		strings.TrimSpace(outletName),
		trialDays,
	)

	return resend.SendEmail(resend.SendEmailRequest{
		To:      trimmedEmail,
		Subject: subject,
		HTML:    htmlBody,
		Text:    textBody,
	})
}

func (s *EmailService) SendOwnerDailyReport(email, ownerName, outletName string, reportDate time.Time, totalTransaksi int64, penjualan, pendapatanKotor, pengeluaran float64, pesananSelesai int64) (*resend.SendEmailResult, error) {
	trimmedEmail := strings.TrimSpace(email)
	if trimmedEmail == "" {
		return nil, fmt.Errorf("email tujuan wajib diisi")
	}

	dateLabel := reportDate.Format("02 January 2006")
	subject := fmt.Sprintf("Ringkasan Harian %s - %s", strings.TrimSpace(outletName), dateLabel)
	pendapatanBersih := pendapatanKotor - pengeluaran

	row := func(label, value string, last bool) string {
		border := "border-bottom:1px solid #F0F2F5;"
		if last {
			border = ""
		}
		return fmt.Sprintf(
			`<tr><td style="padding:13px 0;%[1]s font-size:14px;color:#64748B">%[2]s</td><td align="right" style="padding:13px 0;%[1]s font-size:14px;font-weight:700;color:#1F2937">%[3]s</td></tr>`,
			border, label, value,
		)
	}
	tile := func(label, value string) string {
		return fmt.Sprintf(
			`<td width="50%%" valign="top" style="padding:6px;word-break:break-word"><div style="background:#FFF7F8;border:1px solid #FFD7E0;border-radius:14px;padding:14px"><div style="font-size:11px;color:#90142E;letter-spacing:.04em">%s</div><div style="margin-top:6px;font-size:18px;font-weight:800;color:#C91C39">%s</div></div></td>`,
			label, value,
		)
	}

	htmlBody := fmt.Sprintf(`
<div style="font-family:Arial,sans-serif;background:#F4F5F8;padding:24px;color:#1F2937">
  <div style="max-width:560px;margin:0 auto;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid #ECEEF2">
    <div style="padding:26px 28px;background:linear-gradient(135deg,#C91C39,#BA2146);color:#ffffff">
      <p style="margin:0 0 6px;font-size:11px;font-weight:700;letter-spacing:.14em">PIPOSMART PRO · RINGKASAN HARIAN</p>
      <h1 style="margin:0;font-size:22px;line-height:1.3">%[1]s</h1>
      <p style="margin:6px 0 0;font-size:13px;opacity:.9">%[2]s</p>
    </div>
    <div style="padding:24px 28px">
      <p style="margin:0 0 16px;font-size:14px;line-height:1.7;color:#475569">Halo %[3]s, berikut ringkasan operasional outlet Anda untuk <strong>%[2]s</strong>.</p>
      <table width="100%%" cellpadding="0" cellspacing="0" style="border-collapse:separate;table-layout:fixed;margin:0 0 8px">
        <tr>%[4]s%[5]s</tr>
        <tr>%[6]s%[7]s</tr>
      </table>
      <table width="100%%" cellpadding="0" cellspacing="0" style="border-collapse:collapse;margin-top:12px">
        %[8]s
        %[9]s
        %[10]s
        %[11]s
        %[12]s
        %[13]s
      </table>
      <p style="margin:22px 0 0;font-size:12px;line-height:1.6;color:#94A3B8">Email ini dikirim otomatis dari Piposmart Pro. Nominal ditampilkan dalam Rupiah.</p>
    </div>
  </div>
</div>`,
		html.EscapeString(strings.TrimSpace(outletName)),
		html.EscapeString(dateLabel),
		html.EscapeString(strings.TrimSpace(ownerName)),
		tile("Penjualan", "Rp"+formatRupiahEmail(penjualan)),
		tile("Pendapatan Kotor", "Rp"+formatRupiahEmail(pendapatanKotor)),
		tile("Pesanan Selesai", fmt.Sprintf("%d", pesananSelesai)),
		tile("Total Transaksi", fmt.Sprintf("%d", totalTransaksi)),
		row("Penjualan", "Rp"+formatRupiahEmail(penjualan), false),
		row("Pendapatan Kotor", "Rp"+formatRupiahEmail(pendapatanKotor), false),
		row("Pengeluaran", "Rp"+formatRupiahEmail(pengeluaran), false),
		row("Pendapatan Bersih", "Rp"+formatRupiahEmail(pendapatanBersih), false),
		row("Pesanan selesai", fmt.Sprintf("%d", pesananSelesai), false),
		row("Total transaksi", fmt.Sprintf("%d", totalTransaksi), true),
	)

	textBody := fmt.Sprintf(
		"Ringkasan harian %s (%s)\nPenjualan: Rp%s\nPendapatan Kotor: Rp%s\nPengeluaran: Rp%s\nPendapatan Bersih: Rp%s\nPesanan selesai: %d\nTotal Transaksi: %d",
		strings.TrimSpace(outletName),
		dateLabel,
		formatRupiahEmail(penjualan),
		formatRupiahEmail(pendapatanKotor),
		formatRupiahEmail(pengeluaran),
		formatRupiahEmail(pendapatanBersih),
		pesananSelesai,
		totalTransaksi,
	)

	return resend.SendEmail(resend.SendEmailRequest{
		To:      trimmedEmail,
		Subject: subject,
		HTML:    htmlBody,
		Text:    textBody,
	})
}

func (s *EmailService) SendLifecycleEmail(email, ownerName, outletName, title, message, ctaLabel, ctaURL string) (*resend.SendEmailResult, error) {
	trimmedEmail := strings.TrimSpace(email)
	if trimmedEmail == "" {
		return nil, fmt.Errorf("email tujuan wajib diisi")
	}

	safeOwner := html.EscapeString(strings.TrimSpace(ownerName))
	safeOutlet := html.EscapeString(strings.TrimSpace(outletName))
	safeTitle := html.EscapeString(strings.TrimSpace(title))
	safeMessage := html.EscapeString(strings.TrimSpace(message))
	safeCTA := html.EscapeString(strings.TrimSpace(ctaLabel))
	safeURL := html.EscapeString(strings.TrimSpace(ctaURL))
	if safeCTA == "" {
		safeCTA = "Buka Piposmart Pro"
	}
	if safeURL == "" {
		safeURL = "https://piposmart.example"
	}

	subject := fmt.Sprintf("%s | Piposmart Pro", strings.TrimSpace(title))
	htmlBody := fmt.Sprintf(`
<div style="font-family:Arial,sans-serif;background:#f8fafc;padding:24px;color:#0f172a">
  <div style="max-width:560px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:18px;overflow:hidden">
    <div style="padding:24px 28px;background:linear-gradient(135deg,#C91C39,#BA2146);color:#ffffff">
      <p style="margin:0 0 8px;font-size:12px;font-weight:700;letter-spacing:.12em">PIPOSMART PRO</p>
      <h1 style="margin:0;font-size:24px;line-height:1.3">%s</h1>
    </div>
    <div style="padding:28px">
      <p style="margin:0 0 12px;font-size:14px;line-height:1.7;color:#475569">Halo %s,</p>
      <p style="margin:0 0 18px;font-size:15px;line-height:1.75;color:#334155">%s</p>
      <div style="margin:0 0 22px;padding:14px 16px;border-radius:12px;background:#FFF7F8;color:#90142E;font-size:13px">
        Outlet: <strong>%s</strong>
      </div>
      <a href="%s" style="display:inline-block;padding:12px 20px;border-radius:12px;background:#C91C39;color:#ffffff;text-decoration:none;font-size:14px;font-weight:700">%s</a>
      <p style="margin:24px 0 0;font-size:12px;line-height:1.6;color:#94a3b8">Email ini dikirim otomatis berdasarkan aktivitas outlet Anda di Piposmart Pro.</p>
    </div>
  </div>
</div>`, safeTitle, safeOwner, safeMessage, safeOutlet, safeURL, safeCTA)

	textBody := fmt.Sprintf(
		"Halo %s,\n\n%s\n\nOutlet: %s\n%s: %s\n\nEmail ini dikirim otomatis berdasarkan aktivitas outlet Anda di Piposmart Pro.",
		strings.TrimSpace(ownerName), strings.TrimSpace(message), strings.TrimSpace(outletName), strings.TrimSpace(ctaLabel), strings.TrimSpace(ctaURL),
	)

	return resend.SendEmail(resend.SendEmailRequest{
		To:      trimmedEmail,
		Subject: subject,
		HTML:    htmlBody,
		Text:    textBody,
	})
}

func formatRupiahEmail(amount float64) string {
	rounded := int64(amount + 0.5)
	raw := fmt.Sprintf("%d", rounded)
	if len(raw) <= 3 {
		return raw
	}

	var parts []string
	for len(raw) > 3 {
		parts = append([]string{raw[len(raw)-3:]}, parts...)
		raw = raw[:len(raw)-3]
	}
	if raw != "" {
		parts = append([]string{raw}, parts...)
	}
	return strings.Join(parts, ".")
}
