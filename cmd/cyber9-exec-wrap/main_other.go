//go:build !unix

package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Fprintln(os.Stderr, "cyber9-exec-wrap requires Unix")
	os.Exit(1)
}
