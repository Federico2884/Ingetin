package main

import (
	"log"
	"net/http"
	"os"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

func main() {
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		log.Fatal("DATABASE_URL belum diatur. Jalankan server.cmd dari folder proyek.")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{})
	if err != nil {
		log.Fatal(err)
	}
	if err := db.AutoMigrate(&Backup{}); err != nil {
		log.Fatal(err)
	}
	server := http.Server{
		Addr:              "127.0.0.1:8080",
		Handler:           router(db),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      15 * time.Second,
	}
	log.Print("Ingetin aktif di http://127.0.0.1:8080")
	log.Fatal(server.ListenAndServe())
}
