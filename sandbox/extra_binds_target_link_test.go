package sandbox

import (
	"context"
	"sync"
	"testing"
)

// Tasks are set up concurrently, and each setup resolves the host roots the
// extra bind policy refuses. Run under the race detector.
func TestBuildExtraBindPolicyConcurrentTasks(t *testing.T) {
	b := newExtraBindsBackend(t, DockerConfig{
		WorkspaceRoot: "/app/data/tasks",
		AuditRoot:     "/app/data/egress-audit",
		KeysRoot:      "/app/keys",
	}, selfMountsHandlerFunc([]mountPair{
		{Type: "bind", Source: "/opt/cyber9/data/tasks", Destination: "/app/data/tasks"},
		{Type: "bind", Source: "/opt/cyber9/data/egress-audit", Destination: "/app/data/egress-audit"},
		{Type: "bind", Source: "/opt/cyber9/keys", Destination: "/app/keys"},
	}))
	var wg sync.WaitGroup
	for i := 0; i < 8; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			p := b.buildExtraBindPolicy(context.Background())
			for _, want := range []string{"/opt/cyber9/data/tasks", "/opt/cyber9/data/egress-audit", "/opt/cyber9/keys"} {
				if !pathInSlice(p.refusedHostRoots, want) {
					t.Errorf("refused host roots %v miss %s", p.refusedHostRoots, want)
				}
			}
		}()
	}
	wg.Wait()
	if got := b.resolveHostKeysRoot(context.Background()); got != "/opt/cyber9/keys" {
		t.Fatalf("host keys root = %q, want /opt/cyber9/keys", got)
	}
}
