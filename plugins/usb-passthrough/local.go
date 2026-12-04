// SPDX-License-Identifier: Apache-2.0

package main

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/Nwflower/reims-go/internal/qmp"
)

const (
	localSessionVersion = 1
	localStartTimeout   = 22 * time.Second
)

var (
	vendorPattern     = regexp.MustCompile(`(?i)VID_([0-9A-F]{4})&PID_([0-9A-F]{4})`)
	noncePattern      = regexp.MustCompile(`^[0-9a-f]{32}$`)
	localBusIDPattern = regexp.MustCompile(`^[1-9][0-9]?-[1-9][0-9]?$`)
)

type localDevice struct {
	BusID       string `json:"bus_id"`
	Vendor      string `json:"vendor"`
	Product     string `json:"product"`
	Description string `json:"description"`
	Shared      bool   `json:"shared"`
	Attached    bool   `json:"attached"`
}

type localSession struct {
	V              int      `json:"v"`
	Nonce          string   `json:"nonce"`
	Phase          string   `json:"phase"`
	Code           string   `json:"code"`
	Message        string   `json:"message"`
	BusID          string   `json:"busid"`
	Vendor         string   `json:"vendor"`
	Port           uint16   `json:"port"`
	PID            int      `json:"pid"`
	ExporterPID    int      `json:"exporter_pid"`
	BoundByUs      bool     `json:"bound_by_us"`
	StoppedService bool     `json:"stopped_service"`
	CleanupErrors  []string `json:"cleanup_errors"`
	TS             int64    `json:"ts"`
	// Running is filled in from the host broker when the panel asks for status.
	Running bool `json:"running,omitempty"`
}

type usbipdState struct {
	Devices []usbipdDevice `json:"Devices"`
}

type usbipdDevice struct {
	BusID           *string `json:"BusId"`
	ClientIPAddress *string `json:"ClientIPAddress"`
	Description     string  `json:"Description"`
	InstanceID      string  `json:"InstanceId"`
	PersistedGUID   *string `json:"PersistedGuid"`
	StubInstanceID  *string `json:"StubInstanceId"`
}

func (p *usbPlugin) localPaths(vm vmLocation) (state string, release string) {
	base := "local-" + strings.ToLower(vm.name)
	return filepath.Join(filepath.Dir(vm.preferencePath), base+".json"),
		filepath.Join(filepath.Dir(vm.preferencePath), base+".release")
}

func (p *usbPlugin) readLocalSession(vm vmLocation) (*localSession, error) {
	state, _ := p.localPaths(vm)
	raw, err := os.ReadFile(state)
	if errors.Is(err, os.ErrNotExist) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var session localSession
	if err := json.Unmarshal(raw, &session); err != nil {
		return nil, fmt.Errorf("invalid local USB session: %w", err)
	}
	if session.V != localSessionVersion || !noncePattern.MatchString(session.Nonce) || session.Phase == "" {
		return nil, errors.New("invalid local USB session record")
	}
	return &session, nil
}

func (p *usbPlugin) deleteLocalSession(vm vmLocation) error {
	state, release := p.localPaths(vm)
	err := os.Remove(state)
	if errors.Is(err, os.ErrNotExist) {
		err = nil
	}
	releaseErr := os.Remove(release)
	if errors.Is(releaseErr, os.ErrNotExist) {
		releaseErr = nil
	}
	return errors.Join(err, releaseErr)
}

func (p *usbPlugin) localProfile(vm vmLocation) (*iphoneHostProfile, error) {
	profile, err := readIPhoneProfile(filepath.Dir(vm.preferencePath), vm.name)
	if err != nil {
		return nil, err
	}
	if profile == nil {
		return nil, p.localizedError("err.profile")
	}
	return profile, nil
}

func (p *usbPlugin) localDevices(ctx context.Context, vm vmLocation) ([]localDevice, error) {
	profile, err := p.localProfile(vm)
	if err != nil {
		return nil, err
	}
	if _, err := os.Stat(profile.Exporter); err != nil {
		return nil, fmt.Errorf("%s (%w)", p.server.T("err.profile", nil), err)
	}
	raw, err := runExporter(ctx, profile.Exporter, profile.DotNetRoot, "state")
	if err != nil {
		return nil, fmt.Errorf("%s (%w)", p.server.T("err.localExporter", nil), err)
	}
	devices, err := parseUSBIPDState(raw)
	if err != nil {
		return nil, err
	}
	return devices, nil
}

