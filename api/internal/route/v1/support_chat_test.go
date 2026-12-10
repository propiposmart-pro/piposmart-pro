package v1

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
)

func TestSupportStaffPermissionsSeparateReadingAndReplies(t *testing.T) {
	staff := model.Admin{Role: &model.AdminRole{Permissions: []byte(`{"support-chat":["read"]}`)}}
	if !canReadSupport(staff) || canUseSupport(staff, "update") {
		t.Fatal("a read-only CS role should not be able to reply")
	}
	staff.Role.Permissions = []byte(`{"support-chat":["read","update"]}`)
	if !canUseSupport(staff, "update") {
		t.Fatal("CS update permission should allow replies")
	}
	staff.Role.Permissions = []byte(`{"dashboard":["read"]}`)
	if canReadSupport(staff) {
		t.Fatal("revoking CS access must also revoke push and realtime access")
	}
}

func TestSupportChatRejectsSessionsWithoutAccountOrStaffAccess(t *testing.T) {
	router := gin.New()
	group := router.Group("/api/v1")
	registerSupportAccountRoutes(group, nil)
	registerSupportAdminRoutes(group.Group("/admin", middleware.JWTAuth()), nil)
	group.GET("/support-chat/staff-live", supportChat{staff: true}.staffLive)
	for _, test := range []struct {
		path, method, actor, permissions string
		want                             int
	}{
		{"/support-chat", "GET", "", "", 401},
		{"/support-chat", "GET", "pegawai", "", 403},
		{"/support-chat", "GET", "admin", `{"all":["*"]}`, 403},
		{"/admin/support-chat", "GET", "user", "", 403},
		{"/admin/support-chat", "GET", "admin", `{"dashboard":["read"]}`, 403},
		{"/support-chat/staff-live", "GET", "", "", 401},
	} {
		t.Run(test.actor+test.method+test.path, func(t *testing.T) {
			req := httptest.NewRequest(test.method, "/api/v1"+test.path, nil)
			if test.actor != "" {
				token, err := utils.GenerateToken(middleware.Claims{
					ActorID: "123", ActorType: test.actor, Permissions: test.permissions,
					RegisteredClaims: jwt.RegisteredClaims{ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour))},
				})
				if err != nil {
					t.Fatal(err)
				}
				req.Header.Set("Authorization", "Bearer "+token)
			}
			response := httptest.NewRecorder()
			router.ServeHTTP(response, req)
			if response.Code != test.want {
				t.Fatalf("got %d, want %d (%s)", response.Code, test.want, http.StatusText(test.want))
			}
		})
	}
}
