package admin

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"piposmart/internal/model"
	"strings"

	"gorm.io/gorm"
)

const (
	LegalTypeTerms   = "TERMS"
	LegalTypePrivacy = "PRIVACY"
)

type AdminLegalDocumentService interface {
	SeedDefaults() error
	GetAll() ([]model.LegalDocument, error)
	GetByType(docType string) (model.LegalDocument, error)
	Upsert(docType string, data model.LegalDocument) (model.LegalDocument, error)
}

type adminLegalDocumentService struct {
	db *gorm.DB
}

func NewAdminLegalDocumentService(db *gorm.DB) AdminLegalDocumentService {
	return &adminLegalDocumentService{db: db}
}

func normalizeLegalType(docType string) string {
	return strings.ToUpper(strings.TrimSpace(docType))
}

func isAllowedLegalType(docType string) bool {
	return docType == LegalTypeTerms || docType == LegalTypePrivacy
}

func defaultLegalDocuments() []model.LegalDocument {
	return []model.LegalDocument{
		{
			Type:           LegalTypeTerms,
			Title:          "Syarat & Ketentuan",
			EffectiveLabel: "Terakhir diperbarui: 1 Desember 2026",
			Body: `## Syarat dan Ketentuan Penggunaan Layanan Aplikasi Piposmart Laundry
Syarat dan Ketentuan Penggunaan Layanan Piposmart Laundry (“Syarat dan Ketentuan”) ini adalah perjanjian antara pengguna (“Anda”) dengan PT Piposmart Digital Indonesia (“Kami”), sebuah perseroan terbatas yang didirikan dan beroperasi secara sah berdasarkan hukum negara Republik Indonesia dan berdomisili di Batam, Kepulauan Riau, Indonesia.

Dengan mendaftar dan/atau menggunakan Layanan, maka Anda dianggap telah membaca, mengerti, memahami, dan menyetujui semua isi dalam Syarat & Ketentuan ini.

## Hak Kekayaan Intelektual
a. Hak paten, merek dagang, hak cipta (termasuk hak dalam perangkat lunak), nama dagang, nama domain internet, topografi, hak desain, hak moral, hak-hak dalam basis data, rahasia dagang, cara penggunaan, dan informasi rahasia lainnya.
b. Hak berdasarkan lisensi, persetujuan, perintah, peraturan perundang-undangan, atau berdasarkan apa pun sehubungan dengan poin a di atas.

## Kebijakan Layanan
Akses dan penggunaan Layanan oleh Anda akan tunduk pada ketentuan dalam Syarat dan Ketentuan ini, Ketentuan Penggunaan Piposmart Laundry, dan Kebijakan Privasi.

Anda sepakat untuk melakukan kerja sama dengan Kami terkait penggunaan Layanan pada seluruh atau sebagian outlet yang dimiliki, dikelola, dan didaftarkan oleh Anda pada Piposmart Laundry.

## Layanan yang Disediakan
Kami menyediakan Layanan sebagaimana adanya dan Anda menanggung sepenuhnya risiko yang mungkin terjadi sebagai akibat dari penggunaan Layanan. Kami akan memberikan informasi atas seluruh permasalahan teknis yang terjadi sehubungan dengan Layanan. Kami tidak menjamin bahwa:

• Layanan akan memenuhi kebutuhan khusus Anda.
• Layanan tidak akan memiliki gangguan, cepat, aman, dan/atau bebas dari kekeliruan.
• Layanan akan akurat dan dapat diandalkan.
• Layanan akan memenuhi ekspektasi Anda.
• Segala kekeliruan dalam Layanan akan diperbaiki dalam waktu yang singkat.

## Membership Akun
Harga barang yang terdapat dalam Layanan adalah harga yang ditetapkan oleh Anda. Anda dilarang memanipulasi harga barang dengan cara apa pun.

## Masa Berlaku
Syarat dan Ketentuan ini berlaku sejak tanggal Anda memberikan persetujuan dan berlangsung secara terus-menerus selama Anda menggunakan Layanan (“Masa Berlaku”).

## Komisi
Kami tidak mengenakan komisi untuk transaksi yang dilakukan melalui Layanan, kecuali apabila Anda menggunakan fitur atau layanan tertentu yang dikenakan biaya layanan. Apabila di kemudian hari akan diberlakukan sistem komisi dalam transaksi melalui Layanan, maka Kami akan melakukan pemberitahuan kepada Anda sebelum pemberlakuan komisi tersebut.

## Kerahasiaan
Anda sepakat bahwa pertukaran informasi yang muncul karena Syarat dan Ketentuan ini dikategorikan sebagai informasi rahasia dan untuk itu Anda sepakat untuk saling menjaga kerahasiaan informasi tersebut, kecuali telah mendapatkan izin tertulis dari Kami dan/atau informasi tersebut telah berlaku dan diketahui secara umum atau telah disepakati dalam Syarat dan Ketentuan ini.

## Pengakhiran Syarat dan Ketentuan
Akses dan penggunaan Syarat dan Ketentuan ini berakhir jika terdapat salah satu dari kejadian-kejadian sebagai berikut:

• Berakhirnya Masa Berlaku.
• Anda tidak memperpanjang penggunaan Layanan Piposmart Laundry.

## Cara Menghubungi Kami
Anda dapat menghubungi Kami melalui surat elektronik ke support@piposmartlaundry.com. Semua korespondensi akan dicatat, direkam, atau disimpan untuk arsip Kami.

## Persetujuan
Saya telah membaca dan mengerti seluruh Syarat dan Ketentuan ini dan konsekuensinya dan dengan ini menerima setiap hak dan kewajibannya.`,
		},
		{
			Type:           LegalTypePrivacy,
			Title:          "Kebijakan Privasi",
			EffectiveLabel: "Terakhir diperbarui: 1 Desember 2026",
			Body: `## Pendahuluan
Kebijakan Privasi ini merupakan panduan dari PIPOSMART (PT Piposmart Digital Indonesia) menyimpan dan melindungi Informasi Pribadi pengguna ( dalam hal ini disebut sebagai “anda”). Kebijakan Privasi ini berlaku bagi seluruh pengguna aplikasi, situs web www.piposmartlaundry.com, pada layanan, atau produk (“Aplikasi”). Kami menggunakan data yang dikumpulkan untuk berbagai tujuan:

• Menyediakan dan memelihara Layanan.
• Memberikan layanan dan dukungan pelanggan.
• Memantau penggunaan Layanan
• Informasi Pribadi pelanggan
• Menyimpan Informasi Pribadi Anda
• Keamanan Informasi, Mendeteksi, mencegah, dan mengatasi Data Pribadi pelanggan
• Hubungi Kami

## Menyediakan dan memelihara Layanan
Kami berusaha memberikan layanan panduan terbaik untuk memfasilitasi Layanan kami ("Penyedia Layanan"), untuk menyediakan Layanan atas nama kami, untuk melakukan layanan terkait Layanan atau untuk membantu kami dalam menganalisis bagaimana Layanan kami digunakan.

Pihak kami menyimpan data security untuk kemananan Data Pribadi dan Perusahaan Anda untuk dapat berkomunikasi dengan pelanggan kami dan berkewajiban untuk tidak mengungkapkan atau menggunakannya untuk tujuan lain.


## Memberikan layanan dan dukungan pelanggan.
Kami dapat menggunakan Informasi Pribadi yang dikumpulkan untuk tujuan sebagai berikut maupun untuk tujuan lain yang diizinkan oleh peraturan perundang-undangan yang berlaku ("Tujuan"):

Jika anda adalah pengguna (pengguna akhir, misal: customer laundry), kami dapat menggunakan Informasi Pribadi anda:

• Mengidentifikasi dan mendaftarkan anda sebagai pengguna dan untuk mengadministrasikan, memverifikasi, validasi, akun anda.
• Membantu kemungkinan verifikasi apa pun yang menurut pertimbangan kami diperlukan, sebelum penyedia layanan memberikan layanan kepada anda atau sebelum kami mendaftarkan anda sebagai pengguna.
• Menyediakan fitur layanan yang di butuhkan oleh pelangggan.
• Membantu dan memfasilitasi apabila ada transaksi yang dilakukan untuk pembayaran berlangganan
• Mengolah dan menanggapi pertanyaan dan saran yang diterima dari anda sebagai feedback kami.
• Memelihara, mengembangkan, menguji, meningkatkan, dan mempersonalisasikan Aplikasi untuk memenuhi kebutuhan, dan preferensi anda sebagai pengguna.

## Memantau penggunaan Layanan
Jika anda adalah pengguna, maka memungkinkan penyedia layanan untuk melakukan atau memberikan layanan.
Jika anda adalah penyedia layanan, maka memungkinkan pengguna untuk meminta atau menerima layanan dari anda.
Jika diisyaratkan atau diotorisasikan oleh peraturan perundang-undangan yang berlaku (termasuk namun tidak terbatas pada menanggapi pertanyaan terkait regulasi, penyelidikan atau pedoman.

## Informasi Pribadi Pelanggan
Kami berhak menolak permintaan anda untuk mengakses atau untuk memperbaiki, sebagian atau semua Informasi Pribadi anda yang kami miliki atau kuasai jika diizinkan atau diperlukan berdasarkan perundang-undangan yang berlaku. Hal ini termasuk dalam keadaan di mana Informasi Pribadi tersebut dapat berisi referensi kepada orang lain atau di mana permintaan untuk akses atau permintaan untuk mengoreksi adalah untuk alasan yang kami anggap tidak relevan, tidak serius, atau menyulitkan.


## Menyimpan Informasi Pribadi Anda
Informasi Pribadi dari anda yang kami kumpulkan dapat disimpan, ditransfer, atau diolah oleh penyedia layanan pihak ketiga. Kami akan menggunakan semua upaya yang wajar untuk memastikan bahwa semua penyedia layanan pihak ketiga tersebut memberikan tingkat perlindungan yang sebanding dengan komitmen kami berdasarkan Kebijakan Privasi ini.


## Keamanan Informasi, Mendeteksi, mencegah, dan mengatasi Data Pribadi pelanggan
Kerahasiaan Informasi Pribadi anda adalah hal yang terpenting bagi kami. Kami akan memberlakukan upaya terbaik untuk melindungi dan mengamankan data dan Informasi Pribadi anda dari akses, pengumpulan, penggunaan atau pengungkapan oleh orang-orang yang tidak berwenang dan dari pengolahan yang bertentangan dengan hukum, kehilangan yang tidak disengaja, pemusnahan dan kerusakan atau risiko serupa. Namun, pengiriman informasi melalui internet tidak sepenuhnya aman. Walau kami akan berusaha sebaik mungkin untuk melindungi Informasi Pribadi anda, anda mengakui bahwa kami tidak dapat menjamin keutuhan dan keakuratan Informasi Pribadi apa pun yang anda kirimkan melalui Internet, atau menjamin bahwa Informasi Pribadi tersebut tidak akan dicegat, diakses, diungkapkan, diubah atau dihancurkan oleh pihak ketiga yang tidak berwenang, karena faktor-faktor di luar kendali kami. Anda bertanggung jawab untuk menjaga kerahasiaan detail Akun anda, termasuk kata sandi anda dan One Time Password (OTP) dengan siapapun dan harus selalu menjaga dan bertanggung jawab atas keamanan perangkat yang anda gunakan.


## Hubungi Kami
Memiliki pertanyan mengenai seputar penggunaan aplikasi piposmart anda dapat menghubungi kami dinomor yang telah kami sediakan, silahkan hubungi support@piposmartlaundry.com dan jika mengalami kendala kami memberikan fast respon dengan nomor WhatsApp yang tertera sebagai Support kami: WhatsApp 0811-773-036 semoga piposmart terus membantu para pengusaha semakin sukses dan maju.`,
		},
	}
}

