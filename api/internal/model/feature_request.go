package model

import (
	"time"

	"gorm.io/datatypes"
	"gorm.io/gorm"
)

const (
	FeatureRequestStatusSubmitted   = "SUBMITTED"
	FeatureRequestStatusUnderReview = "UNDER_REVIEW"
	FeatureRequestStatusInProgress  = "IN_PROGRESS"
	FeatureRequestStatusCompleted   = "COMPLETED"
	FeatureRequestStatusNotPlanned  = "NOT_PLANNED"
)

const (
	FeatureRequestVisibilityPending  = "PENDING_REVIEW"
	FeatureRequestVisibilityPublic   = "PUBLIC"
	FeatureRequestVisibilityHidden   = "HIDDEN"
	FeatureRequestVisibilityArchived = "ARCHIVED"
)

type FeatureRequest struct {
	ID                  string         `gorm:"column:fr_id;primaryKey;size:36" json:"id"`
	OutletID            string         `gorm:"column:fr_outlet_id;size:20;index" json:"outlet_id,omitempty"`
	CreatorID           string         `gorm:"column:fr_creator_id;size:50;not null" json:"creator_id,omitempty"`
	CreatorType         string         `gorm:"column:fr_creator_type;size:20;not null" json:"creator_type,omitempty"`
	CreatorName         string         `gorm:"column:fr_creator_name;size:160;not null" json:"creator_name"`
	Title               string         `gorm:"column:fr_title;size:160;not null" json:"title"`
	Description         string         `gorm:"column:fr_description;type:text;not null" json:"description"`
	Status              string         `gorm:"column:fr_status;size:24;not null;default:'SUBMITTED';index" json:"status"`
	Visibility          string         `gorm:"column:fr_visibility;size:24;not null;default:'PUBLIC';index" json:"visibility"`
	IsPinned            bool           `gorm:"column:fr_is_pinned;not null;default:false;index" json:"is_pinned"`
	VotingEnabled       bool           `gorm:"column:fr_voting_enabled;not null;default:true" json:"voting_enabled"`
	DuplicateOfID       *string        `gorm:"column:fr_duplicate_of_id;size:36;index" json:"duplicate_of_id,omitempty"`
	ModerationReason    string         `gorm:"column:fr_moderation_reason;size:500" json:"moderation_reason,omitempty"`
	ModerationUpdatedAt *time.Time     `gorm:"column:fr_moderation_updated_at" json:"moderation_updated_at,omitempty"`
	AdminNote           string         `gorm:"column:fr_admin_note;type:text" json:"admin_note"`
	StatusUpdated       *time.Time     `gorm:"column:fr_status_updated_at" json:"status_updated_at,omitempty"`
	CreatedAt           time.Time      `gorm:"column:fr_created_at;autoCreateTime;index" json:"created_at"`
	UpdatedAt           time.Time      `gorm:"column:fr_updated_at;autoUpdateTime" json:"updated_at"`
	DeletedAt           gorm.DeletedAt `gorm:"column:fr_deleted_at;index" json:"deleted_at,omitempty"`
	DeletedBy           string         `gorm:"column:fr_deleted_by;size:60" json:"deleted_by,omitempty"`
	DeletionReason      string         `gorm:"column:fr_deletion_reason;size:500" json:"deletion_reason,omitempty"`
}

func (FeatureRequest) TableName() string { return "ac_feature_requests" }

type FeatureRequestVote struct {
	ID               string    `gorm:"column:frv_id;primaryKey;size:36" json:"id"`
	FeatureRequestID string    `gorm:"column:frv_request_id;size:36;not null;uniqueIndex:uq_feature_request_voter,priority:1;index" json:"feature_request_id"`
	VoterID          string    `gorm:"column:frv_voter_id;size:50;not null;uniqueIndex:uq_feature_request_voter,priority:2" json:"voter_id"`
	VoterType        string    `gorm:"column:frv_voter_type;size:20;not null;uniqueIndex:uq_feature_request_voter,priority:3" json:"voter_type"`
	CreatedAt        time.Time `gorm:"column:frv_created_at;autoCreateTime" json:"created_at"`
}

func (FeatureRequestVote) TableName() string { return "ac_feature_request_votes" }

type FeatureRequestAttachment struct {
	ID               string    `gorm:"column:fra_id;primaryKey;size:36" json:"id"`
	FeatureRequestID string    `gorm:"column:fra_request_id;size:36;not null;index" json:"feature_request_id"`
	FileURL          string    `gorm:"column:fra_file_url;size:500;not null" json:"file_url"`
	CreatedAt        time.Time `gorm:"column:fra_created_at;autoCreateTime" json:"created_at"`
}

func (FeatureRequestAttachment) TableName() string { return "ac_feature_request_attachments" }

type FeatureRequestReply struct {
	ID               string    `gorm:"column:frr_id;primaryKey;size:36" json:"id"`
	FeatureRequestID string    `gorm:"column:frr_request_id;size:36;not null;index" json:"feature_request_id"`
	AuthorID         string    `gorm:"column:frr_author_id;size:60" json:"author_id,omitempty"`
	AuthorType       string    `gorm:"column:frr_author_type;size:20" json:"author_type"`
	AuthorName       string    `gorm:"column:frr_author_name;size:160" json:"author_name"`
	Body             string    `gorm:"column:frr_body;type:text;not null" json:"body"`
	IsPublic         bool      `gorm:"column:frr_is_public;not null;default:true;index" json:"is_public"`
	CreatedAt        time.Time `gorm:"column:frr_created_at;autoCreateTime;index" json:"created_at"`
	UpdatedAt        time.Time `gorm:"column:frr_updated_at;autoUpdateTime" json:"updated_at"`
}

func (FeatureRequestReply) TableName() string { return "ac_feature_request_replies" }

type FeatureRequestAudit struct {
	ID               string         `gorm:"column:fraudit_id;primaryKey;size:36" json:"id"`
	FeatureRequestID string         `gorm:"column:fraudit_request_id;size:36;not null;index" json:"feature_request_id"`
	Action           string         `gorm:"column:fraudit_action;size:50;not null;index" json:"action"`
	ActorID          string         `gorm:"column:fraudit_actor_id;size:60" json:"actor_id"`
	ActorType        string         `gorm:"column:fraudit_actor_type;size:20" json:"actor_type"`
	Reason           string         `gorm:"column:fraudit_reason;size:500" json:"reason,omitempty"`
	Metadata         datatypes.JSON `gorm:"column:fraudit_metadata;type:json" json:"metadata,omitempty"`
	CreatedAt        time.Time      `gorm:"column:fraudit_created_at;autoCreateTime;index" json:"created_at"`
}

func (FeatureRequestAudit) TableName() string { return "ac_feature_request_audits" }