func parseUSBIPDState(raw []byte) ([]localDevice, error) {
	raw = bytes.TrimPrefix(raw, []byte{0xEF, 0xBB, 0xBF})
	var state usbipdState
	if err := json.Unmarshal(raw, &state); err != nil {
		return nil, fmt.Errorf("invalid usbipd state: %w", err)
	}
	devices := make([]localDevice, 0, len(state.Devices))
	for _, device := range state.Devices {
		if device.BusID == nil || *device.BusID == "" {
			// Persisted devices that are disconnected until they have a bus ID.
			continue
		}
		vendor, product := "", ""
		if match := vendorPattern.FindStringSubmatch(device.InstanceID); match != nil {
			vendor, product = strings.ToLower(match[1]), strings.ToLower(match[2])
		}
		devices = append(devices, localDevice{
			BusID:       *device.BusID,
			Vendor:      vendor,
			Product:     product,
			Description: device.Description,
			Shared:      device.PersistedGUID != nil,
			Attached:    device.ClientIPAddress != nil,
		})
	}
	sort.Slice(devices, func(i, j int) bool {
		if devices[i].BusID == devices[j].BusID {
			return devices[i].Description < devices[j].Description
		}
		return devices[i].BusID < devices[j].BusID
	})
	return devices, nil
}

func (p *usbPlugin) startLocal(ctx context.Context, vm vmLocation, args commandArgs) (*localSession, error) {
	port, err := p.parsePort(args.Port)
	if err != nil {
		return nil, err
	}
	if !localBusIDPattern.MatchString(args.BusID) || len(args.Vendor) != 4 {
		return nil, p.localizedError("err.device")
	}
	if _, err := strconv.ParseUint(args.Vendor, 16, 16); err != nil {
		return nil, p.localizedError("err.device")
	}
	profile, err := p.localProfile(vm)
	if err != nil {
		return nil, err
	}
	controller := localControllerPath(profile)
	if info, err := os.Stat(controller); err != nil || !info.Mode().IsRegular() {
		return nil, p.localizedError("err.controller_file")
	}
	if existing, err := p.readLocalSession(vm); err != nil {
		return nil, err
	} else if existing != nil && !isLocalPhaseTerminal(existing.Phase) {
		return nil, p.localizedError("err.active")
	}

	if err := p.requireRouteFree(ctx, vm); err != nil {
		return nil, err
	}
	vmPID, err := p.runningVMPID(vm)
	if err != nil {
		return nil, err
	}
	powershell := profile.PowerShell
	if powershell == "" {
		powershell, err = exec.LookPath("pwsh.exe")
		if err != nil {
			return nil, errors.New("local USB: PowerShell 7 is required")
		}
	}
	logArgs := []string{"-NoLogo", "-NoProfile", "-NonInteractive", "-File", controller,
		"-DataRoot", vm.dataRoot, "-VMName", vm.name, "-ExpectedVmPid", strconv.Itoa(vmPID),
		"-Exporter", profile.Exporter, "-BusId", args.BusID, "-Vendor", args.Vendor,
		"-Port", strconv.Itoa(int(port)), "-ManagedPlugin"}
	if profile.DotNetRoot != "" {
		logArgs = append(logArgs, "-DotNetRoot", profile.DotNetRoot)
	}
	// Drop a terminal record from an earlier session so the wait loop cannot
	// mistake it for the controller that is about to start.
	statePath, _ := p.localPaths(vm)
	if err := os.Remove(statePath); err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	var response struct {
		PID int
	}
	err = p.server.CallHost(ctx, "host/vm.spawn", map[string]any{
		"vm_name": vm.name, "exe_path": powershell, "args": logArgs, "work_dir": filepath.Dir(controller),
	}, &response)
	if err != nil {
		return nil, fmt.Errorf("start the local USB controller: %w", err)
	}
	return p.waitLocalSession(ctx, vm, response.PID)
}

func localControllerPath(profile *iphoneHostProfile) string {
	if profile.LocalController != "" {
		return profile.LocalController
	}
	return filepath.Join(filepath.Dir(profile.Controller), "Start-ReimsLocalUsb.ps1")
}

func (p *usbPlugin) requireRouteFree(ctx context.Context, vm vmLocation) error {
	conn, err := qmp.Dial(ctx, "unix", vm.qmpPath)
	if err != nil {
		return fmt.Errorf("%s (%w)", p.server.T("err.qmp", nil), err)
	}
	defer conn.Close()
	supported, err := conn.USBIPSupported()
	if err != nil {
		return err
	}
	if !supported {
		return p.localizedError("err.runtime")
	}
	route, err := conn.USBIPRoute()
	if err != nil {
		return err
	}
	if route != nil {
		return p.localizedError("err.active")
	}
	return nil
}

