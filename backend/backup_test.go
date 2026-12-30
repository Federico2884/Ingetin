package main

import (
	"encoding/json"
	"net/http/httptest"
	"os"
	"strconv"
	"strings"
	"testing"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

func TestValidation(t *testing.T) {
	n := Entry{ID: 1, Title: "Bawa jas lab", Kind: "note"}
	if !valid([]Entry{n}) {
		t.Fatal("catatan ditolak")
	}
	for _, items := range [][]Entry{nil, {n, n}, {{ID: 1, Kind: "task", Title: "ERD"}}, {{ID: 1, Kind: "class", Title: "BD", Weekday: 1, Start: 9, End: 9}}, {{ID: 1, Kind: "note", Title: "  "}}} {
		if valid(items) {
			t.Errorf("data tidak valid diterima %+v", items)
		}
	}
}

func TestBackupPostgres(t *testing.T) {
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		t.Skip("DATABASE_URL belum diatur")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	tx := db.Begin()
	defer tx.Rollback()
	// Tabel temporer hanya terlihat oleh koneksi tes.
	if err := tx.Exec("CREATE TEMP TABLE backups (id BIGSERIAL PRIMARY KEY, created_at timestamptz, count bigint, items jsonb)").Error; err != nil {
		t.Fatal(err)
	}
	api := router(tx)
	request := func(method, path, body string, status int) string {
		t.Helper()
		req := httptest.NewRequest(method, path, strings.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		api.ServeHTTP(w, req)
		if w.Code != status {
			t.Fatalf("%s %s: %d %s", method, path, w.Code, w.Body.String())
		}
		return w.Body.String()
	}
	request("GET", "/health", "", 200)
	request("POST", "/backups", `{"items":[]}`, 400)
	request("POST", "/backups", `{"items":[{"id":1,"kind":"note","title":"  "}]}`, 400)
	created := request("POST", "/backups", `{"items":[{"id":1,"kind":"note","title":"Bawa jas lab"},{"id":2,"kind":"task","title":"ERD","due":"2026-10-01T10:00:00Z"},{"id":3,"kind":"class","title":"BD","weekday":3,"start":480,"end":540}]}`, 201)
	var b Backup
	if err := json.Unmarshal([]byte(created), &b); err != nil || b.Count != 3 {
		t.Fatal(created)
	}
	path := "/backups/" + strconv.Itoa(int(b.ID))
	if strings.Contains(request("GET", "/backups", "", 200), "items") {
		t.Error("isi terkirim saat membaca daftar")
	}
	if !strings.Contains(request("GET", path, "", 200), "Bawa jas lab") {
		t.Error("isi tidak ditemukan")
	}
	request("DELETE", path, "", 204)
	request("GET", path, "", 404)
	request("DELETE", path, "", 404)
}
