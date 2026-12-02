//go:build !windows

// SPDX-License-Identifier: Apache-2.0

package main

import "errors"

func openAuthorHomepage() error {
	return errors.New("the USB passthrough plugin runs on Windows")
}
