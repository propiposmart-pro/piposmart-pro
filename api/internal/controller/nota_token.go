package controller

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"strings"

	"piposmart/internal/config"
)

// Token nota publik: "<base64url(trxID)>.<base64url(HMAC-SHA256)>".
// Tanpa tanda tangan yang valid, ID transaksi tidak bisa dipakai untuk
// membuka nota publik. Link lama (base64 polos tanpa ".") masih dibaca,
// tetapi hanya menampilkan total dan tanggal, tanpa data pelanggan.
var notaTokenEnc = base64.RawURLEncoding

func notaSignature(trxID string) []byte {
	mac := hmac.New(sha256.New, config.JWTSecret)
	mac.Write([]byte("nota-link:" + trxID))
	return mac.Sum(nil)[:16]
}

// NotaTokenFor membuat token nota yang ditandatangani server.
func NotaTokenFor(trxID string) string {
	return notaTokenEnc.EncodeToString([]byte(trxID)) + "." + notaTokenEnc.EncodeToString(notaSignature(trxID))
}

// VerifyNotaToken mengembalikan ID transaksi bila tanda tangan valid.
func VerifyNotaToken(token string) (string, bool) {
	parts := strings.Split(token, ".")
	if len(parts) != 2 {
		return "", false
	}
	idBytes, err := notaTokenEnc.DecodeString(parts[0])
	if err != nil {
		return "", false
	}
	sig, err := notaTokenEnc.DecodeString(parts[1])
	if err != nil {
		return "", false
	}
	trxID := string(idBytes)
	if !hmac.Equal(sig, notaSignature(trxID)) {
		return "", false
	}
	return trxID, true
}
