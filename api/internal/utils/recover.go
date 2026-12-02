package utils

import (
	"log"
	"runtime/debug"
)

// Recover dipakai dengan defer di proses latar. Panic di goroutine yang tidak
// ditangkap akan mematikan seluruh proses API (gin hanya melindungi request).
func Recover(name string) {
	if r := recover(); r != nil {
		log.Printf("panic di %s: %v\n%s", name, r, debug.Stack())
	}
}
