package v1

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/push"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const supportStaffChannel = "support-staff"

type supportChat struct {
	db    *gorm.DB
	staff bool
}

func registerSupportAccountRoutes(group *gin.RouterGroup, db *gorm.DB) {
	r := group.Group("/support-chat", middleware.JWTAuth(), func(c *gin.Context) {
		if c.GetString("actor_type") != "user" || c.GetString("actor_id") == "" || c.GetString("master_key_version") != "" {
			c.AbortWithStatus(http.StatusForbidden)
			return
		}
		c.Next()
	})
	h := supportChat{db: db}
	r.GET("", h.list)
	r.POST("", h.send)
	r.GET("/:id/messages", h.messages)
	r.POST("/:id/messages", h.send)
	r.POST("/:id/read", h.read)
	r.POST("/:id/reopen", h.reopen)
	r.POST("/:id/typing", h.typing)
	r.POST("/start", h.start)
	r.POST("/:id/close", h.close)
	r.POST("/upload", h.upload)
	r.GET("/status", h.status)
	r.GET("/live", h.live)
}

func registerSupportAdminRoutes(group *gin.RouterGroup, db *gorm.DB) {
	h := supportChat{db: db, staff: true}
	r := group.Group("/support-chat", middleware.AdminPermission("support-chat", "read"), h.currentStaffPermission("read"))
	r.GET("", h.list)
	r.GET("/:id/messages", h.messages)
	r.POST("/:id/read", h.read)
	r.POST("/:id/messages", middleware.AdminPermission("support-chat", "update"), h.currentStaffPermission("update"), h.send)
	r.POST("/:id/close", middleware.AdminPermission("support-chat", "update"), h.currentStaffPermission("update"), h.close)
	r.POST("/:id/reopen", middleware.AdminPermission("support-chat", "update"), h.currentStaffPermission("update"), h.reopen)
	r.POST("/:id/typing", middleware.AdminPermission("support-chat", "update"), h.currentStaffPermission("update"), h.typing)
	r.POST("/upload", middleware.AdminPermission("support-chat", "update"), h.currentStaffPermission("update"), h.upload)
	r.POST("/live-ticket", h.ticket)
	r.POST("/push-token", h.registerWebPush)
	r.DELETE("/push-token", h.unregisterWebPush)
}

func (h supportChat) currentStaffPermission(action string) gin.HandlerFunc {
	return func(c *gin.Context) {
		admin, exists := c.Get("support_admin")
		if !exists {
			var user model.Admin
			err := h.db.WithContext(c.Request.Context()).Preload("Role").
				First(&user, "adm_id = ?", c.GetString("actor_id")).Error
			if errors.Is(err, gorm.ErrRecordNotFound) {
				c.AbortWithStatus(http.StatusForbidden)
				return
			}
			if err != nil {
				supportError(c, err)
				c.Abort()
				return
			}
			admin = user
			c.Set("support_admin", user)
		}
		if !canUseSupport(admin.(model.Admin), action) {
			c.AbortWithStatus(http.StatusForbidden)
			return
		}
		c.Next()
	}
}

func (h supportChat) scope(c *gin.Context, db *gorm.DB) *gorm.DB {
	q := db.Model(&model.SupportConversation{})
	if !h.staff {
		q = q.Where("account_id = ?", c.GetString("actor_id"))
	}
	return q
}

func supportError(c *gin.Context, err error) {
	if errors.Is(err, gorm.ErrRecordNotFound) {
		c.JSON(404, gin.H{"message": "Percakapan tidak ditemukan"})
		return
	}
	if errors.Is(err, errSupportClosed) {
		c.JSON(409, gin.H{"message": "Percakapan sudah selesai"})
		return
	}
	_ = c.Error(err)
	c.JSON(500, gin.H{"message": "Chat CS sedang tidak tersedia"})
}

func supportID(c *gin.Context, key string) uint64 {
	id, _ := strconv.ParseUint(c.Param(key), 10, 64)
	return id
}

func (h supportChat) list(c *gin.Context) {
	type summary struct {
		model.SupportConversation
		AccountName string `json:"account_name"`
		LastMessage string `json:"last_message"`
	}
	expireIdleSupport(h.db.WithContext(c.Request.Context()))
	rows := make([]summary, 0)
	q := h.scope(c, h.db.WithContext(c.Request.Context())).
		Joins("LEFT JOIN support_messages sm ON sm.id = support_conversations.last_message_id AND sm.conversation_id = support_conversations.id")
	if h.staff {
		q = q.Select("support_conversations.*, COALESCE(u.usr_nama, '') AS account_name, COALESCE(NULLIF(LEFT(sm.body, 160), ''), CASE sm.attachment_type WHEN 'image' THEN 'Foto' WHEN 'audio' THEN 'Pesan suara' WHEN 'file' THEN CONCAT('File: ', sm.attachment_name) ELSE '' END, '') AS last_message").
			Joins("LEFT JOIN ac_user u ON u.usr_id = support_conversations.account_id")
	} else {
		q = q.Select("support_conversations.*, COALESCE(NULLIF(LEFT(sm.body, 160), ''), CASE sm.attachment_type WHEN 'image' THEN 'Foto' WHEN 'audio' THEN 'Pesan suara' WHEN 'file' THEN CONCAT('File: ', sm.attachment_name) ELSE '' END, '') AS last_message")
	}
	if before, err := strconv.ParseUint(c.Query("before"), 10, 64); err == nil {
		q = q.Where("last_message_id < ?", before)
	}
	if err := q.Order("last_message_id DESC").Limit(50).Scan(&rows).Error; err != nil {
		supportError(c, err)
		return
	}
	c.JSON(200, rows)
}

