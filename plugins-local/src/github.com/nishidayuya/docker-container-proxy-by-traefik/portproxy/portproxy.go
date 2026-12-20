// Package portproxy is a Traefik middleware plugin that proxies a request to
// the port in its host, <container-name>-<port>.localhost, so that a single
// router can serve a whole range of ports of a container. It never calls the
// next handler: the service of the router is only shown in the dashboard.
package portproxy

import (
	"context"
	"fmt"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"regexp"
	"strconv"
)

// Config is the middleware configuration, written by the generator.
type Config struct {
	IP      string `json:"ip,omitempty"`
	MinPort int    `json:"minPort,omitempty"`
	MaxPort int    `json:"maxPort,omitempty"`
}

// CreateConfig returns the default configuration.
func CreateConfig() *Config {
	return &Config{}
}

var portInHost = regexp.MustCompile(`(?i)-([0-9]+)\.localhost(?::[0-9]+)?$`)

// PortProxy is the middleware.
type PortProxy struct {
	config *Config
}

// New creates the middleware.
func New(_ context.Context, _ http.Handler, config *Config, name string) (http.Handler, error) {
	if net.ParseIP(config.IP) == nil {
		return nil, fmt.Errorf("%s: invalid ip: %q", name, config.IP)
	}
	if config.MinPort < 1 || config.MaxPort > 65535 || config.MinPort > config.MaxPort {
		return nil, fmt.Errorf("%s: invalid port range: %d-%d", name, config.MinPort, config.MaxPort)
	}

	return &PortProxy{config: config}, nil
}

func (p *PortProxy) ServeHTTP(rw http.ResponseWriter, req *http.Request) {
	match := portInHost.FindStringSubmatch(req.Host)
	if match == nil {
		http.NotFound(rw, req)
		return
	}
	port, err := strconv.Atoi(match[1])
	if err != nil || port < p.config.MinPort || port > p.config.MaxPort {
		http.NotFound(rw, req)
		return
	}

	target := &url.URL{Scheme: "http", Host: net.JoinHostPort(p.config.IP, strconv.Itoa(port))}
	httputil.NewSingleHostReverseProxy(target).ServeHTTP(rw, req)
}
