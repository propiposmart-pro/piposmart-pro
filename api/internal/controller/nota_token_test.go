package controller

import "testing"

func TestNotaTokenRoundTrip(t *testing.T) {
	tok := NotaTokenFor("TRX/3.001/202612030001")
	id, ok := VerifyNotaToken(tok)
	if !ok || id != "TRX/3.001/202612030001" {
		t.Fatalf("token valid ditolak: ok=%v id=%q", ok, id)
	}
}

func TestNotaTokenRejectsTamperedAndLegacy(t *testing.T) {
	tok := NotaTokenFor("TRX/3.001/202612030001")
	if _, ok := VerifyNotaToken(tok[:len(tok)-2] + "AA"); ok {
		t.Fatal("tanda tangan rusak diterima")
	}
	if _, ok := VerifyNotaToken("VFJYLzMuMDAxLzIwMjYxMjAzMDAwMDE"); ok {
		t.Fatal("link lama diterima sebagai token valid")
	}
}
