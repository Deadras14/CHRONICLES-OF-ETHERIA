package main

import (
	"context"
	"database/sql"
	"fmt"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
	"chronicles-backend/backend/internal/boutique"
	"chronicles-backend/backend/internal/characters"
	"chronicles-backend/backend/internal/competitive"
	"chronicles-backend/backend/internal/dungeon"
	"chronicles-backend/backend/internal/expansion"
	"chronicles-backend/backend/internal/inventory"
	"chronicles-backend/backend/internal/liveops"
	"chronicles-backend/backend/internal/marketplace"
	"chronicles-backend/backend/internal/mounts"
	"chronicles-backend/backend/internal/professions"
	"chronicles-backend/backend/internal/progression"
	"chronicles-backend/backend/internal/raid"
	"chronicles-backend/backend/internal/security"
	"chronicles-backend/backend/internal/servers"
	"chronicles-backend/backend/internal/social"
	_ "github.com/lib/pq"
)

func getDB() (*sql.DB, error) {
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=localhost dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		return nil, err
	}
	db.SetMaxOpenConns(20)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(30 * time.Minute)
	if err := db.Ping(); err != nil {
		db.Close()
		return nil, err
	}
	return db, nil
}

func main() {
	db, err := getDB()
	if err != nil {
		log.Fatalf("database connection failed: %v", err)
	}
	defer db.Close()

	svc := auth.NewService(db)
	charSvc := characters.NewService(db)
	progSvc := progression.NewService(db)
	invSvc := inventory.NewService(db)
	profSvc := professions.NewService(db)
	dungSvc := dungeon.NewService(db)
	socSvc := social.NewService(db)
	btqSvc := boutique.NewService(db)
	liveSvc := liveops.NewService(db)
	srvSvc := servers.NewService(db)
	secSvc := security.NewService(db)
	expSvc := expansion.NewService(db)
	compSvc := competitive.NewService(db)
	raidSvc := raid.NewService(db)
	mountSvc := mounts.NewService(db)
	mktSvc := marketplace.NewService(db)
	mux := http.NewServeMux()
	svc.RegisterRoutes(mux)
	charSvc.RegisterRoutes(mux)
	progSvc.RegisterRoutes(mux)
	invSvc.RegisterRoutes(mux)
	invSvc.RegisterPhase46Routes(mux)
	profSvc.RegisterRoutes(mux)
	dungSvc.RegisterRoutes(mux)
	socSvc.RegisterRoutes(mux)
	btqSvc.RegisterRoutes(mux)
	liveSvc.RegisterRoutes(mux)
	srvSvc.RegisterRoutes(mux)
	srvSvc.StartLocalServerHeartbeats(context.Background())
	secSvc.RegisterRoutes(mux)
	expSvc.RegisterRoutes(mux)
	compSvc.RegisterRoutes(mux)
	raidSvc.RegisterRoutes(mux)
	mountSvc.RegisterRoutes(mux)
	mktSvc.RegisterRoutes(mux)

	certFile := strings.TrimSpace(os.Getenv("TLS_CERT_FILE"))
	keyFile := strings.TrimSpace(os.Getenv("TLS_KEY_FILE"))
	tlsEnabled := strings.EqualFold(os.Getenv("TLS_ENABLED"), "true") || (certFile != "" && keyFile != "")

	port := strings.TrimSpace(os.Getenv("PORT"))
	if port == "" {
		if tlsEnabled {
			port = "8443"
		} else {
			port = "8080"
		}
	}

	srv := &http.Server{
		Addr:              ":" + port,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      15 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	if tlsEnabled {
		if certFile == "" || keyFile == "" {
			log.Fatal("TLS_ENABLED requires TLS_CERT_FILE and TLS_KEY_FILE")
		}
		fmt.Printf("Starting Chronicles of Etheria Auth API (HTTPS) on :%s\n", port)
		if err := srv.ListenAndServeTLS(certFile, keyFile); err != nil {
			log.Fatalf("server stopped: %v", err)
		}
		return
	}

	fmt.Printf("Starting Chronicles of Etheria Auth API (HTTP dev) on :%s\n", port)
	if err := srv.ListenAndServe(); err != nil {
		log.Fatalf("server stopped: %v", err)
	}
}