// Match only the original seed so documents edited by admins are preserved.
var originalLegalBodyHashes = map[string]string{
	LegalTypeTerms:   "11e3c7be170cf3cf5ee7a211c34b5d6de0a532c974f8bb510b2a2acd7dd34334",
	LegalTypePrivacy: "4f0e49c0cea72d5a673c5a0afc278ca3e16fc26112ef3650a8b5420823d5c655",
}

func (s *adminLegalDocumentService) SeedDefaults() error {
	for _, item := range defaultLegalDocuments() {
		var existing model.LegalDocument
		err := s.db.Where("type = ?", item.Type).First(&existing).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			if err := s.db.Create(&item).Error; err != nil {
				return err
			}
			continue
		}
		if err != nil {
			return err
		}
		hash := sha256.Sum256([]byte(existing.Body))
		isOriginal := existing.EffectiveLabel == "Terakhir diperbarui: Januari 2025" &&
			hex.EncodeToString(hash[:]) == originalLegalBodyHashes[item.Type]
		isUndatedCurrent := existing.EffectiveLabel == "" && existing.Body == item.Body
		if existing.Title != item.Title || (!isOriginal && !isUndatedCurrent) {
			continue
		}
		if err := s.db.Model(&existing).
			Where("updated_at = ? AND body = ? AND title = ? AND effective_label = ?",
				existing.UpdatedAt, existing.Body, existing.Title, existing.EffectiveLabel).
			Updates(map[string]interface{}{
				"body":            item.Body,
				"effective_label": item.EffectiveLabel,
			}).Error; err != nil {
			return err
		}
	}
	return nil
}

