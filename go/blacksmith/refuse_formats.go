//go:build cadaclysm_formats && !cadaclysm_separate

package blacksmith

// The cadaclysm_formats tag links the formats flavour, which has no kernel: this package is
// refused at build time, naming the flavours that do, rather than linking a library it
// cannot call. The undefined name below is the message.
//
// the 'formats' flavour has no kernel; load cadaclysm or cadaclysm_kernel (build without
// the cadaclysm_formats tag)
var _ = the_formats_flavour_has_no_kernel__build_without_the_cadaclysm_formats_tag
