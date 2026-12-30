package main

import (
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

// ID berasal dari SQLite. ID tersebut ikut disimpan sehingga setiap
// pengingat dapat dijadwalkan kembali saat data dipulihkan.
type Entry struct {
	ID      int64      `json:"id"`
	Kind    string     `json:"kind"`
	Title   string     `json:"title"`
	Detail  string     `json:"detail"`
	Course  string     `json:"course"`
	Room    string     `json:"room"`
	Weekday int        `json:"weekday"`
	Start   int        `json:"start"`
	End     int        `json:"end"`
	Due     *time.Time `json:"due"`
	Done    bool       `json:"done"`
	Pinned  bool       `json:"pinned"`
	Remind  bool       `json:"remind"`
}

type Backup struct {
	ID        uint      `json:"id"`
	CreatedAt time.Time `json:"createdAt"`
	Count     int       `json:"count"`
	Items     []Entry   `gorm:"type:jsonb;serializer:json" json:"items,omitempty"`
}

func valid(items []Entry) bool {
	if len(items) == 0 {
		return false
	}
	seen := make(map[int64]bool)
	for _, e := range items {
		if e.ID <= 0 || e.ID > 214748364 || seen[e.ID] || strings.TrimSpace(e.Title) == "" {
			return false
		}
		seen[e.ID] = true
		switch e.Kind {
		case "note":
		case "task":
			if e.Due == nil || e.Due.IsZero() {
				return false
			}
		case "class":
			if e.Weekday < 1 || e.Weekday > 7 || e.Start < 0 || e.End > 1439 || e.End <= e.Start {
				return false
			}
		default:
			return false
		}
	}
	return true
}

func router(db *gorm.DB) *gin.Engine {
	r := gin.New()
	r.Use(gin.Logger(), gin.Recovery())
	r.GET("/health", func(c *gin.Context) {
		if db.WithContext(c.Request.Context()).Exec("SELECT 1").Error != nil {
			c.Status(503)
			return
		}
		c.JSON(200, gin.H{"status": "ok"})
	})
	api := r.Group("/backups")
	api.GET("", func(c *gin.Context) {
		list := []Backup{}
		if db.WithContext(c.Request.Context()).Omit("items").Order("id DESC").Find(&list).Error != nil {
			c.Status(500)
			return
		}
		c.JSON(200, list)
	})
	api.POST("", func(c *gin.Context) {
		if c.ContentType() != "application/json" {
			c.Status(415)
			return
		}
		var data struct {
			Items []Entry `json:"items"`
		}
		decoder := json.NewDecoder(http.MaxBytesReader(c.Writer, c.Request.Body, 4<<20))
		decoder.DisallowUnknownFields()
		err := decoder.Decode(&data)
		var limit *http.MaxBytesError
		if errors.As(err, &limit) {
			c.Status(413)
			return
		}
		if err != nil || decoder.Decode(new(any)) != io.EOF || !valid(data.Items) {
			c.JSON(400, gin.H{"error": "Data backup tidak valid."})
			return
		}
		backup := Backup{Count: len(data.Items), Items: data.Items}
		if db.WithContext(c.Request.Context()).Create(&backup).Error != nil {
			c.Status(500)
			return
		}
		backup.Items = nil
		c.JSON(201, backup)
	})
	byID := func(c *gin.Context) {
		id, err := strconv.ParseUint(c.Param("id"), 10, 63)
		if err != nil || id == 0 {
			c.Status(400)
			return
		}
		query := db.WithContext(c.Request.Context()).Where("id = ?", id)
		if c.Request.Method == http.MethodDelete {
			result := query.Delete(&Backup{})
			if result.Error != nil {
				c.Status(500)
				return
			}
			if result.RowsAffected == 0 {
				c.Status(404)
				return
			}
			c.Status(204)
			return
		}
		var b Backup
		err = query.First(&b).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.Status(404)
			return
		}
		if err != nil {
			c.Status(500)
			return
		}
		c.JSON(200, b)
	}
	api.GET("/:id", byID)
	api.DELETE("/:id", byID)
	return r
}
