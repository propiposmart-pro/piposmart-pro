package middleware

import (
	"fmt"
	"sort"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
)

const maxLatencySamples = 2000

type endpointMetric struct {
	count   uint64
	errors  uint64
	samples []float64
}

var metrics = struct {
	sync.Mutex
	byRoute map[string]*endpointMetric
}{byRoute: make(map[string]*endpointMetric)}

// Metrics records request count, errors, and bounded latency samples. It is
// intentionally dependency-free so it can be enabled in every API instance.
func Metrics() gin.HandlerFunc {
	return func(c *gin.Context) {
		started := time.Now()
		c.Next()
		key := c.Request.Method + " " + c.FullPath()
		if c.FullPath() == "" {
			key = c.Request.Method + " " + c.Request.URL.Path
		}
		latency := float64(time.Since(started).Microseconds()) / 1000

		metrics.Lock()
		m := metrics.byRoute[key]
		if m == nil {
			m = &endpointMetric{}
			metrics.byRoute[key] = m
		}
		m.count++
		if c.Writer.Status() >= 500 {
			m.errors++
		}
		if len(m.samples) >= maxLatencySamples {
			copy(m.samples, m.samples[1:])
			m.samples[len(m.samples)-1] = latency
		} else {
			m.samples = append(m.samples, latency)
		}
		metrics.Unlock()
	}
}

// MetricsHandler exposes Prometheus-compatible gauges/counters. Protect this
// endpoint at the ingress layer or expose it only on an internal network.
func MetricsHandler(c *gin.Context) {
	metrics.Lock()
	defer metrics.Unlock()
	c.Header("Content-Type", "text/plain; version=0.0.4")
	for route, m := range metrics.byRoute {
		p50, p95, p99 := percentile(m.samples, .50), percentile(m.samples, .95), percentile(m.samples, .99)
		fmt.Fprintf(c.Writer, "piposmart_http_requests_total{route=%q} %d\n", route, m.count)
		fmt.Fprintf(c.Writer, "piposmart_http_errors_total{route=%q} %d\n", route, m.errors)
		fmt.Fprintf(c.Writer, "piposmart_http_latency_ms{route=%q,quantile=\"0.50\"} %.2f\n", route, p50)
		fmt.Fprintf(c.Writer, "piposmart_http_latency_ms{route=%q,quantile=\"0.95\"} %.2f\n", route, p95)
		fmt.Fprintf(c.Writer, "piposmart_http_latency_ms{route=%q,quantile=\"0.99\"} %.2f\n", route, p99)
	}
}

func percentile(values []float64, q float64) float64 {
	if len(values) == 0 {
		return 0
	}
	copyValues := append([]float64(nil), values...)
	sort.Float64s(copyValues)
	index := int(float64(len(copyValues)-1) * q)
	return copyValues[index]
}