func (p *usbPlugin) runningVMPID(vm vmLocation) (int, error) {
	pidBytes, err := os.ReadFile(filepath.Join(filepath.Dir(vm.qmpPath), "qemu.pid"))
	if err != nil {
		return 0, fmt.Errorf("%s (%w)", p.server.T("err.qmp", nil), err)
	}
	pid, err := strconv.Atoi(strings.TrimSpace(string(pidBytes)))
	if err != nil || pid <= 0 {
		return 0, p.localizedError("err.qmp")
	}
	return pid, nil
}

func (p *usbPlugin) waitLocalSession(ctx context.Context, vm vmLocation, controllerPID int) (*localSession, error) {
	deadline := time.Now().Add(localStartTimeout)
	for {
		session, err := p.readLocalSession(vm)
		if err != nil {
			return nil, err
		}
		if session != nil {
			switch session.Phase {
			case "connected", "waiting":
				return session, nil
			case "error":
				return nil, p.localSessionError(session)
			}
		}
		if time.Now().After(deadline) || ctx.Err() != nil {
			if controllerPID > 0 {
				running, checkErr := p.server.IsVMProcessRunning(ctx, controllerPID)
				if checkErr == nil && !running {
					return nil, p.localizedError("err.controller")
				}
			}
			return nil, p.localizedError("err.controller")
		}
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-time.After(250 * time.Millisecond):
		}
	}
}

func isLocalPhaseTerminal(phase string) bool {
	return phase == "closed" || phase == "error"
}

func (p *usbPlugin) localSessionError(session *localSession) error {
	keys := map[string]string{
		"permission": "err.permission",
		"vm":         "err.qmp",
		"runtime":    "err.runtime",
		"route":      "err.active",
		"driver":     "err.driver",
		"busy":       "err.busy",
		"service":    "err.service",
		"port":       "err.portBusy",
		"missing":    "err.device_changed",
		"device":     "err.device",
		"bind":       "err.bind",
		"export":     "err.export",
		"attach":     "err.attach",
	}
	values := map[string]any{"port": session.Port, "message": session.Message, "bus": session.BusID}
	if key, ok := keys[session.Code]; ok {
		return errors.New(p.server.T(key, values))
	}
	return errors.New(p.server.T("err.local", values))
}

func (p *usbPlugin) releaseLocal(ctx context.Context, vm vmLocation) error {
	session, err := p.readLocalSession(vm)
	if err != nil || session == nil {
		return err
	}
	_, releasePath := p.localPaths(vm)
	request := fmt.Sprintf("v1 %s %s release\n", session.Nonce, randomHex(16))
	if err := os.WriteFile(releasePath, []byte(request), 0o644); err != nil {
		return err
	}
	if !session.BoundByUs || session.PID <= 0 {
		return nil
	}
	running, err := p.server.IsVMProcessRunning(ctx, session.PID)
	if err != nil || running || portListening(session.Port) {
		// A live controller owns the cleanup and can still read the request.
		return nil
	}
	// The controller died without its cleanup block. Restore what it recorded.
	profile, err := p.localProfile(vm)
	if err != nil {
		fmt.Fprintln(os.Stderr, "local USB cleanup:", err)
		return nil
	}
	_, unbindErr := runExporter(ctx, profile.Exporter, profile.DotNetRoot, "unbind", "--busid", session.BusID)
	if session.StoppedService {
		if err := startIdleService(ctx); err != nil {
			fmt.Fprintln(os.Stderr, "restore the usbipd service:", err)
		}
	}
	return unbindErr
}

func portListening(port uint16) bool {
	conn, err := net.DialTimeout("tcp4", net.JoinHostPort("127.0.0.1", strconv.Itoa(int(port))), 300*time.Millisecond)
	if err != nil {
		return false
	}
	_ = conn.Close()
	return true
}

func randomHex(n int) string {
	buf := make([]byte, n)
	if _, err := rand.Read(buf); err != nil {
		fmt.Fprintln(os.Stderr, "generate a request identifier:", err)
		for i := range buf {
			buf[i] = byte(time.Now().UnixNano() >> (8 * uint(i%8)))
		}
	}
	return hex.EncodeToString(buf)
}
