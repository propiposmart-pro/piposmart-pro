package notifier

import "testing"

func TestNormalizedNotificationPayloadTargets(t *testing.T) {
	tests := []struct {
		name     string
		category string
		payload  map[string]interface{}
		want     string
	}{
		{name: "membership category", category: "MEMBERSHIP", payload: map[string]interface{}{}, want: "membership"},
		{name: "unknown category", category: "SISTEM", payload: map[string]interface{}{}, want: "notification_detail"},
		{name: "activation action", category: "SISTEM", payload: map[string]interface{}{"action": "aktivasi_pro"}, want: "membership"},
		{name: "explicit target wins", category: "SISTEM", payload: map[string]interface{}{"target": "report_dashboard"}, want: "report_dashboard"},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			result := normalizedNotificationPayload(test.category, "NOTIF-1", test.payload)
			if got := result["target"]; got != test.want {
				t.Fatalf("target = %v, want %s", got, test.want)
			}
			if result["master_id"] != "NOTIF-1" {
				t.Fatalf("master_id was not normalized")
			}
			if result["schema_version"] != notificationSchemaVersion {
				t.Fatalf("schema_version was not normalized")
			}
		})
	}
}
