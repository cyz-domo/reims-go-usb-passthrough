// SPDX-License-Identifier: Apache-2.0

package main

import (
	"strings"
	"testing"
)

func TestParseUSBIPDStateKeepsConnectedDevices(t *testing.T) {
	raw := []byte(`{
	  "Devices": [
	    {
	      "BusId": null,
	      "ClientIPAddress": null,
	      "Description": "Disconnected share",
	      "InstanceId": "USB\\VID_1111&PID_2222\\000000000001",
	      "IsForced": false,
	      "PersistedGuid": "11111111-1111-1111-1111-111111111111",
	      "StubInstanceId": null
	    },
	    {
	      "BusId": "2-2",
	      "ClientIPAddress": null,
	      "Description": "USB Mass Storage Device",
	      "InstanceId": "USB\\VID_30DE&PID_6544\\000000000002",
	      "IsForced": false,
	      "PersistedGuid": null,
	      "StubInstanceId": null
	    },
	    {
	      "BusId": "1-4",
	      "ClientIPAddress": "127.0.0.1",
	      "Description": "USB Input Device",
	      "InstanceId": "USB\\VID_048D&PID_C101\\000000000003",
	      "IsForced": true,
	      "PersistedGuid": "22222222-2222-2222-2222-222222222222",
	      "StubInstanceId": "USB\\VID_30DE&PID_6544\\000000000002"
	    }
	  ]
	}`)
	devices, err := parseUSBIPDState(raw)
	if err != nil {
		t.Fatal(err)
	}
	if len(devices) != 2 {
		t.Fatalf("expected 2 connected devices, got %d", len(devices))
	}
	if devices[0].BusID != "1-4" || devices[1].BusID != "2-2" {
		t.Fatalf("devices were not sorted by bus ID: %+v", devices)
	}
	if devices[0].Vendor != "048d" || devices[0].Product != "c101" {
		t.Fatalf("vendor parsing failed: %+v", devices[0])
	}
	if !devices[0].Shared || !devices[0].Attached {
		t.Fatalf("shared and attached flags were lost: %+v", devices[0])
	}
	if devices[1].Shared || devices[1].Attached {
		t.Fatalf("unshared device was marked shared: %+v", devices[1])
	}
}

func TestParseUSBIPDStateAcceptsByteOrderMark(t *testing.T) {
	raw := append([]byte{0xEF, 0xBB, 0xBF}, []byte(`{"Devices":[]}`)...)
	devices, err := parseUSBIPDState(raw)
	if err != nil {
		t.Fatal(err)
	}
	if len(devices) != 0 {
		t.Fatalf("expected no devices, got %+v", devices)
	}
}

func TestParseUSBIPDStateRejectsInvalidJSON(t *testing.T) {
	if _, err := parseUSBIPDState([]byte("not json")); err == nil {
		t.Fatal("expected invalid JSON to fail")
	}
}

func TestLocalControllerPathFallsBackToSibling(t *testing.T) {
	profile := &iphoneHostProfile{Controller: `C:\data\controller-1-2-3\Start-ReimsIPhoneUsb.ps1`}
	if got := localControllerPath(profile); !strings.HasSuffix(got, `\Start-ReimsLocalUsb.ps1`) {
		t.Fatalf("unexpected controller path %q", got)
	}
	profile.LocalController = `C:\data\controller-1-2-3\Start-ReimsLocalUsb.ps1`
	if got := localControllerPath(profile); got != profile.LocalController {
		t.Fatalf("configured controller path was ignored: %q", got)
	}
}

func TestLocalPhaseTerminal(t *testing.T) {
	for phase, want := range map[string]bool{
		"starting": false, "connecting": false, "connected": false, "waiting": false,
		"closed": true, "error": true,
	} {
		if got := isLocalPhaseTerminal(phase); got != want {
			t.Fatalf("isLocalPhaseTerminal(%q) = %v, want %v", phase, got, want)
		}
	}
}

func TestLocalValidationPatterns(t *testing.T) {
	for _, busID := range []string{"1-1", "2-4", "12-9"} {
		if !localBusIDPattern.MatchString(busID) {
			t.Fatalf("valid bus ID %q was rejected", busID)
		}
	}
	for _, busID := range []string{"0-1", "1-0", "1-1-1", "a-1", ""} {
		if localBusIDPattern.MatchString(busID) {
			t.Fatalf("invalid bus ID %q was accepted", busID)
		}
	}
	if got := randomHex(16); !noncePattern.MatchString(got) {
		t.Fatalf("randomHex produced an invalid identifier %q", got)
	}
}
