package service

import (
	"encoding/json"
	"strings"
	"testing"

	"piposmart/internal/model"
)

func TestPublicConversationStateIgnoresInternalReplies(t *testing.T) {
	replies := []model.FeatureRequestReply{
		{AuthorType: "OWNER", IsPublic: true},
		{AuthorType: "ADMIN", IsPublic: false},
	}
	state, awaitingAdmin := publicConversationState(replies)
	if state != "AWAITING_ADMIN" || !awaitingAdmin {
		t.Fatalf("state = %q, awaitingAdmin = %v", state, awaitingAdmin)
	}
}

func TestPublicConversationState(t *testing.T) {
	tests := []struct {
		name          string
		replies       []model.FeatureRequestReply
		state         string
		awaitingAdmin bool
	}{
		{name: "no public reply", replies: []model.FeatureRequestReply{{AuthorType: "ADMIN", IsPublic: false}}, state: "NO_REPLY"},
		{name: "admin replied", replies: []model.FeatureRequestReply{{AuthorType: "ADMIN", IsPublic: true}}, state: "AWAITING_OWNER"},
		{name: "owner replied", replies: []model.FeatureRequestReply{{AuthorType: "ADMIN", IsPublic: true}, {AuthorType: "OWNER", IsPublic: true}}, state: "AWAITING_ADMIN", awaitingAdmin: true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			state, awaitingAdmin := publicConversationState(tt.replies)
			if state != tt.state || awaitingAdmin != tt.awaitingAdmin {
				t.Fatalf("got (%q, %v), want (%q, %v)", state, awaitingAdmin, tt.state, tt.awaitingAdmin)
			}
		})
	}
}

func TestSanitizePublicFeatureRequestRemovesInternalIdentity(t *testing.T) {
	request := sanitizePublicFeatureRequest(model.FeatureRequest{
		ID:               "request-1",
		OutletID:         "outlet-1",
		CreatorID:        "user-1",
		CreatorType:      "OWNER",
		CreatorName:      "Laundry Aman",
		ModerationReason: "internal",
		DeletedBy:        "admin-1",
		DeletionReason:   "internal",
	})
	payload, err := json.Marshal(request)
	if err != nil {
		t.Fatal(err)
	}
	text := string(payload)
	for _, field := range []string{"outlet_id", "creator_id", "creator_type", "moderation_reason", "deleted_by", "deletion_reason"} {
		if strings.Contains(text, `"`+field+`"`) {
			t.Fatalf("public payload still contains %q: %s", field, text)
		}
	}
	if !strings.Contains(text, `"creator_name":"Laundry Aman"`) {
		t.Fatalf("public creator name was removed: %s", text)
	}
}

func TestValidateOwnerReply(t *testing.T) {
	if validateOwnerReply("a") == nil {
		t.Fatal("one-character reply must be rejected")
	}
	if validateOwnerReply(strings.Repeat("a", 1501)) == nil {
		t.Fatal("reply over 1500 characters must be rejected")
	}
	if err := validateOwnerReply("Terima kasih"); err != nil {
		t.Fatalf("valid reply rejected: %v", err)
	}
}

func TestValidateOwnerReplyAccess(t *testing.T) {
	base := model.FeatureRequest{CreatorID: "owner-1", CreatorType: "OWNER", Visibility: model.FeatureRequestVisibilityPublic}
	if err := validateOwnerReplyAccess(base, "owner-1", "OWNER"); err != nil {
		t.Fatalf("owner should be allowed: %v", err)
	}
	if validateOwnerReplyAccess(base, "owner-2", "OWNER") == nil {
		t.Fatal("another user must be rejected")
	}
	archived := base
	archived.Visibility = model.FeatureRequestVisibilityArchived
	if validateOwnerReplyAccess(archived, "owner-1", "OWNER") == nil {
		t.Fatal("archived request must be rejected")
	}
	duplicate := base
	target := "request-main"
	duplicate.DuplicateOfID = &target
	if validateOwnerReplyAccess(duplicate, "owner-1", "OWNER") == nil {
		t.Fatal("merged duplicate must be rejected")
	}
}

func TestOwnerAuditPreservesActorType(t *testing.T) {
	audit := newFeatureRequestAudit("request-1", "OWNER_REPLY", "owner-1", "OWNER", "", nil)
	if audit.ActorType != "OWNER" {
		t.Fatalf("actor type = %q, want OWNER", audit.ActorType)
	}
}
