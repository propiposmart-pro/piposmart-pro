package service

import (
	"testing"
	"time"
)

func resetRegistrationOTP() {
	registrationCodes.Lock()
	registrationCodes.entries = map[string]registrationCode{}
	registrationCodes.ips = map[string]ipQuota{}
	registrationCodes.Unlock()
}

func seedCode(email, code string, attempts int) {
	registrationCodes.Lock()
	registrationCodes.entries[email] = registrationCode{
		code: code, issued: time.Now(), windowStart: time.Now(), attempts: attempts,
	}
	registrationCodes.Unlock()
}

func TestVerifyRegistrationEmailOTPLocksAfterMaxAttempts(t *testing.T) {
	resetRegistrationOTP()
	seedCode("a@x.id", "1234", 0)
	for i := 0; i < registrationOTPMaxAttempts; i++ {
		if VerifyRegistrationEmailOTP("a@x.id", "0000") {
			t.Fatal("wrong code accepted")
		}
	}
	if VerifyRegistrationEmailOTP("a@x.id", "1234") {
		t.Fatal("correct code accepted after attempts exhausted")
	}
}

func TestVerifyRegistrationEmailOTPSingleUse(t *testing.T) {
	resetRegistrationOTP()
	seedCode("b@x.id", "4321", 0)
	if !VerifyRegistrationEmailOTP("b@x.id", "4321") {
		t.Fatal("correct code rejected")
	}
	if VerifyRegistrationEmailOTP("b@x.id", "4321") {
		t.Fatal("code reused")
	}
}

func TestSendRegistrationEmailOTPKeepsAttemptsAcrossResend(t *testing.T) {
	resetRegistrationOTP()
	registrationCodes.Lock()
	registrationCodes.entries["c@x.id"] = registrationCode{
		issued:      time.Now().Add(-time.Minute),
		windowStart: time.Now().Add(-time.Minute),
		attempts:    registrationOTPMaxAttempts,
	}
	registrationCodes.Unlock()
	if err := SendRegistrationEmailOTP("c@x.id", "1.1.1.1"); err != ErrRegistrationOTPLocked {
		t.Fatalf("want ErrRegistrationOTPLocked, got %v", err)
	}
}

func TestSendRegistrationEmailOTPPerIPLimit(t *testing.T) {
	resetRegistrationOTP()
	registrationCodes.Lock()
	registrationCodes.ips["2.2.2.2"] = ipQuota{windowStart: time.Now(), sends: registrationIPMaxSends}
	registrationCodes.Unlock()
	if err := SendRegistrationEmailOTP("d@x.id", "2.2.2.2"); err != ErrRegistrationOTPIPLimit {
		t.Fatalf("want ErrRegistrationOTPIPLimit, got %v", err)
	}
}
