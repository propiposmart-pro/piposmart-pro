package v1

import (
	"context"
	"net/http"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"

	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/push"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/gorilla/websocket"
	"gorm.io/gorm/clause"
)

type supportEventHub struct {
	sync.Mutex
	subscribers map[string]map[chan struct{}]struct{}
}

var supportEvents = supportEventHub{subscribers: make(map[string]map[chan struct{}]struct{})}
var supportRelayOnce sync.Once

const supportRedisChannel = "support-chat:updates"

func startSupportEventRelay() {
	client := database.RedisClient
	if client == nil {
		return
	}
	supportRelayOnce.Do(func() {
		subscription := client.Subscribe(context.Background(), supportRedisChannel)
		go func() {
			defer subscription.Close()
			for event := range subscription.Channel() {
				supportEvents.publish("account:" + event.Payload)
				supportEvents.publish(supportStaffChannel)
			}
		}()
	})
}

func relaySupportEvent(accountID string) {
	if client := database.RedisClient; client != nil {
		ctx, cancel := context.WithTimeout(context.Background(), 500*time.Millisecond)
		defer cancel()
		if count, err := client.Publish(ctx, supportRedisChannel, accountID).Result(); err == nil && count > 0 {
			return
		}
	}
	supportEvents.publish("account:" + accountID)
	supportEvents.publish(supportStaffChannel)
}

func (h *supportEventHub) publish(key string) {
	h.Lock()
	defer h.Unlock()
	for subscriber := range h.subscribers[key] {
		select {
		case subscriber <- struct{}{}:
		default:
		}
	}
}

var supportUpgrader = websocket.Upgrader{CheckOrigin: func(r *http.Request) bool {
	origin := r.Header.Get("Origin")
	if origin == "" {
		return true
	}
	u, err := url.Parse(origin)
	return err == nil && (u.Host == r.Host || origin == os.Getenv("SUPPORT_WEB_ORIGIN") || originAllowed(origin))
}}

func (h supportChat) ticket(c *gin.Context) {
	client := database.RedisClient
	if client == nil {
		c.Status(503)
		return
	}
	expires, _ := c.Get("token_expires_at")
	deadline, ok := expires.(time.Time)
	if !ok || time.Until(deadline) < time.Second {
		c.Status(401)
		return
	}
	ticket := uuid.NewString()
	ctx, cancel := context.WithTimeout(c.Request.Context(), time.Second)
	defer cancel()
	if err := client.Set(ctx, "support:ws:"+ticket, c.GetString("actor_id")+"|"+strconv.FormatInt(deadline.Unix(), 10), 30*time.Second).Err(); err != nil {
		c.Status(503)
		return
	}
	c.JSON(200, gin.H{"ticket": ticket})
}

func (h supportChat) staffLive(c *gin.Context) {
	client := database.RedisClient
	ticket := c.Query("ticket")
	if client == nil || len(ticket) != 36 {
		c.Status(401)
		return
	}
	ctx, cancel := context.WithTimeout(c.Request.Context(), time.Second)
	defer cancel()
	value, err := client.GetDel(ctx, "support:ws:"+ticket).Result()
	if err != nil {
		c.Status(401)
		return
	}
	adminID, rawExpires, _ := strings.Cut(value, "|")
	expires, err := strconv.ParseInt(rawExpires, 10, 64)
	if err != nil || time.Now().Unix() >= expires {
		c.Status(401)
		return
	}
	var admin model.Admin
	if err := h.db.WithContext(ctx).Preload("Role").First(&admin, "adm_id = ?", adminID).Error; err != nil || !canReadSupport(admin) {
		c.Status(403)
		return
	}
	serveSupportSocket(c, supportStaffChannel, time.Unix(expires, 0))
}

func (h supportChat) live(c *gin.Context) {
	expires, _ := c.Get("token_expires_at")
	deadline, ok := expires.(time.Time)
	if !ok {
		c.Status(401)
		return
	}
	serveSupportSocket(c, "account:"+c.GetString("actor_id"), deadline)
}