func (h supportChat) messages(c *gin.Context) {
	db := h.db.WithContext(c.Request.Context())
	var thread model.SupportConversation
	if err := h.scope(c, db).First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
		supportError(c, err)
		return
	}
	rows := make([]model.SupportMessage, 0)
	q := db.Where("conversation_id = ?", thread.ID)
	if before, err := strconv.ParseUint(c.Query("before"), 10, 64); err == nil {
		q = q.Where("id < ?", before)
	}
	if err := q.Order("id DESC").Limit(50).Find(&rows).Error; err != nil {
		supportError(c, err)
		return
	}
	c.JSON(200, gin.H{
		"conversation":   thread,
		"messages":       rows,
		"typing":         supportIsTyping(c.Request.Context(), thread.ID, !h.staff),
		"support_online": supportStaffOnline(c.Request.Context()),
	})
}

var errSupportClosed = errors.New("support conversation closed")

func (h supportChat) send(c *gin.Context) {
	var input struct {
		Body           string  `json:"body"`
		ClientID       *string `json:"client_id"`
		AttachmentURL  string  `json:"attachment_url"`
		AttachmentType string  `json:"attachment_type"`
		AttachmentName string  `json:"attachment_name"`
		AttachmentSize int64   `json:"attachment_size"`
	}
	if c.ShouldBindJSON(&input) != nil {
		c.AbortWithStatus(400)
		return
	}
	input.Body = strings.TrimSpace(input.Body)
	if input.AttachmentURL != "" {
		if !strings.Contains(input.AttachmentURL, "support/") || !supportAttachmentTypes[input.AttachmentType] {
			c.JSON(400, gin.H{"message": "Lampiran tidak valid"})
			return
		}
		if utf8.RuneCountInString(input.AttachmentName) > 255 {
			input.AttachmentName = string([]rune(input.AttachmentName)[:255])
		}
	} else {
		input.AttachmentType, input.AttachmentName, input.AttachmentSize = "", "", 0
	}
	if n := utf8.RuneCountInString(input.Body); (n < 1 && input.AttachmentURL == "") || n > 2000 {
		c.JSON(400, gin.H{"message": "Pesan harus berisi 1–2000 karakter"})
		return
	}
	if input.ClientID != nil {
		id, err := uuid.Parse(*input.ClientID)
		if err != nil {
			c.JSON(400, gin.H{"message": "ID pengiriman pesan tidak valid"})
			return
		}
		normalized := id.String()
		input.ClientID = &normalized
	}
	actor := c.GetString("actor_id")
	var thread model.SupportConversation
	var msg model.SupportMessage
	created := false
	alert := ""
	if !h.staff {
		expireIdleSupport(h.db.WithContext(c.Request.Context()))
	}
	lock := clause.Locking{Strength: "UPDATE"}
	err := h.db.WithContext(c.Request.Context()).Transaction(func(tx *gorm.DB) error {
		findExisting := func() (bool, error) {
			if input.ClientID == nil {
				return false, nil
			}
			query := tx.Where("sender_id = ? AND from_support = ? AND client_id = ?", actor, h.staff, *input.ClientID)
			if thread.ID != 0 {
				query = query.Where("conversation_id = ?", thread.ID)
			}
			err := query.Take(&msg).Error
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return false, nil
			}
			return err == nil, err
		}
		q := h.scope(c, tx).Clauses(lock)
		if c.Param("id") == "" {
			// Serialize first messages for the same account.
			var user model.User
			if err := tx.Select("usr_id").Clauses(lock).First(&user, "usr_id = ?", actor).Error; err != nil {
				return err
			}
			if found, err := findExisting(); found || err != nil {
				return err
			}
			err := q.Where("closed = ?", false).First(&thread).Error
			if errors.Is(err, gorm.ErrRecordNotFound) {
				thread.AccountID = actor
				if err := tx.Create(&thread).Error; err != nil {
					return err
				}
			} else if err != nil {
				return err
			}
		} else if err := q.First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
			return err
		} else if found, err := findExisting(); found || err != nil {
			return err
		}
		if thread.Closed {
			return errSupportClosed
		}
		msg = model.SupportMessage{ConversationID: thread.ID, SenderID: actor, FromSupport: h.staff, ClientID: input.ClientID, Body: input.Body,
			AttachmentURL: input.AttachmentURL, AttachmentType: input.AttachmentType,
			AttachmentName: input.AttachmentName, AttachmentSize: input.AttachmentSize}
		if err := tx.Create(&msg).Error; err != nil {
			return err
		}
		thread.LastMessageID = msg.ID
		created = true
		if h.staff {
			thread.AccountUnread++
			thread.SupportReadID = msg.ID
			if thread.BotStep != "" {
				thread.BotStep = botStepDone
			}
		} else {
			thread.SupportUnread++
			thread.AccountReadID = msg.ID
			alert = h.advanceBot(tx, &thread, msg)
		}
		return tx.Save(&thread).Error
	})
	if err != nil {
		supportError(c, err)
		return
	}
	if created {
		supportClearTyping(c.Request.Context(), thread.ID, h.staff)
		h.supportGroupAlert(thread, alert, msg.Body)
		h.broadcast(thread)
		go h.notify(thread)
	}
	c.JSON(201, msg)
}

