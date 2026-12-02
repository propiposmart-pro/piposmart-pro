package utils

import (
	"encoding/json"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

// Error 5xx tidak boleh membocorkan detail internal ke klien.
func TestServerErrorMessageIsGeneric(t *testing.T) {
	gin.SetMode(gin.TestMode)
	c, _ := gin.CreateTestContext(httptest.NewRecorder())
	c.Request = httptest.NewRequest(http.MethodGet, "/x", nil)
	w := httptest.NewRecorder()
	c, _ = gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/x", nil)

	ErrorResponse(c, http.StatusInternalServerError, "Error 1146: Table 'piposmart_db.ac_user' doesn't exist")

	var body Response
	if err := json.Unmarshal(w.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if strings.Contains(body.Message, "piposmart_db") || strings.Contains(body.Message, "Table") {
		t.Fatalf("detail internal bocor ke klien: %q", body.Message)
	}
}

// Error 4xx tetap menampilkan pesan untuk pengguna.
func TestClientErrorMessageIsKept(t *testing.T) {
	gin.SetMode(gin.TestMode)
	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/x", nil)

	ErrorResponse(c, http.StatusBadRequest, "Stok tidak cukup")

	if !strings.Contains(w.Body.String(), "Stok tidak cukup") {
		t.Fatalf("pesan 4xx seharusnya tetap: %s", w.Body.String())
	}
}

// File di atas batas ukuran ditolak sebelum dibaca.
func TestImageUploadRejectsOversizedFile(t *testing.T) {
	fh := &multipart.FileHeader{Filename: "besar.jpg", Size: MaxImageUploadBytes + 1}
	_, err := SaveCompressedImage(fh, ImageUploadOptions{SubFolder: "test"})
	if err == nil || !strings.Contains(err.Error(), "5 MB") {
		t.Fatalf("file di atas 5 MB harus ditolak, dapat: %v", err)
	}
}