func serveSupportSocket(c *gin.Context, key string, expires time.Time) {
	conn, err := supportUpgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		return
	}
	defer conn.Close()
	events := make(chan struct{}, 1)
	supportEvents.Lock()
	if supportEvents.subscribers[key] == nil {
		supportEvents.subscribers[key] = make(map[chan struct{}]struct{})
	}
	supportEvents.subscribers[key][events] = struct{}{}
	supportEvents.Unlock()
	defer func() {
		supportEvents.Lock()
		delete(supportEvents.subscribers[key], events)
		if len(supportEvents.subscribers[key]) == 0 {
			delete(supportEvents.subscribers, key)
		}
		supportEvents.Unlock()
	}()

	closed := make(chan struct{})
	conn.SetReadLimit(1024)
	_ = conn.SetReadDeadline(time.Now().Add(60 * time.Second))
	conn.SetPongHandler(func(string) error { return conn.SetReadDeadline(time.Now().Add(60 * time.Second)) })
	go func() {
		defer close(closed)
		for {
			if _, _, err := conn.ReadMessage(); err != nil {
				return
			}
		}
	}()
	ping := time.NewTicker(25 * time.Second)
	defer ping.Stop()
	end := time.NewTimer(time.Until(expires))
	defer end.Stop()
	staff := key == supportStaffChannel
	if staff {
		markSupportStaffOnline()
	}
	events <- struct{}{}
	for {
		select {
		case <-closed:
			return
		case <-end.C:
			return
		case <-events:
			_ = conn.SetWriteDeadline(time.Now().Add(5 * time.Second))
			if conn.WriteJSON(gin.H{"type": "support_chat_updated"}) != nil {
				return
			}
		case <-ping.C:
			if staff {
				markSupportStaffOnline()
			}
			if conn.WriteControl(websocket.PingMessage, nil, time.Now().Add(5*time.Second)) != nil {
				return
			}
		}
	}
}

func canReadSupport(admin model.Admin) bool {
	return canUseSupport(admin, "read")
}

func canUseSupport(admin model.Admin, action string) bool {
	return admin.IsMaster || (admin.Role != nil && middleware.HasPermission(string(admin.Role.Permissions), "support-chat", action))
}

func (h supportChat) registerWebPush(c *gin.Context) {
	var input struct {
		Token string `json:"token"`
	}
	if c.ShouldBindJSON(&input) != nil || len(input.Token) < 20 || len(input.Token) > 384 {
		c.Status(400)
		return
	}
	row := model.SupportWebToken{Token: input.Token, AdminID: c.GetString("actor_id")}
	err := h.db.WithContext(c.Request.Context()).Clauses(clause.OnConflict{
		Columns: []clause.Column{{Name: "token"}}, DoUpdates: clause.AssignmentColumns([]string{"admin_id"}),
	}).Create(&row).Error
	if err != nil {
		supportError(c, err)
		return
	}
	c.Status(204)
}

func (h supportChat) unregisterWebPush(c *gin.Context) {
	var input struct {
		Token string `json:"token"`
	}
	if c.ShouldBindJSON(&input) != nil || input.Token == "" {
		c.Status(400)
		return
	}
	if err := h.db.WithContext(c.Request.Context()).Where("token = ? AND admin_id = ?", input.Token, c.GetString("actor_id")).Delete(&model.SupportWebToken{}).Error; err != nil {
		supportError(c, err)
		return
	}
	c.Status(204)
}

func (h supportChat) notifyStaff(ctx context.Context, thread model.SupportConversation) {
	var admins []model.Admin
	db := h.db.WithContext(ctx)
	if err := db.Preload("Role").Where("adm_id IN (?)", db.Model(&model.SupportWebToken{}).Select("admin_id")).Find(&admins).Error; err != nil {
		return
	}
	var ids []string
	for _, admin := range admins {
		if canReadSupport(admin) {
			ids = append(ids, admin.ID)
		}
	}
	if len(ids) == 0 {
		return
	}
	var tokens []string
	if err := db.Model(&model.SupportWebToken{}).Where("admin_id IN ?", ids).Pluck("token", &tokens).Error; err != nil {
		return
	}
	push.SendNotificationToTokens(ctx, tokens, "Chat CS Piposmart Pro", "Ada pesan baru dari pengguna.", map[string]string{
		"type": "support_chat", "conversation_id": strconv.FormatUint(thread.ID, 10), "audience": "support_web",
	})
}
