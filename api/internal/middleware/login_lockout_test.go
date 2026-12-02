package middleware

import "testing"

func TestLoginLockoutAfterRepeatedFailures(t *testing.T) {
	email := "lockout-test@example.com"
	ClearLoginFailures(email)
	for i := 0; i < loginMaxFailures; i++ {
		if IsLoginLocked(email) {
			t.Fatalf("terkunci terlalu cepat pada kegagalan ke-%d", i)
		}
		RecordLoginFailure(email)
	}
	if !IsLoginLocked(email) {
		t.Fatal("akun seharusnya terkunci setelah batas kegagalan")
	}
	if IsLoginLocked("LOCKOUT-TEST@example.com ") != true {
		t.Fatal("kunci harus tidak peka huruf besar dan spasi")
	}
	ClearLoginFailures(email)
	if IsLoginLocked(email) {
		t.Fatal("kunci harus hilang setelah login berhasil")
	}
}
