//go:build cadaclysm_formats && !cadaclysm_separate

package cadaclysm

// The cadaclysm_formats tag: the formats flavour, for a program that imports this package
// alone.

/*
#cgo windows LDFLAGS: -L${SRCDIR}/../../lib -L${SRCDIR}/../../../../../target/release -l:cadaclysm_formats.dll
#cgo !windows LDFLAGS: -L${SRCDIR}/../../lib -L${SRCDIR}/../../../../../target/release -lcadaclysm_formats
*/
import "C"

// linked is what this build links, for flavour_test.go.
const linked = "formats"
