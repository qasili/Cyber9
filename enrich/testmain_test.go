package enrich

import (
	"os"
	"testing"

	"cyber9.local/db"
)

func TestMain(m *testing.M) {
	db.SuffixTestDatabase("enrich")
	os.Exit(m.Run())
}
