package main

import (
	"crypto/tls"
	"fmt"
	"log"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"time"

	"github.com/quic-go/quic-go"
	"github.com/quic-go/quic-go/http3"
)

func main() {
	// Get backend ID from command line
	backendID := "1"
	if len(os.Args) > 1 {
		backendID = os.Args[1]
	}

	// Determine ports based on backend ID
	var httpsPort string
	switch backendID {
	case "1":
		httpsPort = "8441"
	case "2":
		httpsPort = "8442"
	case "3":
		httpsPort = "8443"
	default:
		httpsPort = "8443"
	}

	httpPort := httpsPort // Use same port for HTTP and HTTP/3

	log.Printf("🚀 Backend %s: Moodle Proxy Starting", backendID)

	mux := http.NewServeMux()

	// Health check endpoint
	mux.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/plain")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		response := fmt.Sprintf("OK - Moodle Backend %s", backendID)
		w.Write([]byte(response))
	})

	// Proxy to Moodle (Apache on port 80)
	moodleURL, _ := url.Parse("http://localhost:80")
	proxy := httputil.NewSingleHostReverseProxy(moodleURL)

	// Modify requests before forwarding to Moodle
	originalDirector := proxy.Director
	proxy.Director = func(req *http.Request) {
		originalDirector(req)
		// Set forwarding headers for Moodle
		req.Header.Set("X-Forwarded-Host", "192.168.122.10:9443")
		req.Header.Set("X-Forwarded-Proto", "https")
		req.Header.Set("X-Forwarded-For", req.RemoteAddr)
		req.Header.Set("X-Backend-Server", backendID)
		req.Host = "192.168.122.10:9443"

		log.Printf("📨 Proxying: %s %s -> Moodle", req.Method, req.URL.Path)
	}

	// Modify responses from Moodle
	proxy.ModifyResponse = func(resp *http.Response) error {
		resp.Header.Set("X-Served-By", fmt.Sprintf("Backend-%s", backendID))
		return nil
	}

	// Handle all other requests through proxy
	mux.Handle("/", proxy)

	// Start HTTP server for health checks
	go func() {
		httpServer := &http.Server{
			Addr:    ":" + httpPort,
			Handler: mux,
		}
		log.Printf("🌐 Backend %s: HTTP server on :%s (health checks)", backendID, httpPort)
		if err := httpServer.ListenAndServe(); err != nil {
			log.Printf("HTTP server error: %v", err)
		}
	}()

	// Load TLS certificates
	certFile := "localhost+4.pem"
	keyFile := "localhost+4-key.pem"

	cert, err := tls.LoadX509KeyPair(certFile, keyFile)
	if err != nil {
		log.Fatalf("Failed to load certificate: %v", err)
	}

	tlsConfig := &tls.Config{
		Certificates: []tls.Certificate{cert},
		NextProtos:   []string{"h3", "h2", "http/1.1"},
	}

	// Start HTTP/3 server
	h3Server := &http3.Server{
		Addr:      "0.0.0.0:" + httpsPort,
		Handler:   mux,
		TLSConfig: tlsConfig,
		QUICConfig: &quic.Config{
			MaxIdleTimeout:  30 * time.Second,
			KeepAlivePeriod: 10 * time.Second,
		},
	}

	log.Printf("🚀 Backend %s: HTTP/3 Moodle proxy on :%s", backendID, httpsPort)
	log.Printf("🎓 Backend %s: Proxying to Moodle on :80", backendID)

	if err := h3Server.ListenAndServe(); err != nil {
		log.Fatalf("HTTP/3 server failed: %v", err)
	}
}
