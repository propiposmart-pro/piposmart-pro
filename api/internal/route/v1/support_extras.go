package v1

import (
	"context"
	"fmt"
	"io"
	"path/filepath"
	"slices"
	"sort"
	"strconv"
	"strings"
	"time"

	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/sysconfig"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

var supportDayNames = []string{"", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"}

func supportIntSetting(key string, def, min, max int) int {
	v, err := strconv.Atoi(sysconfig.Get(key, ""))
	if err != nil || v < min || v > max {
		return def
	}
	return v
}

// supportOpenDays: hari layanan (1=Senin … 7=Minggu), default Senin–Sabtu.
func supportOpenDays() []int {
	var days []int
	for _, part := range strings.Split(sysconfig.Get("SUPPORT_OPEN_DAYS", "1,2,3,4,5,6"), ",") {
		if d, err := strconv.Atoi(strings.TrimSpace(part)); err == nil && d >= 1 && d <= 7 {
			days = append(days, d)
		}
	}
	if len(days) == 0 {
		return []int{1, 2, 3, 4, 5, 6}
	}
	sort.Ints(days)
	return days
}

func supportHourRange() (int, int) {
	open := supportIntSetting("SUPPORT_OPEN_HOUR", 8, 0, 23)
	close := supportIntSetting("SUPPORT_CLOSE_HOUR", 17, 1, 24)
	if close <= open {
		return 8, 17
	}
	return open, close
}

func supportIdleTimeout() time.Duration {
	return time.Duration(supportIntSetting("SUPPORT_IDLE_MINUTES", 30, 5, 24*60)) * time.Minute
}

// supportHoursText, mis. "Senin–Sabtu, 08.00–17.00 WIB".
func supportHoursText() string {
	days := supportOpenDays()
	label := ""
	contiguous := true
	for i := 1; i < len(days); i++ {
		if days[i] != days[i-1]+1 {
			contiguous = false
		}
	}
	switch {
	case len(days) == 7:
		label = "Setiap hari"
	case len(days) == 1:
		label = supportDayNames[days[0]]
	case contiguous:
		label = supportDayNames[days[0]] + "–" + supportDayNames[days[len(days)-1]]
	default:
		names := make([]string, len(days))
		for i, d := range days {
			names[i] = supportDayNames[d]
		}
		label = strings.Join(names, ", ")
	}
	open, close := supportHourRange()
	return fmt.Sprintf("%s, %02d.00–%02d.00 WIB", label, open, close)
}

var supportAttachmentTypes = map[string]bool{"image": true, "file": true, "audio": true}

var supportFileExt = map[string]string{
	".pdf": "file", ".doc": "file", ".docx": "file", ".xls": "file", ".xlsx": "file",
	".csv": "file", ".txt": "file", ".zip": "file",
	".m4a": "audio", ".aac": "audio", ".mp3": "audio", ".wav": "audio", ".ogg": "audio", ".opus": "audio",
}

const supportMaxFileBytes = 10 << 20

func supportTypingKey(id uint64, staff bool) string {
	side := "account"
	if staff {
		side = "support"
	}
	return fmt.Sprintf("support:typing:%d:%s", id, side)
}

// supportIsTyping: apakah pihak lawan sedang mengetik.
func supportIsTyping(ctx context.Context, id uint64, otherIsStaff bool) bool {
	client := database.RedisClient
	if client == nil {
		return false
	}
	ctx, cancel := context.WithTimeout(ctx, 300*time.Millisecond)
	defer cancel()
	n, err := client.Exists(ctx, supportTypingKey(id, otherIsStaff)).Result()
	return err == nil && n > 0
}

func supportClearTyping(ctx context.Context, id uint64, staff bool) {
	if client := database.RedisClient; client != nil {
		ctx, cancel := context.WithTimeout(ctx, 300*time.Millisecond)
		defer cancel()
		client.Del(ctx, supportTypingKey(id, staff))
	}
}

const supportOnlineKey = "support:staff_online"

func markSupportStaffOnline() {
	if client := database.RedisClient; client != nil {
		ctx, cancel := context.WithTimeout(context.Background(), 300*time.Millisecond)
		defer cancel()
		client.Set(ctx, supportOnlineKey, "1", 70*time.Second)
	}
}

func supportStaffOnline(ctx context.Context) bool {
	client := database.RedisClient
	if client == nil {
		return false
	}
	ctx, cancel := context.WithTimeout(ctx, 300*time.Millisecond)
	defer cancel()
	n, err := client.Exists(ctx, supportOnlineKey).Result()
	return err == nil && n > 0
}

func (h supportChat) typing(c *gin.Context) {
	var thread model.SupportConversation
	if err := h.scope(c, h.db.WithContext(c.Request.Context())).First(&thread, "id = ?", supportID(c, "id")).Error; err != nil {
		supportError(c, err)
		return
	}
	client := database.RedisClient
	if client == nil {
		c.Status(204)
		return
	}
	ctx, cancel := context.WithTimeout(c.Request.Context(), 300*time.Millisecond)
	defer cancel()
	fresh, _ := client.SetNX(ctx, supportTypingKey(thread.ID, h.staff), "1", 6*time.Second).Result()
	if !fresh {
		client.Expire(ctx, supportTypingKey(thread.ID, h.staff), 6*time.Second)
	} else {
		h.broadcast(thread)
	}
	c.Status(204)
}

// supportInHours: Senin–Sabtu 08.00–17.00 WIB.
func supportInHours(now time.Time) bool {
	wib := now.In(time.FixedZone("WIB", 7*60*60))
	day := int(wib.Weekday())
	if day == 0 {
		day = 7
	}
	if !slices.Contains(supportOpenDays(), day) {
		return false
	}
	open, close := supportHourRange()
	return wib.Hour() >= open && wib.Hour() < close
}

func (h supportChat) status(c *gin.Context) {
	c.JSON(200, gin.H{
		"support_online": supportStaffOnline(c.Request.Context()),
		"hours":          supportHoursText(),
		"in_hours":       supportInHours(time.Now()),
		// Nomor telepon/WhatsApp CS (format 62xxx). Kosong = tombol telepon disembunyikan.
		"phone": strings.TrimSpace(sysconfig.Get("SUPPORT_PHONE", "")),
	})
}

func (h supportChat) upload(c *gin.Context) {
	file, err := c.FormFile("file")
	if err != nil {
		c.JSON(400, gin.H{"message": "File wajib diunggah"})
		return
	}
	actor := c.GetString("actor_id")
	name := filepath.Base(file.Filename)
	ext := strings.ToLower(filepath.Ext(name))
	folder := "support/" + actor
	switch ext {
	case ".jpg", ".jpeg", ".png", ".webp", ".heic", ".heif":
		url, err := utils.SaveCompressedImage(file, utils.ImageUploadOptions{
			SubFolder: folder, Prefix: "chat", MaxWidth: 1600, Quality: 80,
		})
		if err != nil {
			c.JSON(400, gin.H{"message": err.Error()})
			return
		}
		c.JSON(200, gin.H{"url": url, "type": "image", "name": name, "size": file.Size})
		return
	}
	kind, ok := supportFileExt[ext]
	if !ok {
		c.JSON(400, gin.H{"message": "Jenis file tidak didukung"})
		return
	}
	if file.Size > supportMaxFileBytes {
		c.JSON(400, gin.H{"message": "Ukuran file maksimal 10 MB"})
		return
	}
	f, err := file.Open()
	if err != nil {
		c.JSON(400, gin.H{"message": "File tidak bisa dibaca"})
		return
	}
	defer f.Close()
	data, err := io.ReadAll(io.LimitReader(f, supportMaxFileBytes+1))
	if err != nil || len(data) > supportMaxFileBytes {
		c.JSON(400, gin.H{"message": "Ukuran file maksimal 10 MB"})
		return
	}
	url, err := utils.SaveUploadBytes(folder+"/"+uuid.NewString()+ext, data, file.Header.Get("Content-Type"))
	if err != nil {
		c.JSON(500, gin.H{"message": "File gagal disimpan"})
		return
	}
	c.JSON(200, gin.H{"url": url, "type": kind, "name": name, "size": len(data)})
}
