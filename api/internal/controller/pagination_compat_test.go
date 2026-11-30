package controller

import (
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func paginationContext(rawQuery string) *gin.Context {
	recorder := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(recorder)
	ctx.Request = httptest.NewRequest("GET", "/report?"+rawQuery, nil)
	return ctx
}

func TestLegacyCompatiblePaginationWithoutParamsReturnsAll(t *testing.T) {
	page, limit := legacyCompatiblePagination(paginationContext(""), 20)
	if page != 1 || limit != 1000000 {
		t.Fatalf("legacy pagination = (%d, %d), want (1, 1000000)", page, limit)
	}
}

func TestLegacyCompatiblePaginationHonorsNewAppParams(t *testing.T) {
	page, limit := legacyCompatiblePagination(paginationContext("page=2&limit=25"), 20)
	if page != 2 || limit != 25 {
		t.Fatalf("pagination = (%d, %d), want (2, 25)", page, limit)
	}
}

func TestReportPaginationWithoutParamsReturnsAll(t *testing.T) {
	page, limit := reportPagination(paginationContext(""), 15)
	if page != 1 || limit != 1000000 {
		t.Fatalf("legacy finance pagination = (%d, %d), want (1, 1000000)", page, limit)
	}
}
