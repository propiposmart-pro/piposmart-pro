package v1

import (
	"testing"

	"github.com/gin-gonic/gin"
)

func TestFeatureRequestOwnerReplyRouteIsRegistered(t *testing.T) {
	gin.SetMode(gin.TestMode)
	router := gin.New()
	SetupFeatureRequestRoutes(router.Group("/api/v1"), nil)

	for _, route := range router.Routes() {
		if route.Method == "POST" && route.Path == "/api/v1/feature-requests/:id/replies" {
			return
		}
	}
	t.Fatal("POST /api/v1/feature-requests/:id/replies is not registered")
}
