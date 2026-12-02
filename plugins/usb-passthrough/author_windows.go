// SPDX-License-Identifier: Apache-2.0

package main

import (
	"fmt"
	"syscall"
	"unsafe"
)

var shellExecute = syscall.NewLazyDLL("shell32.dll").NewProc("ShellExecuteW")

// Open the fixed homepage using Windows' registered HTTPS handler. The panel
// stays sandboxed and cannot choose a URL or an executable.
func openAuthorHomepage() error {
	verb, _ := syscall.UTF16PtrFromString("open")
	page, _ := syscall.UTF16PtrFromString(authorHomepage)
	result, _, _ := shellExecute.Call(0, uintptr(unsafe.Pointer(verb)), uintptr(unsafe.Pointer(page)), 0, 0, 1)
	if result <= 32 {
		return fmt.Errorf("Windows could not open the author homepage (code %d)", result)
	}
	return nil
}
