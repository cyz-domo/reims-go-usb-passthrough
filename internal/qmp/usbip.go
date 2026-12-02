package qmp

import (
	"encoding/json"
	"fmt"
	"regexp"
)

const reimsUSBIPDevice = "reims-usbip"

var usbipBusID = regexp.MustCompile(`^[1-9][0-9]?-[1-9][0-9]?$`)

// USBIPOptions selects an existing exporter on the Windows host.
type USBIPOptions struct {
	BusID      string `json:"bus_id"`
	TCPPort    uint16 `json:"tcp_port"`
	VendorID   uint16 `json:"vendor_id"`
	GuestReset bool   `json:"guest_reset,omitempty"`
}

func (opts USBIPOptions) Validate() error {
	if !usbipBusID.MatchString(opts.BusID) || opts.TCPPort == 0 || opts.VendorID == 0 {
		return fmt.Errorf("USB/IP requires a valid bus ID, TCP port and USB vendor ID")
	}
	return nil
}

// AttachUSBIP adds a reconnecting QBridge device to the existing xHCI controller.
// After the initial connection attempt, QEMU retries asynchronously.
func (c *Conn) AttachUSBIP(opts USBIPOptions) error {
	if err := opts.Validate(); err != nil {
		return err
	}
	return c.Execute("device_add", map[string]any{
		"driver":          "usb-ip",
		"id":              reimsUSBIPDevice,
		"bus":             "xhci.0",
		"host":            "127.0.0.1",
		"tcp-port":        opts.TCPPort,
		"busid":           opts.BusID,
		"vendorid":        opts.VendorID,
		"reconnect":       true,
		"wait":            true,
		"guest-reset":     opts.GuestReset,
		"connect-timeout": 1500, // Let the initial loopback connect return within the QMP deadline.
	})
}

// DetachUSBIP removes the route added by AttachUSBIP.
func (c *Conn) DetachUSBIP() error {
	return c.Execute("device_del", map[string]string{"id": reimsUSBIPDevice})
}

type USBIPRouteState struct {
	BusID    string `json:"bus_id"`
	Attached bool   `json:"attached"`
}

// USBIPSupported checks the running QEMU, since the selected runtime can change
// independently of both the launcher and the plugin.
func (c *Conn) USBIPSupported() (bool, error) {
	raw, err := c.Query("qom-list-types", map[string]any{"implements": "usb-device", "abstract": false})
	if err != nil {
		return false, err
	}
	var types []struct{ Name string }
	if err := json.Unmarshal(raw, &types); err != nil {
		return false, err
	}
	for _, driver := range types {
		if driver.Name == "usb-ip" {
			return true, nil
		}
	}
	return false, nil
}

// USBIPRoute reads only the device owned by AttachUSBIP.
func (c *Conn) USBIPRoute() (*USBIPRouteState, error) {
	const peripheral = "/machine/peripheral"
	raw, err := c.Query("qom-list", map[string]string{"path": peripheral})
	if err != nil {
		return nil, err
	}
	var children []struct{ Name, Type string }
	if err := json.Unmarshal(raw, &children); err != nil {
		return nil, err
	}
	for _, child := range children {
		if child.Name != reimsUSBIPDevice {
			continue
		}
		if child.Type != "child<usb-ip>" {
			return nil, fmt.Errorf("QMP device ID %q belongs to a different device", reimsUSBIPDevice)
		}
		args := map[string]string{"path": peripheral + "/" + reimsUSBIPDevice, "property": "busid"}
		busID, err := c.Query("qom-get", args)
		if err != nil {
			return nil, err
		}
		args["property"] = "attached"
		attached, err := c.Query("qom-get", args)
		if err != nil {
			return nil, err
		}
		var state USBIPRouteState
		if err := json.Unmarshal(busID, &state.BusID); err != nil {
			return nil, err
		}
		if err := json.Unmarshal(attached, &state.Attached); err != nil {
			return nil, err
		}
		return &state, nil
	}
	return nil, nil
}