func (s *adminLegalDocumentService) GetAll() ([]model.LegalDocument, error) {
	var items []model.LegalDocument
	err := s.db.Order("type ASC").Find(&items).Error
	return items, err
}

func (s *adminLegalDocumentService) GetByType(docType string) (model.LegalDocument, error) {
	var item model.LegalDocument
	docType = normalizeLegalType(docType)
	if !isAllowedLegalType(docType) {
		return item, errors.New("tipe dokumen legal tidak valid")
	}
	err := s.db.Where("type = ?", docType).First(&item).Error
	return item, err
}

func (s *adminLegalDocumentService) Upsert(docType string, data model.LegalDocument) (model.LegalDocument, error) {
	docType = normalizeLegalType(docType)
	if !isAllowedLegalType(docType) {
		return data, errors.New("tipe dokumen legal tidak valid")
	}
	if strings.TrimSpace(data.Title) == "" || strings.TrimSpace(data.Body) == "" {
		return data, errors.New("judul dan isi dokumen wajib diisi")
	}

	var item model.LegalDocument
	err := s.db.Where("type = ?", docType).First(&item).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		item = model.LegalDocument{
			Type:           docType,
			Title:          strings.TrimSpace(data.Title),
			EffectiveLabel: strings.TrimSpace(data.EffectiveLabel),
			Body:           strings.TrimSpace(data.Body),
		}
		if err := s.db.Create(&item).Error; err != nil {
			return item, err
		}
		return item, nil
	}
	if err != nil {
		return item, err
	}

	updates := map[string]interface{}{
		"title":           strings.TrimSpace(data.Title),
		"effective_label": strings.TrimSpace(data.EffectiveLabel),
		"body":            strings.TrimSpace(data.Body),
	}
	if err := s.db.Model(&item).Updates(updates).Error; err != nil {
		return item, err
	}
	if err := s.db.Where("type = ?", docType).First(&item).Error; err != nil {
		return item, err
	}
	return item, nil
}