func (h supportChat) read(c *gin.Context) {
	var input struct {
		Through uint64 `json:"through"`
	}
	if c.ShouldBindJSON(&input) != nil || input.Through == 0 {
		c.AbortWithStatus(400)
		return
	}
	column, readColumn := "account_unread", "account_read_id"
	if h.staff {
		column, readColumn = "support_unread", "support_read_id"
	}
	var thread model.SupportConversation
	if err := h.scope(c, h.db.WithContext(c.Request.Context())).First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
		supportError(c, err)
		return
	}
	if err := h.db.WithContext(c.Request.Context()).Model(&model.SupportConversation{}).
		Where("id = ? AND "+readColumn+" < ?", thread.ID, input.Through).
		UpdateColumn(readColumn, input.Through).Error; err != nil {
		supportError(c, err)
		return
	}
	defer h.broadcast(thread)
	err := h.scope(c, h.db.WithContext(c.Request.Context())).
		Where("id = ? AND last_message_id <= ?", supportID(c, "id"), input.Through).
		UpdateColumn(column, 0).Error
	if err != nil {
		supportError(c, err)
		return
	}
	c.Status(204)
}

func (h supportChat) reopen(c *gin.Context) {
	db := h.db.WithContext(c.Request.Context())
	var thread model.SupportConversation
	if err := h.scope(c, db).First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
		supportError(c, err)
		return
	}

	var activeID uint64
	var changed bool
	lock := clause.Locking{Strength: "UPDATE"}
	err := db.Transaction(func(tx *gorm.DB) error {
		// Starting and reopening conversations share the account lock.
		var user model.User
		if err := tx.Select("usr_id").Clauses(lock).First(&user, "usr_id = ?", thread.AccountID).Error; err != nil {
			return err
		}
		if err := h.scope(c, tx).Clauses(lock).First(&thread, "id = ?", thread.ID).Error; err != nil {
			return err
		}
		if !thread.Closed {
			return nil
		}
		var active model.SupportConversation
		err := tx.Clauses(lock).Select("id").First(&active, "account_id = ? AND closed = ?", thread.AccountID, false).Error
		if err == nil {
			activeID = active.ID
			return nil
		}
		if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}
		changed = true
		return tx.Model(&thread).Update("closed", false).Error
	})
	if err != nil {
		supportError(c, err)
		return
	}
	if activeID != 0 {
		c.JSON(http.StatusConflict, gin.H{"message": "Akun ini sudah memiliki percakapan aktif", "active_conversation_id": activeID})
		return
	}
	if changed {
		h.broadcast(thread)
	}
	c.Status(http.StatusNoContent)
}

func (h supportChat) close(c *gin.Context) {
	var thread model.SupportConversation
	db := h.db.WithContext(c.Request.Context())
	if err := h.scope(c, db).First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
		supportError(c, err)
		return
	}
	if err := db.Model(&thread).Update("closed", true).Error; err != nil {
		supportError(c, err)
		return
	}
	h.broadcast(thread)
	c.Status(204)
}

func (h supportChat) broadcast(thread model.SupportConversation) {
	relaySupportEvent(thread.AccountID)
}

func (h supportChat) notify(thread model.SupportConversation) {
	defer utils.Recover("support_push")
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	if !h.staff {
		h.notifyStaff(ctx, thread)
		return
	}
	var tokens []string
	if err := h.db.WithContext(ctx).Model(&model.PushToken{}).
		Where("pt_actor_type = ? AND pt_actor_id = ? AND pt_is_active = ?", "user", thread.AccountID, true).
		Distinct("pt_token").Pluck("pt_token", &tokens).Error; err != nil {
		return
	}
	push.SendNotificationToTokens(ctx, tokens, "Chat CS Piposmart Pro", "Ada balasan baru dari Customer Support.", map[string]string{
		"type": "support_chat", "conversation_id": strconv.FormatUint(thread.ID, 10),
	})
}
