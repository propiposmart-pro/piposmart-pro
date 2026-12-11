package model

import "time"

type SupportConversation struct {
	ID            uint64    `json:"id" gorm:"primaryKey"`
	AccountID     string    `json:"account_id" gorm:"size:64;not null;index"`
	Closed        bool      `json:"closed" gorm:"not null;default:false"`
	AccountUnread uint      `json:"account_unread"`
	SupportUnread uint      `json:"support_unread"`
	LastMessageID uint64    `json:"last_message_id"`
	AccountReadID uint64    `json:"account_read_id"`
	SupportReadID uint64    `json:"support_read_id"`
	BotStep       string    `json:"bot_step" gorm:"size:16"`
	Topic         string    `json:"topic" gorm:"size:64"`
	SubTopic      string    `json:"sub_topic" gorm:"size:128"`
	UpdatedAt     time.Time `json:"updated_at" gorm:"index"`
}

type SupportMessage struct {
	ID             uint64    `json:"id" gorm:"primaryKey"`
	ConversationID uint64    `json:"conversation_id" gorm:"index;not null"`
	SenderID       string    `json:"-" gorm:"size:64;not null;uniqueIndex:idx_support_sender_retry"`
	FromSupport    bool      `json:"from_support" gorm:"uniqueIndex:idx_support_sender_retry"`
	FromBot        bool      `json:"from_bot"`
	Options        []string  `json:"options,omitempty" gorm:"serializer:json;type:text"`
	ClientID       *string   `json:"-" gorm:"size:36;uniqueIndex:idx_support_sender_retry"`
	Body           string    `json:"body" gorm:"type:text;not null"`
	AttachmentURL  string    `json:"attachment_url,omitempty" gorm:"size:512"`
	AttachmentType string    `json:"attachment_type,omitempty" gorm:"size:16"`
	AttachmentName string    `json:"attachment_name,omitempty" gorm:"size:255"`
	AttachmentSize int64     `json:"attachment_size,omitempty"`
	CreatedAt      time.Time `json:"created_at"`
}

type SupportWebToken struct {
	Token   string `gorm:"primaryKey;size:384"`
	AdminID string `gorm:"size:64;not null;index"`
}

// SystemConfig: pengaturan sistem yang bisa diubah Master Admin dari admin
// panel tanpa redeploy (mis. nomor CS, grup WhatsApp, token Fonnte).
type SystemConfig struct {
	Key       string    `gorm:"column:sc_key;primaryKey;size:64" json:"key"`
	Value     string    `gorm:"column:sc_value;type:text" json:"-"`
	UpdatedBy string    `gorm:"column:sc_updated_by;size:64" json:"updated_by"`
	UpdatedAt time.Time `gorm:"column:sc_updated_at;autoUpdateTime" json:"updated_at"`
}

func (SystemConfig) TableName() string { return "ac_system_config" }
